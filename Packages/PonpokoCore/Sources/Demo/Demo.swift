import Foundation
import GitLabAPI
import Synchronization

/// A GitLab that isn't there: answers the app's requests from made-up data and remembers what is changed until the app is
/// closed. The app, the screenshots and the tests all stand on it; its data is in Resources/world.json.
public final class Demo: Transport {
    public static let shared = Demo()
    public static let instance = Instance(url: URL(string: "https://gitlab.example")!)
    /// The same world on another server, where only a few to-dos wait: for what shows several accounts at once.
    public static let neighbour = Demo(at: "git.example.org")
    public static let neighbouring = Instance(url: URL(string: "https://git.example.org")!)
    public static let server = Server(version: "19.7.0-ee", enterprise: true, scopes: ["api"], admin: true, duo: true)
    public static var me: User { shared.world.withLock { w in try! GitLab.read(User.self, from: JSONSerialization.data(withJSONObject: w.person(w.me))) } }

    /// A Mermaid diagram as a GitLab's own page would have drawn it: there is no page to ask here.
    public static func diagram(_ source: String, dark: Bool) -> String? {
        shared.world.withLock { w in w.list("diagrams").first { ($0["source"] as? String) == source.trimmingCharacters(in: .whitespacesAndNewlines) }?[dark ? "dark" : "light"] as? String }
    }

    private let world: Mutex<World>
    /// A server is never instant; tests don't wait.
    private let delay: Duration

    public init(at host: String? = nil, delay: Duration = .milliseconds(180), now: Date = .now) {
        var data = try! Data(contentsOf: Bundle.module.url(forResource: "world", withExtension: "json")!)
        if let host { data = Data(String(decoding: data, as: UTF8.self).replacing("gitlab.example", with: host).utf8) }
        var all = try! JSONSerialization.jsonObject(with: data) as! [String: Any]
        if host != nil { all["todos"] = (all["todos"] as! [[String: Any]]).filter { [4, 6].contains($0["id"] as? Int) } }
        world = Mutex(World(all, now: now))
        self.delay = delay
    }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try await Task.sleep(for: delay)
        let answer = world.withLock { $0.answer(request) }
        var headers = answer.headers
        headers["Content-Type"] = answer.plain ? "text/plain" : "application/json"
        return (answer.body, HTTPURLResponse(url: request.url!, statusCode: answer.status, httpVersion: nil, headerFields: headers)!)
    }

    public func download(_ request: URLRequest) async throws -> (URL, HTTPURLResponse) {
        let (data, response) = try await send(request)
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try data.write(to: file)
        return (file, response)
    }
}

struct Answer: Sendable {
    var status = 200
    var body = Data()
    var headers: [String: String] = [:]
    var plain = false
    static let nothing = Answer(status: 404, body: Data(#"{"message":"404 Not found"}"#.utf8))
}

/// Only ever touched inside the lock.
struct World: @unchecked Sendable {
    typealias Map = [String: Any]
    var all: Map
    var drafts: [Map] = []
    var reactions: [String: [Map]] = [:]
    var tags: [Map] = []
    /// The files as the branch with the changes has them.
    var ahead: [String: String] = [:]
    /// Jobs whose files were deleted, and those whose files stay for good.
    var gone: Set<String> = []
    var stays: Set<String> = []
    /// A picture as it was before the merge request that changes it.
    var before: Map?
    var next = 90000
    var tokenEnds = Date.now.addingTimeInterval(9 * 86400).formatted(.iso8601.year().month().day())
    let now: Date
    var own: OwnThings

    init(_ raw: Map, now: Date) {
        self.now = now
        own = OwnThings(now)
        all = Self.dated(raw, now) as! Map
        tags = firstTags()
        ahead = firstAhead()
        addExtra()
        addNewer()
    }

    var me: String { all["me"] as! String }
    func list(_ name: String) -> [Map] { all[name] as? [Map] ?? [] }
    func person(_ name: String) -> Map { list("people").first { $0["username"] as? String == name }! }

    /// "~-9m" becomes a time, "~d+9" a day.
    private static func dated(_ value: Any, _ now: Date) -> Any {
        switch value {
        case let map as Map: return map.mapValues { dated($0, now) }
        case let list as [Any]: return list.map { dated($0, now) }
        case let text as String where text.hasPrefix("~"):
            if text.hasPrefix("~d"), let days = Double(text.dropFirst(2)) { return now.addingTimeInterval(days * 86400).formatted(.iso8601.year().month().day()) }
            guard let unit = text.last, let n = Double(text.dropFirst().dropLast()) else { return text }
            return now.addingTimeInterval(n * (unit == "m" ? 60 : unit == "h" ? 3600 : 86400)).formatted(.iso8601)
        default: return value
        }
    }

    func json(_ value: Any, headers: [String: String] = [:]) -> Answer { Answer(body: try! JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed), headers: headers) }

    func page(_ items: [Map], _ query: [String: String]) -> Answer {
        let size = Int(query["per_page"] ?? "") ?? 20, n = Int(query["page"] ?? "") ?? 1
        let part = Array(items.dropFirst((n - 1) * size).prefix(size))
        return json(part, headers: ["X-Total": String(items.count), "X-Next-Page": n * size < items.count ? String(n + 1) : ""])
    }

    // MARK: REST

    mutating func answer(_ request: URLRequest) -> Answer {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return .nothing }
        let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? Map } ?? [:]
        if parts.path.hasSuffix("/api/graphql") {
            if let type = request.value(forHTTPHeaderField: "Content-Type"), type.hasPrefix("multipart/"), let form = request.httpBody { return addDesign(form, type) }
            return graph(body)
        }
        if let picture = design(at: parts.path) ?? drawing(at: parts.path) { return picture }
        if parts.path.hasPrefix("/uploads/-/me/"), let me = own.avatar { return Answer(body: me) }
        guard let range = parts.percentEncodedPath.range(of: "/api/v4/") else { return .nothing }
        let path = parts.percentEncodedPath[range.upperBound...].split(separator: "/").map { String($0).removingPercentEncoding ?? String($0) }
        // a name that is there many times is a list of numbers
        let query = Dictionary((parts.queryItems ?? []).map { ($0.name, $0.value ?? "") }) { a, b in a + "," + b }
        let method = request.httpMethod ?? "GET"
        if let answer = instance(method, path, query, body) { return answer }
        if let answer = own(method, path, body, request) { return answer }
        switch path.first {
        case "user": return path.count > 1 ? json(["id": 15, "token": "glrt-" + String(repeating: "demo", count: 4)]) : json(person(me).merging(["email": "sora@hoshi.example", "public_email": "", "commit_email": "sora@hoshi.example"]) { a, _ in a })
        case "markdown": return rendered(body["text"] as? String ?? "")
        case "runners": return runner(method, path, query, body)
        case "registry": return image(path)
        case "avatar": return json(["avatar_url": NSNull()])
        case "metadata", "version": return json(["version": "19.7.0-ee", "enterprise": true])
        case "personal_access_tokens":
            if path.last == "rotate" { tokenEnds = body["expires_at"] as? String ?? tokenEnds }
            return json(["id": 1, "name": "Ponpoko", "scopes": ["api"], "active": true, "created_at": now.addingTimeInterval(-80 * 86400).formatted(.iso8601), "last_used_at": now.addingTimeInterval(-120).formatted(.iso8601),
                         "expires_at": tokenEnds, "token": path.last == "rotate" ? "demo" : NSNull()] as Map)
        case "users":
            if path.count == 1 { return json(list("people").filter { (query["username"] == nil || $0["username"] as? String == query["username"]) && (query["search"] == nil || ($0["name"] as! String).lowercased().contains(query["search"]!.lowercased())) }) }
            if path.count == 3, path[2] == "status" { return json(path[1] == "\(person(me)["id"]!)" ? own.mood : list("people").first { "\($0["id"]!)" == path[1] }?["status"] as? Map ?? ["emoji": "speech_balloon", "message": NSNull(), "availability": NSNull(), "clear_status_at": NSNull()]) }
            if path.count == 3, query["before"] != nil { return busy(query) }
            if path.count == 3 { return page(list("events").map { e in var e = e; e["author"] = list("people").first { "\($0["id"]!)" == path[1] }; return e }, query) }
            return list("people").first { "\($0["id"]!)" == path[1] }.map { json($0) } ?? .nothing
        case "events": return page(list("events"), query)
        case "todos": return todos(method, path, query)
        case "namespaces" where path.count == 1: return page(spaces(query["search"]), query)
        case "namespaces": return json(["id": 10, "name": path.last!, "kind": list("groups").contains { $0["full_path"] as? String == path.last } ? "group" : "user", "full_path": path.last!])
        case "groups":
            let groups = list("groups"), word = query["search"]?.lowercased()
            if path.count == 1, method == "POST" { return made("groups", body) }
            if path.count == 1 { return page(weighed(groups, query).filter { g in (query["top_level_only"] == nil || g["parent_id"] is NSNull) && (word == nil || (g["full_path"] as! String).contains(word!)) }, query) }
            guard let group = groups.first(where: { $0["full_path"] as? String == path[1] || "\($0["id"]!)" == path[1] }) else { return .nothing }
            guard path.count > 2 else { return whole(method, "group", group, body) }
            let here = group["full_path"] as! String
            if let answer = given(method, in: here, path, query, body) { return answer }
            if path[2] == "projects" { return page(list("projects").filter { p in let home = (p["namespace"] as! Map)["full_path"] as! String; return home == here || (query["include_subgroups"] != nil && home.hasPrefix(here + "/")) }, query) }
            if path[2] == "subgroups" { return page(groups.filter { $0["parent_id"] as? Int == group["id"] as? Int }, query) }
            if path[2] == "descendant_groups" { return page(groups.filter { ($0["full_path"] as! String).hasPrefix(here + "/") }, query) }
            return path[2] == "epics" ? epic(method, path, query, body) : planning(method, nil, path, query, body)
        case "snippets": return snippet(method, nil, Array(path.dropFirst()), query, body)
        case "merge_requests":
            let mine = person(me)["id"] as! Int
            return page(sifted(list("mrs").filter { m in
                query["reviewer_username"] == me ? holds(m["reviewers"], mine) : query["scope"] == "created_by_me" ? ((m["author"] as? Map)?["id"] as? Int) == mine : query["scope"] == "all" || holds(m["assignees"], mine)
            }, query), query)
        case "issues":
            let mine = person(me)["id"] as! Int
            return page(sifted(list("issues").filter { i in query["scope"] == "created_by_me" ? ((i["author"] as? Map)?["id"] as? Int) == mine : query["scope"] == "all" || holds(i["assignees"], mine) }, query), query)
        case "search": return found(query)
        case "projects":
            if path.count == 1 {
                if method == "POST" { return made("projects", body) }
                let word = query["search"]?.lowercased()
                return page(weighed(list("projects"), query).filter { p in (word == nil || (p["path_with_namespace"] as! String).lowercased().contains(word!)) && (query["starred"] == nil || (p["star_count"] as! Int) > 300) }, query)
            }
            return project(method, path, query, body)
        case "glql": return glql(body["glql_yaml"] as? String ?? "")
        case "suggestions": return json(["applied": true])
        default: return .nothing
        }
    }

    func holds(_ people: Any?, _ id: Int) -> Bool { (people as? [Map])?.contains { $0["id"] as? Int == id } ?? false }

    private mutating func todos(_ method: String, _ path: [String], _ query: [String: String]) -> Answer {
        var todos = list("todos")
        if method == "POST" {
            for i in todos.indices where path.count == 2 || "\(todos[i]["id"]!)" == path[1] { todos[i]["state"] = "done"; todos[i]["snoozed_until"] = nil }
            all["todos"] = todos
            return json(Map())
        }
        return page(todos.filter { $0["state"] as? String == query["state"] && $0["snoozed_until"] == nil }, query)
    }

    /// Puts a to-do off, wakes it, or takes back that it was done.
    private mutating func turn(todo variables: Map, _ change: (inout Map, Map) -> Void) -> Answer {
        var todos = list("todos")
        let input = variables["input"] as? Map ?? [:], id = (input["id"] as? String)?.split(separator: "/").last.map(String.init)
        for i in todos.indices where "\(todos[i]["id"]!)" == id { change(&todos[i], input) }
        all["todos"] = todos
        return json(["data": ["done": ["errors": [String]()]]])
    }
    private func snoozed() -> Answer {
        let nodes = list("todos").filter { $0["snoozed_until"] != nil && $0["state"] as? String == "pending" }.map { t -> Map in
            let home = t["project"] as? Map ?? [:]
            return ["id": "gid://gitlab/Todo/\(t["id"]!)", "action": t["action_name"]!, "targetType": (t["target_type"] as! String).uppercased(), "targetUrl": t["target_url"]!, "body": t["body"]!, "state": "pending", "createdAt": t["created_at"]!, "snoozedUntil": t["snoozed_until"]!,
                    "author": graphPerson(t["author"] as! Map), "project": ["id": "gid://gitlab/Project/\(home["id"] ?? 0)", "name": home["name"] ?? "", "fullPath": home["path_with_namespace"] ?? ""], "targetEntity": ["name": (t["target"] as? Map)?["title"] ?? NSNull()]]
        }
        return json(["data": ["currentUser": ["todos": ["nodes": nodes, "pageInfo": ["hasNextPage": false, "endCursor": NSNull()]]]]])
    }

    private func found(_ query: [String: String]) -> Answer {
        let word = (query["search"] ?? "").lowercased()
        func has(_ m: Map, _ keys: String...) -> Bool { keys.contains { (m[$0] as? String)?.lowercased().contains(word) == true } }
        switch query["scope"] {
        case "merge_requests": return page(list("mrs").filter { has($0, "title", "description") }, query)
        case "issues": return page(list("issues").filter { has($0, "title", "description") }, query)
        case "users": return page(list("people").filter { has($0, "name", "username") }, query)
        case "blobs":
            let files = all["files"] as! [String: Map]
            return page(files.keys.sorted().compactMap { path in
                guard let data = Data(base64Encoded: files[path]!["content"] as! String) else { return nil }
                let lines = String(decoding: data, as: UTF8.self).components(separatedBy: "\n")
                guard let i = lines.firstIndex(where: { $0.lowercased().contains(word) }) else { return nil }
                return ["basename": path, "path": path, "ref": "main", "startline": i + 1, "project_id": 101, "data": lines[i..<min(i + 4, lines.count)].joined(separator: "\n")]
            }, query)
        default: return page(list("projects").filter { has($0, "path_with_namespace", "description") }, query)
        }
    }

    private mutating func project(_ method: String, _ path: [String], _ query: [String: String], _ body: Map) -> Answer {
        guard let p = list("projects").first(where: { "\($0["id"]!)" == path[1] || $0["path_with_namespace"] as? String == path[1] }) else { return .nothing }
        let id = p["id"] as! Int, name = p["path_with_namespace"] as! String
        guard path.count > 2 else { return whole(method, "project", p, body) }
        if let answer = given(method, in: name, path, query, body) { return answer }
        switch path[2] {
        case "star", "unstar": return json(p)
        case "dependencies": return page(list("components").filter { $0["_in"] as? String == name }, query)
        case "labels": return page(list("labels"), query)
        case "events": return page(list("events"), query)
        case "merge_requests" where path.count == 3:
            if method == "POST" { return createMergeRequest(p, body) }
            return page(sifted(list("mrs").filter { $0["project_id"] as? Int == id }, query), query)
        case "merge_requests": return mergeRequest(method, name, path, query, body)
        case "merge_trains": return train(method, name, path, query, body)
        case "mirror": return source(method, name)
        case "issues", "issues_statistics", "milestones", "wikis": return planning(method, p, path, query, body)
        case "snippets": return snippet(method, id, Array(path.dropFirst(3)), query, body)
        case "pipelines", "pipeline": return pipelines(method, id, name, path, query)
        case "jobs": return job(method, path)
        case "repository" where path.last == "contributors": return page(zip(["sora", "mika", "taro", "juno", "ines"], [412, 288, 141, 96, 17]).map { ["name": person($0)["name"]!, "email": "\($0)@hoshi.example", "commits": $1] }, query)
        case "repository": return repository(method, name, path, query, body)
        case "languages": return json(name == "hoshi/ephemeris" ? ["Rust": 91.2, "PLpgSQL": 5.1, "Dockerfile": 3.7] : ["Swift": 84.6, "Metal": 9.8, "Python": 3.4, "Shell": 2.2])
        case "members": return page(list("people").filter { p in (query["query"] ?? query["search"]).map { w in ["name", "username"].contains { (p[$0] as! String).localizedStandardContains(w) } } ?? true }, query)
        case "ci": return lint(body)
        case "templates": return template(path)
        case "uploads": return json(["markdown": "![photo](/uploads/00000000000000000000000000000000/photo.jpg)", "url": "/uploads/00000000000000000000000000000000/photo.jpg"])
        default: return .nothing
        }
    }

    // MARK: merge requests and issues

    mutating func edit(_ kind: String, _ full: String, _ change: (inout Map) -> Void) -> Answer {
        var items = list(kind)
        guard let i = items.firstIndex(where: { ($0["references"] as? Map)?["full"] as? String == full }) else { return .nothing }
        change(&items[i])
        all[kind] = items
        return json(items[i])
    }

    private mutating func mergeRequest(_ method: String, _ project: String, _ path: [String], _ query: [String: String], _ body: Map) -> Answer {
        let full = "\(project)!\(path[3])"
        guard let mr = list("mrs").first(where: { ($0["references"] as? Map)?["full"] as? String == full }) else { return .nothing }
        let approved = mr["_approved"] as? Bool == true, mine = mr["_mine"] as? Bool == true
        switch path.count > 4 ? path[4] : "" {
        case "":
            if method == "PUT" {
                let then = self
                return edit("mrs", full) { m in
                    then.change(&m, body)
                    if let title = body["title"] as? String { m["draft"] = title.lowercased().hasPrefix("draft:"); if m["detailed_merge_status"] as? String == "draft_status" { m["detailed_merge_status"] = "mergeable" } }
                }
            }
            return json(mr)
        case "merge": return edit("mrs", full) { $0["state"] = "merged"; $0["detailed_merge_status"] = "not_open" }
        case "rebase": return json(Map())
        case "cancel_merge_when_pipeline_succeeds":
            leaveTrain(path[3])
            return edit("mrs", full) { $0["merge_when_pipeline_succeeds"] = false }
        case "approve": return edit("mrs", full) { $0["_mine"] = true; $0["_approved"] = true; if $0["detailed_merge_status"] as? String == "not_approved" { $0["detailed_merge_status"] = "mergeable" } }
        case "unapprove": return edit("mrs", full) { $0["_mine"] = false; $0["_approved"] = false; if $0["detailed_merge_status"] as? String == "mergeable" { $0["detailed_merge_status"] = "not_approved" } }
        case "approvals":
            let who: [Map] = mine ? [["user": person(me)]] : approved ? [["user": person("ines")]] : []
            let own = (mr["author"] as? Map)?["username"] as? String == me
            return json(["approvals_required": 1, "approvals_left": who.isEmpty ? 1 : 0, "approved": !who.isEmpty, "user_has_approved": mine, "user_can_approve": !own && !mine, "approved_by": who] as Map)
        case "diffs": return page(list("diffs"), query)
        // the second push came after the person's own comments
        case "versions":
            let refs = mr["diff_refs"] as? Map ?? [:]
            return page([(2, refs["head_sha"] ?? "", 1.5), (1, String(repeating: "4c8d", count: 10), 26)].map { id, head, hours in
                ["id": id, "head_commit_sha": head, "base_commit_sha": refs["base_sha"] ?? "", "start_commit_sha": refs["start_sha"] ?? "", "created_at": now.addingTimeInterval(-hours * 3600).formatted(.iso8601), "state": "collected"]
            }, query)
        case "commits": return page(Array(list("commits").prefix(3)), query)
        case "pipelines": return page(list("flows").filter { ($0["ref"] as? String) == "refs/merge-requests/\(path[3])/head" }.map(pipeline), query)
        case "award_emoji": return reactions(on: full)
        case "discussions", "notes": return talk(full, method, path, body)
        case "draft_notes":
            if method == "GET" { return json(drafts.filter { $0["_of"] as? String == full }) }
            if method == "DELETE" { drafts.removeAll { "\($0["id"]!)" == path.last }; return json(Map()) }
            if path.last == "bulk_publish" {
                for d in drafts where d["_of"] as? String == full { _ = talk(full, "POST", ["", "", "", "", d["in_reply_to_discussion_id"] == nil ? "discussions" : "discussions", d["in_reply_to_discussion_id"] as? String].compactMap(\.self), ["body": d["note"]!, "position": d["position"] ?? NSNull()]) }
                drafts.removeAll { $0["_of"] as? String == full }
                return json(Map())
            }
            next += 1
            var draft = body
            draft["id"] = next
            draft["_of"] = full
            drafts.append(draft)
            return json(draft)
        default: return .nothing
        }
    }

    mutating func talk(_ full: String, _ method: String, _ path: [String], _ body: Map) -> Answer {
        var talks = all["talk"] as! [String: [Map]]
        var threads = talks[full] ?? []
        defer { talks[full] = threads; all["talk"] = talks }
        if method == "GET" { return json(threads) }
        var body = body
        if method == "POST", let done = obey(body["body"] as? String ?? "", on: full) {
            if done.rest.isEmpty { return json(["commands_changes": Map(), "summary": [done.said]]) }
            body["body"] = done.rest
        }
        let time = Date.now.formatted(.iso8601)
        func note(_ resolvable: Bool) -> Map {
            var n: Map = ["id": next, "body": body["body"] ?? "", "author": person(me), "created_at": time, "updated_at": time, "system": false, "resolvable": resolvable, "resolved": false]
            if let position = body["position"], !(position is NSNull) { n["position"] = position }
            if body["internal"] as? Bool == true { n["internal"] = true }
            return n
        }
        next += 1
        switch (method, path[4]) {
        case ("POST", "notes"):
            let n = note(false)
            threads.append(["id": "n\(next)", "individual_note": true, "notes": [n]])
            return json(n)
        case ("POST", _):
            if path.count > 5, let i = threads.firstIndex(where: { $0["id"] as? String == path[5] }) {
                let n = note(true)
                threads[i]["notes"] = (threads[i]["notes"] as! [Map]) + [n]
                return json(n)
            }
            let new: Map = ["id": "n\(next)", "individual_note": false, "notes": [note(true)]]
            threads.append(new)
            return json(new)
        case ("PUT", "discussions"):
            guard let i = threads.firstIndex(where: { $0["id"] as? String == path[5] }) else { return .nothing }
            threads[i]["notes"] = (threads[i]["notes"] as! [Map]).map { n in var n = n; if n["resolvable"] as? Bool == true { n["resolved"] = body["resolved"] }; return n }
            return json(threads[i])
        case ("PUT", _), ("DELETE", _):
            for i in threads.indices {
                var notes = threads[i]["notes"] as! [Map]
                guard let k = notes.firstIndex(where: { "\($0["id"]!)" == path[5] }) else { continue }
                if method == "DELETE" { notes.remove(at: k) } else { notes[k]["body"] = body["body"] }
                threads[i]["notes"] = notes
                let changed = method == "DELETE" ? Map() : notes[k]
                if notes.isEmpty { threads.remove(at: i) }
                return json(changed)
            }
            return .nothing
        default: return .nothing
        }
    }

    // MARK: pipelines

    private func pipeline(_ f: Map) -> Map {
        ["id": f["id"]!, "iid": f["iid"]!, "status": f["status"]!, "ref": f["ref"]!, "sha": f["sha"]!, "source": f["source"]!, "created_at": f["created_at"]!, "started_at": f["created_at"]!, "duration": f["duration"]!, "user": person(f["user"] as! String)]
    }

    private mutating func pipelines(_ method: String, _ project: Int, _ name: String, _ path: [String], _ query: [String: String]) -> Answer {
        if path[2] == "pipeline" || path.last == "retry" || path.last == "cancel" {
            var flows = list("flows")
            guard let i = flows.firstIndex(where: { path.count > 3 ? "\($0["id"]!)" == path[3] : $0["project"] as? String == name }) else { return .nothing }
            flows[i]["status"] = path.last == "cancel" ? "canceled" : "running"
            flows[i]["stages"] = (flows[i]["stages"] as! [Map]).map { s in
                var s = s
                s["jobs"] = (s["jobs"] as! [Map]).map { j in
                    var j = j
                    let state = j["status"] as? String
                    if path.last == "cancel", state == "running" || state == "created" { j["status"] = "canceled" }
                    if path.last == "retry", state == "failed" { j["status"] = "running"; j["started_at"] = Date.now.formatted(.iso8601); j["duration"] = NSNull() }
                    return j
                }
                return s
            }
            all["flows"] = flows
            return json(pipeline(flows[i]))
        }
        let own = list("flows").filter { $0["project"] as? String == name && (query["ref"] == nil || $0["ref"] as? String == query["ref"]) && (query["status"] == nil || $0["status"] as? String == query["status"]) }
        if path.count == 3 { return page(own.map(pipeline), query) }
        if let report = tests(path) { return report }
        if path.last == "jobs" { return page((own.first { "\($0["id"]!)" == path[3] }?["stages"] as? [Map] ?? []).flatMap { $0["jobs"] as! [Map] }.map { j in j.merging(gone.contains("\(j["id"]!)") ? [:] : left(by: "\(j["id"]!)")) { $1 } }, query) }
        return own.first { "\($0["id"]!)" == path[3] }.map { json(pipeline($0)) } ?? .nothing
    }

    private mutating func job(_ method: String, _ path: [String]) -> Answer {
        var flows = list("flows")
        for i in flows.indices {
            var stages = flows[i]["stages"] as! [Map]
            for s in stages.indices {
                var jobs = stages[s]["jobs"] as! [Map]
                guard let k = jobs.firstIndex(where: { "\($0["id"]!)" == path[3] }) else { continue }
                if path.last == "trace" {
                    let logs = all["logs"] as! [String: String], state = jobs[k]["status"] as! String
                    return ["manual", "created", "skipped"].contains(state) ? .nothing : Answer(body: Data((logs[path[3]] ?? logs[""]!).utf8), plain: true)
                }
                if path.count > 4, path[4] == "artifacts" { return artifacts(method, path) }
                if method == "POST" {
                    jobs[k]["status"] = path.last == "cancel" ? "canceled" : "running"
                    jobs[k]["started_at"] = Date.now.formatted(.iso8601)
                    jobs[k]["duration"] = NSNull()
                    stages[s]["jobs"] = jobs
                    flows[i]["stages"] = stages
                    all["flows"] = flows
                }
                var j = jobs[k]
                j["ref"] = flows[i]["ref"]
                j["commit"] = list("commits").first { $0["id"] as? String == flows[i]["sha"] as? String }
                j["pipeline"] = ["id": flows[i]["id"]!, "status": flows[i]["status"]!] as Map
                j["runner"] = ["id": 1, "description": "mac-mini-2"] as Map
                j["web_url"] = "https://gitlab.example/\(flows[i]["project"]!)/-/jobs/\(path[3])"
                if !gone.contains(path[3]) { for (key, value) in left(by: path[3]) { j[key] = value } }
                if path[3] == "612" { j["coverage"] = 81.4; j["failure_reason"] = "script_failure" }
                return json(j)
            }
        }
        return deploying(method, path) ?? .nothing
    }

    // MARK: GraphQL

    static var last: Map { ["hasNextPage": false, "endCursor": NSNull()] }
    func graphPerson(_ p: Map) -> Map { ["id": "gid://gitlab/User/\(p["id"]!)", "username": p["username"]!, "name": p["name"]!, "avatarUrl": NSNull()] }

    private func row(_ m: Map) -> Map {
        let full = (m["references"] as! Map)["full"] as! String
        return ["iid": "\(m["iid"]!)", "title": m["title"]!, "draft": m["draft"]!, "state": m["state"]!, "webUrl": m["web_url"]!, "project": ["fullPath": String(full.split(separator: "!")[0])],
                "author": graphPerson(m["author"] as! Map), "reviewers": ["nodes": (m["reviewers"] as! [Map]).map(graphPerson)], "createdAt": m["created_at"]!, "updatedAt": m["updated_at"]!, "sourceBranch": m["source_branch"]!, "targetBranch": m["target_branch"]!,
                "userNotesCount": m["user_notes_count"]!, "conflicts": m["has_conflicts"]!, "approved": m["_approved"]!, "headPipeline": (m["head_pipeline"] as? Map).map { ["status": ($0["status"] as! String).uppercased()] as Any } ?? NSNull(),
                "labels": ["nodes": (m["labels"] as! [Map]).map { ["title": $0["name"]!, "color": $0["color"]!] }], "diffStatsSummary": ["additions": m["_added"]!, "deletions": m["_removed"]!]]
    }

    private func run(_ f: Map) -> Map {
        ["id": "gid://gitlab/Ci::Pipeline/\(f["id"]!)", "iid": "\(f["iid"]!)", "status": (f["status"] as! String).uppercased(), "ref": f["ref"]!, "sha": f["sha"]!, "name": NSNull(), "source": f["source"]!, "createdAt": f["created_at"]!, "startedAt": f["created_at"]!,
         "finishedAt": NSNull(), "duration": f["duration"]!, "user": graphPerson(person(f["user"] as! String))]
    }

    private mutating func graph(_ body: Map) -> Answer {
        let query = body["query"] as? String ?? "", variables = body["variables"] as? Map ?? [:]
        let name = query.split(whereSeparator: { " ({".contains($0) }).dropFirst().first ?? ""
        let mrs = list("mrs"), open = mrs.filter { $0["state"] as? String == "opened" }
        if let answer = broken(String(name), variables) { return answer }
        switch name {
        case "Reviews":
            func nodes(_ keep: (Map) -> Bool) -> Map { ["nodes": open.filter(keep).map(row)] }
            let mine = person(me)["id"] as! Int
            return json(["data": ["currentUser": ["review": nodes { holds($0["reviewers"], mine) }, "assigned": nodes { holds($0["assignees"], mine) }, "created": nodes { ($0["author"] as? Map)?["id"] as? Int == mine }]]])
        case "ProjectReviews":
            let path = variables["path"] as? String ?? "", state = variables["state"] as? String, word = (variables["search"] as? String)?.lowercased()
            let own = mrs.filter { (($0["references"] as! Map)["full"] as! String).hasPrefix(path + "!") && (state == nil || $0["state"] as? String == state) && (word == nil || ($0["title"] as! String).lowercased().contains(word!)) }
            return json(["data": ["project": ["mergeRequests": ["nodes": own.map(row), "pageInfo": ["hasNextPage": false, "endCursor": NSNull()]]]]])
        // rows of a list by their numbers, project by project
        case "Rows":
            var out: Map = [:]
            for i in 0... {
                guard let path = variables["p\(i)"] as? String, let numbers = variables["n\(i)"] as? [String] else { break }
                out["r\(i)"] = ["mergeRequests": ["nodes": numbers.compactMap { n in mrs.first { ($0["references"] as! Map)["full"] as! String == "\(path)!\(n)" } }.map(row)]]
            }
            return json(["data": out])
        case "Pulses":
            let flows = list("flows")
            return json(["data": ["projects": ["nodes": list("projects").map { p -> Map in
                let path = p["path_with_namespace"] as! String
                return ["fullPath": path, "name": p["name"]!, "avatarUrl": NSNull(), "pipelines": ["nodes": flows.filter { $0["project"] as? String == path }.sorted { $0["created_at"] as! String > $1["created_at"] as! String }.prefix(1).map(run)]]
            }]]])
        case "Owners":
            // the stars are Juno's and Sora's, the rest is anybody's of the group
            let text = "* @hoshi\n*.md @ines\n\n[Sky] @juno @sora\n/Sources/Sky/\n\n[Tests] @taro\n/Tests/\n"
            let blobs: [Map] = variables["path"] as? String == "hoshi/planetarium" ? [["path": ".gitlab/CODEOWNERS", "rawBlob": text]] : []
            return json(["data": ["project": ["repository": ["blobs": ["nodes": blobs]]]]])
        case "Names":
            let ids = variables["ids"] as? [String] ?? []
            return json(["data": ["projects": ["nodes": list("projects").filter { p in ids.contains("gid://gitlab/Project/\(p["id"]!)") }.map { ["id": "gid://gitlab/Project/\($0["id"]!)", "fullPath": $0["path_with_namespace"]!] }]]])
        case "Mains":
            let flows = list("flows")
            return json(["data": ["projects": ["nodes": list("projects").map { p -> Map in
                let path = p["path_with_namespace"] as! String
                return ["fullPath": path, "name": p["name"]!, "avatarUrl": NSNull(), "repository": ["rootRef": p["default_branch"] ?? "main"],
                        "pipelines": ["nodes": flows.filter { $0["project"] as? String == path }.sorted { $0["created_at"] as! String > $1["created_at"] as! String }.map(run)]]
            }]]])
        case "Flow":
            let id = (variables["id"] as? String)?.split(separator: "/").last.map(String.init)
            guard let f = list("flows").first(where: { "\($0["id"]!)" == id }) else { return json(["data": ["project": NSNull()]]) }
            var p = run(f)
            let status = f["status"] as! String
            p["cancelable"] = status == "running"
            p["retryable"] = status == "failed" || status == "canceled"
            p["commit"] = ["title": f["title"]!]
            p["downstream"] = ["nodes": [Map]()]
            p["stages"] = ["nodes": (f["stages"] as! [Map]).map { s -> Map in
                ["name": s["name"]!, "status": s["status"]!, "jobs": ["nodes": (s["jobs"] as! [Map]).map { j -> Map in
                    let state = j["status"] as! String
                    return ["id": "gid://gitlab/Ci::Build/\(j["id"]!)", "name": j["name"]!, "status": state.uppercased(), "allowFailure": j["allow_failure"]!, "playable": state == "manual", "retryable": ["success", "failed", "canceled"].contains(state),
                            "cancelable": state == "running", "duration": j["duration"] ?? NSNull(), "startedAt": j["started_at"] ?? NSNull()]
                }]]
            }]
            return json(["data": ["project": ["pipeline": p]]])
        case "Snoozed": return snoozed()
        case "SnoozeTodo": return turn(todo: variables) { $0["snoozed_until"] = $1["snoozeUntil"] }
        case "WakeTodo": return turn(todo: variables) { todo, _ in todo["snoozed_until"] = nil }
        case "RestoreTodo": return turn(todo: variables) { todo, _ in todo["state"] = "pending" }
        case "Typical":
            let times: Map = ["nodes": [["duration": 412], ["duration": 388], ["duration": 431]]]
            return json(["data": ["project": ["own": times, "all": times]]])
        case "OwnEmoji": return json(["data": ["group": (variables["path"] as? String ?? "").hasPrefix("hoshi") ? ["customEmoji": ["nodes": Self.emoji.sorted { $0.key < $1.key }.map { ["name": $0.key, "url": $0.value] }]] as Any : NSNull()]])
        case "Cheers":
            if query.contains("epic(iid") { return json(["data": ["group": ["epic": cheers("\(variables["path"] ?? "")&\(variables["iid"] ?? "")", "Epic")]]]) }
            let issue = query.contains("issue(iid"), full = "\(variables["path"] ?? "")\(issue ? "#" : "!")\(variables["iid"] ?? "")"
            return json(["data": ["project": [issue ? "issue" : "mergeRequest": cheers(full, issue ? "Issue" : "MergeRequest")]]])
        case "Cheer": return cheer(variables["id"] as? String ?? "", variables["name"] as? String ?? "")
        case "Conflicts": return json(["data": ["project": ["mergeRequest": conflicts(variables["path"] as? String ?? "", variables["iid"] as? String ?? "")]]])
        case "ResolveConflicts":
            let input = variables["input"] as? Map ?? [:]
            _ = edit("mrs", "\(input["projectPath"] ?? "")!\(input["iid"] ?? "")") { $0["has_conflicts"] = false; $0["detailed_merge_status"] = "mergeable" }
            return json(["data": ["mergeRequestResolveConflicts": ["errors": [String]()]]])
        case "GroupReviews":
            let state = variables["state"] as? String
            return json(["data": ["group": ["mergeRequests": ["nodes": mrs.filter { state == nil || $0["state"] as? String == state }.map(row), "pageInfo": Self.last]]]])
        default: return plans(String(name), variables) ?? designs(String(name), variables) ?? setups(String(name), query, variables) ?? numbers(String(name), query, variables) ?? paid(String(name), query, variables) ?? json(["errors": [["message": "The demo doesn't know \(name)"]]])
        }
    }
}
