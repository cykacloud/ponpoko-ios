import Foundation

/// Issues with everything around them, boards, milestones, wikis, snippets and epics of the made-up GitLab.
extension World {
    private var time: String { Date.now.formatted(.iso8601) }
    private func words(_ item: Map, _ key: String) -> [String] { (item[key] as? [Map] ?? []).compactMap { ($0["name"] ?? $0["username"]) as? String } }
    private func full(_ item: Map) -> String { (item["references"] as? Map)?["full"] as? String ?? "" }
    private func label(_ name: String) -> Map { list("labels").first { $0["name"] as? String == name } ?? ["name": name, "color": "#8E8A9A"] }
    private func people(_ ids: Any?) -> [Map] { (ids as? [Int] ?? []).compactMap { id in list("people").first { $0["id"] as? Int == id } } }
    private func answer(_ item: Map?) -> Answer { item.map { json($0) } ?? .nothing }

    /// What the parameters of a list leave of it, in their order.
    func sifted(_ items: [Map], _ query: [String: String]) -> [Map] {
        let word = query["search"]?.lowercased(), labels = query["labels"]?.split(separator: ",").map(String.init) ?? []
        let kept = items.filter { m in
            guard query["iids[]"].map({ $0.split(separator: ",").contains("\(m["iid"]!)") }) ?? true, query["state"] == nil || query["state"] == "all" || m["state"] as? String == query["state"] else { return false }
            guard word == nil || "\(m["title"] ?? "") \(m["description"] ?? "")".lowercased().contains(word!) else { return false }
            let who = (m["assignees"] as? [Map] ?? []).compactMap { $0["username"] as? String }, stone = (m["milestone"] as? Map)?["title"] as? String
            if let name = query["assignee_username[]"], !who.contains(name) { return false }
            if let any = query["assignee_id"], who.isEmpty != (any == "None") { return false }
            if let name = query["author_username"], (m["author"] as? Map)?["username"] as? String != name { return false }
            if let title = query["milestone"], title == "None" ? stone != nil : title == "Any" ? stone == nil : stone != title { return false }
            if let turn = query["iteration_id"] {
                let own = m["iteration"] as? Map
                if turn == "None" ? own != nil : turn == "Any" ? own == nil : turn == "Current" ? own?["state"] as? String != "current" : "\(own?["id"] ?? 0)" != turn { return false }
            }
            let readers = (m["reviewers"] as? [Map] ?? []).compactMap { $0["username"] as? String }
            if let name = query["reviewer_username"], !readers.contains(name) { return false }
            if let any = query["reviewer_id"], readers.isEmpty != (any == "None") { return false }
            if let wip = query["wip"], m["draft"] as? Bool != (wip == "yes") { return false }
            if let branch = query["target_branch"], m["target_branch"] as? String != branch { return false }
            if query["confidential"] == "true", m["confidential"] as? Bool != true { return false }
            return Set(labels).isSubset(of: words(m, "labels"))
        }
        let key = ["updated_at": "updated_at", "created_at": "created_at", "due_date": "due_date", "title": "title", "popularity": "user_notes_count"][query["order_by"] ?? ""] ?? "updated_at"
        func less(_ a: Map, _ b: Map) -> Bool? {
            if let x = a[key] as? Int, let y = b[key] as? Int { return x == y ? nil : x < y }
            guard let x = a[key] as? String else { return b[key] is String ? false : nil }
            // what has no date stands last, whichever way the list goes
            guard let y = b[key] as? String else { return true }
            return x == y ? nil : (x < y) == (query["sort"] == "asc")
        }
        let numbers = key == "user_notes_count"
        return kept.enumerated().sorted { a, b in less(a.element, b.element).map { numbers ? $0 == (query["sort"] == "asc") : $0 } ?? (a.offset < b.offset) }.map(\.element)
    }

    // MARK: REST, a project's or a group's

    /// `project` nil: the group's own.
    mutating func planning(_ method: String, _ project: Map?, _ path: [String], _ query: [String: String], _ body: Map) -> Answer {
        let id = project?["id"] as? Int
        let own = { (m: Map) in id == nil || m["project_id"] as? Int == id }
        switch path[2] {
        case "labels": return page(list("labels"), query)
        case "members": return page(list("people").filter { query["query"] == nil || ($0["name"] as! String).lowercased().contains(query["query"]!.lowercased()) }, query)
        case "merge_requests": return page(sifted(list("mrs").filter(own), query), query)
        case "issues":
            if path.count > 3 { return issue(method, project!["path_with_namespace"] as! String, path, query, body) }
            if method == "POST" { return create(project!, body) }
            return page(sifted(list("issues").filter(own), query), query)
        case "issues_statistics":
            let of = sifted(list("issues").filter(own), query), open = of.count { $0["state"] as? String == "opened" }
            return json(["statistics": ["counts": ["all": of.count, "closed": of.count - open, "opened": open]]])
        case "milestones": return milestone(method, id, path, query, body)
        case "wikis": return wiki(method, path, body)
        default: return .nothing
        }
    }

    private mutating func create(_ p: Map, _ body: Map) -> Answer {
        next += 1
        let iid = (list("issues").compactMap { $0["iid"] as? Int }.max() ?? 0) + 1, name = p["path_with_namespace"] as! String
        var new: Map = ["id": next, "iid": iid, "project_id": p["id"]!, "title": "", "description": "", "state": "opened", "created_at": time, "updated_at": time, "author": person(me), "assignees": [Map](), "labels": [Map](),
                        "user_notes_count": 0, "subscribed": true, "web_url": "https://gitlab.example/\(name)/-/issues/\(iid)", "references": ["short": "#\(iid)", "relative": "#\(iid)", "full": "\(name)#\(iid)"]]
        change(&new, body)
        all["issues"] = [new] + list("issues")
        return json(new)
    }

    /// An empty text takes a day away.
    private func day(_ value: Any?) -> Any { value.flatMap { $0 as? String }.flatMap { $0.isEmpty ? nil : $0 } ?? NSNull() }

    /// What somebody has written into the fields of an issue or an epic.
    /// An issue, or a merge request: what they both have is changed the same way.
    func change(_ i: inout Map, _ body: Map) {
        for key in ["title", "description", "due_date", "start_date", "weight", "confidential"] { if let v = body[key] { i[key] = key.hasSuffix("date") ? day(v) : v } }
        if let v = body["due_date_fixed"] { i["due_date"] = v }
        if let v = body["start_date_fixed"] { i["start_date"] = v }
        func names(_ key: String) -> [String]? { (body[key] as? String)?.split(separator: ",").map(String.init) }
        if let all = names("labels") { i["labels"] = all.map(label) }
        if let new = names("add_labels") { i["labels"] = (i["labels"] as? [Map] ?? []).filter { !new.contains($0["name"] as! String) } + new.map(label) }
        if let gone = names("remove_labels") { i["labels"] = (i["labels"] as? [Map] ?? []).filter { !gone.contains($0["name"] as! String) } }
        if body["reviewer_ids"] != nil { i["reviewers"] = people(body["reviewer_ids"]) }
        if body["assignee_ids"] != nil { i["assignees"] = people(body["assignee_ids"]) }
        if let stone = body["milestone_id"] { i["milestone"] = list("milestones").first { $0["id"] as? Int == stone as? Int } ?? NSNull() }
        if let event = body["state_event"] as? String { i["state"] = event == "close" ? "closed" : "opened"; i["_status"] = nil }
        i["updated_at"] = time
    }

    private mutating func issue(_ method: String, _ project: String, _ path: [String], _ query: [String: String], _ body: Map) -> Answer {
        let whole = "\(project)#\(path[3])"
        guard let one = list("issues").first(where: { full($0) == whole }) else { return .nothing }
        switch path.count > 4 ? path[4] : "" {
        case "":
            if method == "DELETE" { all["issues"] = list("issues").filter { full($0) != whole }; return Answer(status: 204) }
            let then = self
            return method == "PUT" ? edit("issues", whole) { then.change(&$0, body) } : json(one)
        case "award_emoji": return reactions(on: whole)
        case "subscribe", "unsubscribe": return edit("issues", whole) { $0["subscribed"] = path[4] == "subscribe" }
        case "todo":
            next += 1
            all["todos"] = [["id": next, "action_name": "marked", "target_type": "Issue", "target_url": one["web_url"]!, "body": one["title"]!, "state": "pending", "created_at": time, "author": person(me), "target": one] as Map] + list("todos")
            return json(Map())
        case "move":
            guard let p = list("projects").first(where: { $0["id"] as? Int == body["to_project_id"] as? Int }) else { return .nothing }
            let name = p["path_with_namespace"] as! String
            return edit("issues", whole) { $0["project_id"] = p["id"]; $0["references"] = ["short": "#\(path[3])", "relative": "#\(path[3])", "full": "\(name)#\(path[3])"]; $0["web_url"] = "https://gitlab.example/\(name)/-/issues/\(path[3])" }
        case "time_estimate", "reset_time_estimate", "add_spent_time", "reset_spent_time":
            var stats = one["time_stats"] as? Map ?? [:]
            let seconds = Self.seconds(body["duration"] as? String ?? ""), planned = path[4].hasSuffix("estimate")
            let total = path[4].hasPrefix("reset") ? 0 : planned ? seconds : max(0, (stats["total_time_spent"] as? Int ?? 0) + seconds)
            stats[planned ? "time_estimate" : "total_time_spent"] = total
            stats[planned ? "human_time_estimate" : "human_total_time_spent"] = total == 0 ? NSNull() : Self.said(total)
            _ = edit("issues", whole) { $0["time_stats"] = stats }
            return json(stats)
        case "links":
            var links = all["links"] as! [String: [Map]]
            if method == "GET" {
                return json((links[whole] ?? []).compactMap { l -> Map? in
                    guard var other = list("issues").first(where: { full($0) == "\(l["project"] ?? project)#\(l["iid"]!)" }) else { return nil }
                    other["issue_link_id"] = l["link"]
                    other["link_type"] = l["type"]
                    return other
                })
            }
            if method == "DELETE" { links = links.mapValues { $0.filter { "\($0["link"]!)" != path.last } } } else {
                next += 1
                links[whole, default: []].append(["link": next, "type": body["link_type"] ?? "relates_to", "iid": Int(body["target_issue_iid"] as? String ?? "") ?? 0, "project": body["target_project_id"] ?? project])
            }
            all["links"] = links
            return json(Map())
        case "related_merge_requests":
            let mine = (all["closing"] as! [String: [Int]])[whole] ?? []
            return json(list("mrs").filter { mine.contains($0["iid"] as! Int) && full($0).hasPrefix(project + "!") })
        default: return talk(whole, method, path, body)
        }
    }

    /// `1h 30m`: a day has eight hours here, as in GitLab.
    private static func seconds(_ text: String) -> Int {
        let sign = text.hasPrefix("-") ? -1 : 1, units: [Character: Int] = ["w": 144_000, "d": 28800, "h": 3600, "m": 60]
        return sign * text.matches(of: /([\d.]+)\s*([wdhm])/).reduce(0) { $0 + Int((Double($1.1) ?? 0) * Double(units[$1.2.first!] ?? 0)) }
    }
    private static func said(_ s: Int) -> String { [(s / 28800, "d"), (s % 28800 / 3600, "h"), (s % 3600 / 60, "m")].filter { $0.0 > 0 }.map { "\($0.0)\($0.1)" }.joined(separator: " ") }

    private mutating func milestone(_ method: String, _ project: Int?, _ path: [String], _ query: [String: String], _ body: Map) -> Answer {
        var stones = list("milestones")
        if path.count > 3 {
            guard let i = stones.firstIndex(where: { "\($0["id"]!)" == path[3] }) else { return .nothing }
            if method == "DELETE" { stones.remove(at: i); all["milestones"] = stones; return Answer(status: 204) }
            for key in ["title", "description", "due_date", "start_date"] { if let v = body[key] { stones[i][key] = key.hasSuffix("date") ? day(v) : v } }
            if let event = body["state_event"] as? String { stones[i]["state"] = event == "close" ? "closed" : "active" }
            all["milestones"] = stones
            return json(stones[i])
        }
        if method == "POST" {
            next += 1
            let iid = next - 89_900, home = project == nil ? "groups/hoshi" : "hoshi/planetarium"
            let new = body.merging(["due_date": day(body["due_date"]), "start_date": day(body["start_date"]), "id": next, "iid": iid, "state": "active", project == nil ? "group_id" : "project_id": project ?? 10, "web_url": "https://gitlab.example/\(home)/-/milestones/\(iid)"]) { $1 }
            all["milestones"] = [new] + stones
            return json(new)
        }
        return page(stones.filter { m in
            let own = project == nil ? m["group_id"] != nil : m["project_id"] as? Int == project
            return (own || query["include_ancestors"] == "true" && m["group_id"] != nil) && (query["iids[]"] == nil || "\(m["iid"]!)" == query["iids[]"]) && (query["state"] == nil || m["state"] as? String == query["state"])
                && (query["search"] == nil || (m["title"] as! String).lowercased().contains(query["search"]!.lowercased()))
        }, query)
    }

    private mutating func wiki(_ method: String, _ path: [String], _ body: Map) -> Answer {
        var pages = list("wiki")
        if path.count == 3, method == "GET" { return json(pages.map { p in var p = p; p["content"] = nil; return p }.sorted { ($0["slug"] as! String) < ($1["slug"] as! String) }) }
        func made(_ old: Map) -> Map {
            var p = old
            if let title = body["title"] as? String {
                p["slug"] = title.replacing(" ", with: "-")
                p["title"] = title.split(separator: "/").last.map { $0.replacing("-", with: " ") } ?? title
            }
            if let text = body["content"] { p["content"] = text }
            return p
        }
        if path.count == 3 { let new = made(["format": "markdown"]); all["wiki"] = pages + [new]; return json(new) }
        guard let i = pages.firstIndex(where: { $0["slug"] as? String == path[3] }) else { return .nothing }
        if method == "DELETE" { pages.remove(at: i); all["wiki"] = pages; return Answer(status: 204) }
        if method == "PUT" { pages[i] = made(pages[i]); all["wiki"] = pages }
        return json(pages[i])
    }

    mutating func snippet(_ method: String, _ project: Int?, _ path: [String], _ query: [String: String], _ body: Map) -> Answer {
        var items = list("snippets")
        func shown(_ s: Map) -> Map { var s = s; s["_texts"] = nil; return s }
        func filled(_ old: Map, _ id: Int) -> Map {
            var s = old
            var texts = s["_texts"] as? [String: String] ?? [:], names = (s["files"] as? [Map] ?? []).compactMap { $0["path"] as? String }
            for key in ["title", "description", "visibility"] { if let v = body[key] { s[key] = v } }
            for f in body["files"] as? [Map] ?? [] {
                let name = f["file_path"] as? String ?? "", action = f["action"] as? String ?? "create"
                if action == "delete" { texts[name] = nil; names.removeAll { $0 == name }; continue }
                if let old = f["previous_path"] as? String, let k = names.firstIndex(of: old) { names[k] = name; texts[old] = nil } else if !names.contains(name) { names.append(name) }
                texts[name] = f["content"] as? String ?? ""
            }
            let home = "https://gitlab.example/\(project == nil ? "" : "hoshi/planetarium/")-/snippets/\(id)"
            s["files"] = names.map { ["path": $0, "raw_url": "\(home)/raw/main/\($0)"] }
            s["file_name"] = names.first ?? ""
            s["_texts"] = texts
            s["updated_at"] = time
            s["web_url"] = home
            return s
        }
        guard let id = path.first else {
            if method == "POST" {
                next += 1
                let new = filled(["id": next, "author": person(me), "created_at": time, "project_id": project ?? NSNull()], next)
                all["snippets"] = [new] + items
                return json(shown(new))
            }
            return page(items.filter { $0["project_id"] as? Int == project }.map(shown), query)
        }
        guard let i = items.firstIndex(where: { "\($0["id"]!)" == id }) else { return .nothing }
        if path.last == "raw", let texts = items[i]["_texts"] as? [String: String], let text = path.count > 3 ? texts[path[3]] : texts.values.first { return Answer(body: Data(text.utf8), plain: true) }
        if method == "DELETE" { items.remove(at: i); all["snippets"] = items; return Answer(status: 204) }
        if method == "PUT" { items[i] = filled(items[i], items[i]["id"] as! Int); all["snippets"] = items }
        return json(shown(items[i]))
    }

    mutating func epic(_ method: String, _ path: [String], _ query: [String: String], _ body: Map) -> Answer {
        guard path.count > 3 else {
            guard method == "POST" else { return page(sifted(list("epics"), query), query) }
            next += 1
            let iid = (list("epics").compactMap { $0["iid"] as? Int }.max() ?? 0) + 1
            var new: Map = ["id": next, "iid": iid, "group_id": 10, "state": "opened", "created_at": time, "author": person(me), "labels": [Map](), "web_url": "https://gitlab.example/groups/hoshi/-/epics/\(iid)",
                            "references": ["short": "&\(iid)", "relative": "&\(iid)", "full": "hoshi&\(iid)"], "_items": [Int]()]
            change(&new, body)
            all["epics"] = [new] + list("epics")
            return json(new)
        }
        // what is said under one goes by its number over the whole server
        if path.count > 4, ["discussions", "notes"].contains(path[4]) {
            guard let e = list("epics").first(where: { "\($0["id"]!)" == path[3] }) else { return .nothing }
            return talk(full(e), method, path, body)
        }
        let whole = "hoshi&\(path[3])"
        guard let e = list("epics").first(where: { full($0) == whole }) else { return .nothing }
        switch path.count > 4 ? path[4] : "" {
        case "award_emoji": return reactions(on: whole)
        case "epics": return json(list("epics").filter { $0["parent_iid"] as? Int == e["iid"] as? Int })
        case "issues":
            let mine = e["_items"] as? [Int] ?? []
            if method == "POST" {
                let added = list("issues").first { "\($0["id"]!)" == path[5] }?["iid"] as? Int ?? 0
                return edit("epics", whole) { $0["_items"] = mine + [added] }
            }
            return json(list("issues").filter { mine.contains($0["iid"] as! Int) && $0["project_id"] as? Int == 101 })
        default:
            if method == "DELETE" { all["epics"] = list("epics").filter { full($0) != whole }; return Answer(status: 204) }
            let then = self
            return method == "PUT" ? edit("epics", whole) { then.change(&$0, body) } : json(e)
        }
    }

    // MARK: GraphQL

    private func column(_ l: Map, _ lists: [Map], _ own: [Map]) -> [Map] {
        let names = Set(lists.filter { $0["type"] as? String == "label" }.map { $0["title"] as! String })
        return own.filter { i in
            let open = i["state"] as? String == "opened", has = Set(words(i, "labels"))
            switch l["type"] as? String { case "closed": return !open; case "backlog": return open && has.isDisjoint(with: names); default: return open && has.contains(l["title"] as! String) }
        }
    }

    private func member(_ i: Map) -> Map {
        ["id": "gid://gitlab/WorkItem/\(i["id"]!)", "iid": "\(i["iid"]!)", "title": i["title"]!, "state": i["state"] as? String == "opened" ? "OPEN" : "CLOSED", "webUrl": i["web_url"]!, "workItemType": ["name": i["issue_type"] as? String == "task" ? "Task" : "Issue"]]
    }

    mutating func plans(_ name: String, _ variables: Map) -> Answer? {
        let path = variables["path"] as? String ?? "", input = variables["input"] as? Map ?? [:]
        let field = path == "hoshi" ? "group" : "project"
        func number(_ id: Any?) -> Int { Int((id as? String ?? "").split(separator: "/").last ?? "") ?? 0 }
        func number(_ key: String) -> Int { number(input[key] as Any?) }
        func own(_ m: Map) -> Bool { path == "hoshi" || full(m).hasPrefix(path + "#") }
        let fine = json(["data": ["done": ["errors": [String]()]]])
        var boards = list("boards")
        switch name {
        case "Milestones":
            let state = variables["state"] as? String, word = (variables["search"] as? String)?.lowercased(), issues = list("issues")
            let stones = list("milestones").filter { (state == nil || $0["state"] as? String == state) && (word == nil || ($0["title"] as! String).lowercased().contains(word!)) }
            return json(["data": [field: ["milestones": ["nodes": stones.map { m -> Map in
                let of = issues.filter { ($0["milestone"] as? Map)?["id"] as? Int == m["id"] as? Int }
                return ["id": "gid://gitlab/Milestone/\(m["id"]!)", "iid": "\(m["iid"]!)", "title": m["title"]!, "state": m["state"]!, "dueDate": m["due_date"] ?? NSNull(), "startDate": m["start_date"] ?? NSNull(), "expired": false,
                        "webPath": URL(string: m["web_url"] as! String)!.path(), "stats": ["totalIssuesCount": of.count, "closedIssuesCount": of.count { $0["state"] as? String == "closed" }]]
            }, "pageInfo": Self.last]]]])
        case "Boards": return json(["data": [field: ["boards": ["nodes": boards.map { ["id": "gid://gitlab/Board/\($0["id"]!)", "name": $0["name"]!] }]]]])
        case "Board", "Cards":
            guard let b = boards.first(where: { "gid://gitlab/Board/\($0["id"]!)" == variables["id"] as? String }) else { return json(["data": [field: ["board": NSNull()]]]) }
            let lists = b["lists"] as! [Map], filter = variables["filter"] as? Map ?? [:]
            var query: [String: String] = [:]
            query["labels"] = (filter["labelName"] as? [String])?.joined(separator: ",")
            query["assignee_username[]"] = filter["assigneeUsername"] as? String
            query["author_username"] = filter["authorUsername"] as? String
            query["milestone"] = filter["milestoneTitle"] as? String
            query["search"] = filter["search"] as? String
            query["iteration_id"] = (filter["iterationWildcardId"] as? String)?.capitalized ?? (filter["iterationId"] as? [String])?.first?.split(separator: "/").last.map(String.init)
            let kept = Set(sifted(list("issues"), query).map(full)), issues = list("issues").filter { own($0) && kept.contains(full($0)) }
            if name == "Board" {
                return json(["data": [field: ["board": ["name": b["name"]!, "lists": ["nodes": lists.map { l -> Map in
                    let type = l["type"] as! String, title = l["title"] as! String
                    return ["id": "gid://gitlab/List/\(l["id"]!)", "listType": type, "title": title, "label": type == "label" ? ["title": title, "color": label(title)["color"]!] as Any : NSNull(), "issuesCount": column(l, lists, issues).count]
                }]]]]])
            }
            guard let l = lists.first(where: { "gid://gitlab/List/\($0["id"]!)" == variables["list"] as? String }) else { return .nothing }
            let cards = column(l, lists, issues)
            return json(["data": [field: ["board": ["lists": ["nodes": [["issuesCount": cards.count, "issues": ["pageInfo": Self.last, "nodes": cards.map { i -> Map in
                ["id": "gid://gitlab/Issue/\(i["id"]!)", "iid": "\(i["iid"]!)", "projectId": i["project_id"]!, "title": i["title"]!, "webUrl": i["web_url"]!, "reference": full(i), "state": i["state"]!, "confidential": i["confidential"] ?? false,
                 "dueDate": i["due_date"] ?? NSNull(), "userNotesCount": i["user_notes_count"]!, "createdAt": i["created_at"]!, "updatedAt": i["updated_at"]!, "milestone": (i["milestone"] as? Map).map { ["title": $0["title"]!] as Any } ?? NSNull(),
                 "assignees": ["nodes": (i["assignees"] as! [Map]).map(graphPerson)], "labels": ["nodes": (i["labels"] as! [Map]).map { ["title": $0["name"]!, "color": $0["color"]!] }]]
            }]]]]]]]])
        case "Happenings":
            let id = number(variables["id"])
            return json(["data": ["project": ["incidentManagementTimelineEvents": ["nodes": list("happenings").filter { $0["_issue"] as? Int == id }]]]])
        case "AddHappening":
            all["happenings"] = list("happenings") + [["id": "gid://gitlab/IncidentManagement::TimelineEvent/\(list("happenings").count + 100)", "_issue": number(input["incidentId"]), "note": input["note"]!, "occurredAt": input["occurredAt"]!, "editable": true, "author": ["name": person(me)["name"]!]]]
            return fine
        case "DeleteHappening": all["happenings"] = list("happenings").filter { $0["id"] as? String != input["id"] as? String }; return fine
        case "SetSeverity":
            _ = edit("issues", "\(input["projectPath"] ?? "")#\(input["iid"] ?? "")") { $0["severity"] = input["severity"] }
            return fine
        case "MoveCard":
            let lists = boards.first { $0["id"] as? Int == number("boardId") }?["lists"] as? [Map] ?? []
            func list(_ key: String) -> Map? { lists.first { $0["id"] as? Int == number(key) } }
            var issues = self.list("issues")
            guard let i = issues.firstIndex(where: { full($0) == "\(input["projectPath"] ?? "")#\(input["iid"] ?? "")" }) else { return .nothing }
            var one = issues.remove(at: i)
            if let from = list("fromListId"), let to = list("toListId") {
                var names = words(one, "labels")
                if from["type"] as? String == "label" { names.removeAll { $0 == from["title"] as? String } }
                if to["type"] as? String == "label" { names.append(to["title"] as! String) }
                one["labels"] = names.map(label)
                one["state"] = to["type"] as? String == "closed" ? "closed" : "opened"
            }
            let after = issues.firstIndex { $0["id"] as? Int == number("moveBeforeId") }.map { $0 + 1 }
            issues.insert(one, at: after ?? issues.firstIndex { $0["id"] as? Int == number("moveAfterId") } ?? min(i, issues.count))
            all["issues"] = issues
            return fine
        case "CreateBoard":
            next += 1
            boards.append(["id": next, "name": input["name"]!, "lists": [["id": next * 10, "type": "backlog", "title": "Open"], ["id": next * 10 + 1, "type": "closed", "title": "Closed"]]])
            all["boards"] = boards
            return json(["data": ["done": ["board": ["id": "gid://gitlab/Board/\(next)"], "errors": [String]()]]])
        case "RenameBoard", "DeleteBoard", "AddColumn", "DeleteColumn", "MoveColumn":
            next += 1
            for i in boards.indices {
                var lists = boards[i]["lists"] as! [Map]
                switch name {
                case "RenameBoard": if boards[i]["id"] as? Int == number("id") { boards[i]["name"] = input["name"] }
                case "AddColumn":
                    guard boards[i]["id"] as? Int == number("boardId"), let l = list("labels").first(where: { $0["id"] as? Int == number("labelId") }) else { continue }
                    lists.insert(["id": next, "type": "label", "title": l["name"]!], at: max(0, lists.count - 1))
                case "DeleteColumn": lists.removeAll { $0["id"] as? Int == number("listId") }
                case "MoveColumn":
                    guard let k = lists.firstIndex(where: { $0["id"] as? Int == number("listId") }) else { continue }
                    lists.insert(lists.remove(at: k), at: min(lists.count, (input["position"] as? Int ?? 0) + 1))
                default: break
                }
                boards[i]["lists"] = lists
            }
            if name == "DeleteBoard" { boards.removeAll { $0["id"] as? Int == number("id") } }
            all["boards"] = boards
            return fine
        case "Family":
            let whole = "\(path)#\(variables["iid"] ?? "")", families = all["family"] as! [String: [Int]], issues = list("issues")
            guard let one = issues.first(where: { full($0) == whole }), let iid = one["iid"] as? Int else { return json(["data": ["project": NSNull()]]) }
            let parent = families.first { $0.value.contains(iid) }.flatMap { f in issues.first { full($0) == f.key } }
            let children = (families[whole] ?? []).compactMap { n in issues.first { full($0) == "\(path)#\(n)" } }
            return json(["data": ["project": ["workItemTypes": ["nodes": [["id": "gid://gitlab/WorkItems::Type/5", "name": "Task"]]], "workItems": ["nodes": [["id": "gid://gitlab/WorkItem/\(one["id"]!)", "widgets": [
                [:] as Map, ["parent": parent.map { member($0) as Any } ?? NSNull(), "children": ["nodes": children.map(member)]] as Map,
            ]]]]]]])
        case "AddTask":
            guard let p = list("projects").first(where: { $0["path_with_namespace"] as? String == input["projectPath"] as? String }) else { return .nothing }
            let parent = ((input["hierarchyWidget"] as? Map)?["parentId"] as? String)?.split(separator: "/").last.flatMap { Int($0) }
            _ = create(p, ["title": input["title"] ?? ""])
            var issues = list("issues"), families = all["family"] as! [String: [Int]]
            issues[0]["issue_type"] = "task"
            if let of = issues.first(where: { $0["id"] as? Int == parent }) { families[full(of), default: []].append(issues[0]["iid"] as! Int) }
            all["issues"] = issues
            all["family"] = families
            return fine
        case "SetTask":
            guard let one = list("issues").first(where: { $0["id"] as? Int == number("id") }) else { return .nothing }
            _ = edit("issues", full(one)) { $0["state"] = input["stateEvent"] as? String == "CLOSE" ? "closed" : "opened" }
            return fine
        case "PartTask":
            guard let one = list("issues").first(where: { $0["id"] as? Int == number("id") }) else { return .nothing }
            all["family"] = (all["family"] as! [String: [Int]]).mapValues { $0.filter { $0 != one["iid"] as? Int } }
            return fine
        default: return nil
        }
    }
}
