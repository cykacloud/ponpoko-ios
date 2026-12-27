import Foundation

/// The made-up GitLab as those who run it see it, what its scanners have found, how it does over a while, and its assistant.
extension World {
    private var admin: Map { get { all["admin"] as? Map ?? [:] } set { all["admin"] = newValue } }
    private var weak: [Map] { get { list("weak") } set { all["weak"] = newValue } }
    private var duo: Map { get { all["duo"] as? Map ?? [:] } set { all["duo"] = newValue } }

    // MARK: the instance

    /// nil: not about any of this.
    mutating func instance(_ method: String, _ path: [String], _ query: [String: String], _ body: Map) -> Answer? {
        func only(_ kind: String) -> Answer { json(admin[kind] ?? NSNull()) }
        switch path.first {
        case "application" where path.last == "statistics": return only("counts")
        case "application":
            let kind = path.last ?? ""
            if method == "PUT" { admin[kind] = (admin[kind] as? Map ?? [:]).merging(body) { $1 } }
            return only(kind)
        case "sidekiq": return only("workshop")
        case "license": return only("license")
        case "audit_events": return page(admin["audit"] as? [Map] ?? [], query)
        case "broadcast_messages": return kept("announcements", method, path, query, body.merging(["active": true, "theme": body["theme"] ?? "indigo", "broadcast_type": body["broadcast_type"] ?? "banner"]) { $1 })
        case "applications":
            var made = body
            made["application_name"] = body["name"]; made["callback_url"] = body["redirect_uri"]; made["scopes"] = (body["scopes"] as? String)?.split(separator: " ").map(String.init)
            made["application_id"] = String(repeating: "4c1f02ab", count: 8); made["secret"] = "gloas-" + String(repeating: "demo", count: 8)
            return kept("clients", method, path, query, made)
        case "hooks": return given(method, in: "instance", ["", ""] + path, query, body)
        case "admin" where path.count > 2 && path[1] == "ci": return given(method, in: "instance", ["", ""] + path.dropFirst(2), query, body)
        case "admin":
            if path.count > 3 { return kept("migrations", "PUT", [path[1], path[2]], query, ["status": path[3] == "pause" ? "paused" : "active"]) }
            return page(admin["migrations"] as? [Map] ?? [], query)
        case "runners" where path.count > 1 && path[1] == "all": return page((all["setup"] as? Map)?["runners"] as? [Map] ?? [], query)
        case "users": return account(method, path, query, body)
        default: return nil
        }
    }

    /// How much room each takes, when an administrator asks; those that take the most first, if so asked.
    func weighed(_ items: [Map], _ query: [String: String]) -> [Map] {
        guard query["statistics"] != nil else { return items }
        return items.enumerated().map { i, item in item.merging(["statistics": ["storage_size": Int(9.4e9 / pow(Double(i + 1), 1.7))]]) { $1 } }
    }

    private mutating func kept(_ kind: String, _ method: String, _ path: [String], _ query: [String: String], _ body: Map) -> Answer {
        var items = admin[kind] as? [Map] ?? []
        guard path.count > 1 else {
            guard method == "POST" else { return page(items, query) }
            next += 1
            items.insert(body.merging(["id": next]) { a, _ in a }, at: 0)
            admin[kind] = items
            return json(items[0])
        }
        guard let i = items.firstIndex(where: { "\($0["id"]!)" == path[1] }) else { return .nothing }
        defer { admin[kind] = items }
        if method == "DELETE" { items.remove(at: i); return json(Map()) }
        if method == "PUT" { items[i].merge(body.filter { !($0.value is NSNull) }) { $1 } }
        return json(items[i])
    }

    /// Only what an administrator asks for: everybody else's questions about people are answered as before.
    private mutating func account(_ method: String, _ path: [String], _ query: [String: String], _ body: Map) -> Answer? {
        let everybody = admin["residents"] as? [Map] ?? []
        if path.count == 1 {
            if method == "POST" { return kept("residents", method, path, query, ["state": "active", "created_at": Date.now.formatted(.iso8601), "projects_limit": 100_000, "two_factor_enabled": false, "bot": false, "external": false, "is_admin": body["admin"] ?? false].merging(body) { $1 }) }
            guard let name = query["username"] else {
                // a list of people to choose from asks for those without bots
                guard query["order_by"] != nil else { return nil }
                let word = query["search"]?.lowercased()
                return page(everybody.filter { r in
                    let state = r["state"] as! String, bot = r["bot"] as! Bool
                    return (word == nil || ((r["name"] as! String) + " " + (r["username"] as! String) + " " + (r["email"] as? String ?? "")).lowercased().contains(word!)) && (query["active"] == nil || state == "active") && (query["exclude_active"] == nil || state != "active")
                        && (query["humans"] == nil || !bot) && (query["exclude_humans"] == nil || bot) && (query["admins"] == nil || r["is_admin"] as? Bool == true) && (query["external"] == nil || r["external"] as? Bool == true) && (query["two_factor"] == nil || r["two_factor_enabled"] as? Bool == false)
                }, query)
            }
            return everybody.contains { $0["username"] as? String == name } ? json(everybody.filter { $0["username"] as? String == name }.map { r in r.merging(list("people").first { $0["username"] as? String == name } ?? [:]) { a, _ in a } }) : nil
        }
        guard everybody.contains(where: { "\($0["id"]!)" == path[1] }) else { return nil }
        guard path.count > 2 else { return method == "GET" ? kept("residents", method, path, query, [:]) : kept("residents", method, path, query, body) }
        let states = ["approve": "active", "unblock": "active", "unban": "active", "activate": "active", "block": "blocked", "ban": "banned", "deactivate": "deactivated"]
        switch path[2] {
        case "memberships": return page((admin["memberships"] as? Map)?[path[1]] as? [Map] ?? [], query)
        case "associations_count": return json(["groups_count": 2, "projects_count": 7, "issues_count": 41, "merge_requests_count": 118])
        case "disable_two_factor": return kept("residents", "PUT", ["", path[1]], query, ["two_factor_enabled": false])
        case "reject": return kept("residents", "DELETE", ["", path[1]], query, [:])
        default: return states[path[2]].map { kept("residents", "PUT", ["", path[1]], query, ["state": $0]) }
        }
    }

    // MARK: GraphQL

    mutating func numbers(_ name: String, _ query: String, _ variables: Map) -> Answer? {
        let place = variables["path"] as? String ?? "", kind = query.contains("group(fullPath") ? "group" : "project"
        func answer(_ inside: Map) -> Answer { json(["data": [kind: inside]]) }
        switch name {
        case "Severities":
            var counts: Map = ["critical": 0, "high": 0, "medium": 0, "low": 0, "info": 0, "unknown": 0]
            for w in found(in: place, variables) { counts[(w["severity"] as! String).lowercased()] = counts[(w["severity"] as! String).lowercased()] as! Int + 1 }
            return answer(["vulnerabilitySeveritiesCount": counts])
        case "Vulnerabilities": return answer(["vulnerabilities": ["nodes": found(in: place, variables).map(weakness), "pageInfo": Self.last]])
        case "Vulnerability":
            let id = Int((variables["id"] as? String)?.split(separator: "/").last ?? "")
            return json(["data": ["vulnerability": weak.first { $0["id"] as? Int == id }.map { weakness($0) as Any } ?? NSNull()]])
        case "ConfirmVulnerability", "DismissVulnerability", "ResolveVulnerability", "ReopenVulnerability":
            let input = variables["input"] as? Map ?? [:], id = Int((input["id"] as? String)?.split(separator: "/").last ?? "")
            guard let i = weak.firstIndex(where: { $0["id"] as? Int == id }) else { return .nothing }
            weak[i]["state"] = ["ConfirmVulnerability": "CONFIRMED", "DismissVulnerability": "DISMISSED", "ResolveVulnerability": "RESOLVED"][name] ?? "DETECTED"
            weak[i]["reason"] = input["dismissalReason"] ?? NSNull()
            weak[i]["comment"] = input["comment"] ?? NSNull()
            return json(["data": ["done": ["errors": [String]()]]])
        case "Findings": return answer(["pipeline": ["securityReportFindings": ["nodes": place == "hoshi/ephemeris" ? weak.prefix(2).map(weakness) : [], "pageInfo": Self.last]]])
        case "Insight", "FlowMetrics", "PipelineCounts", "Dora", "Steps": return answer(whiles(name, kind, variables))
        case "Powers": return json(["data": ["currentUser": ["admin": true, "duoChatAvailable": true]]])
        case "AskDuo", "DuoAnswer", "DuoTalks", "DuoMessages", "ForgetTalk": return assistant(name, variables)
        default: return nil
        }
    }

    private func found(in place: String, _ v: Map) -> [Map] {
        let rank = ["CRITICAL", "HIGH", "MEDIUM", "LOW", "INFO", "UNKNOWN"]
        func fits(_ w: Map, _ key: String, _ of: String) -> Bool { (v[key] as? [String]).map { $0.contains(w[of] as! String) } ?? true }
        return weak.filter { w in let p = w["project"] as! String; return (p == place || p.hasPrefix(place + "/")) && fits(w, "state", "state") && fits(w, "severity", "severity") && fits(w, "kind", "kind") }
            .sorted { rank.firstIndex(of: $0["severity"] as! String)! < rank.firstIndex(of: $1["severity"] as! String)! }
    }

    private func weakness(_ w: Map) -> Map {
        let path = w["project"] as! String, spot = w["location"] as! Map, issues = (w["issues"] as? [[Any]] ?? []).compactMap { i in list("issues").first { ($0["references"] as? Map)?["full"] as? String == "\(i[0])#\(i[1])" } }
        return ["id": "gid://gitlab/Vulnerability/\(w["id"]!)", "uuid": "\(w["id"]!)", "title": w["title"]!, "severity": w["severity"]!, "state": w["state"]!, "reportType": w["kind"]!, "detectedAt": w["detected"]!, "resolvedOnDefaultBranch": w["gone"]!, "location": spot,
                "project": ["fullPath": path, "name": list("projects").first { $0["path_with_namespace"] as? String == path }?["name"] ?? path], "description": w["about"]!, "solution": w["solution"]!, "scanner": ["name": w["scanner"]!], "identifiers": w["identifiers"]!, "links": w["links"]!,
                "dismissalReason": w["reason"] ?? NSNull(), "stateComment": w["comment"] ?? NSNull(), "webUrl": "https://gitlab.example/\(path)/-/security/vulnerabilities/\(w["id"]!)", "mergeRequest": NSNull(),
                "blob": (spot["file"] as? String).map { ["blobPath": "/\(path)/-/blob/main/\($0)"] as Any } ?? NSNull(), "issueLinks": ["nodes": issues.map { ["issue": ["iid": "\($0["iid"]!)", "title": $0["title"]!, "state": $0["state"]!, "webUrl": $0["web_url"]!]] }]]
    }

    /// The same every time and yet uneven, as days are.
    private func whiles(_ name: String, _ kind: String, _ v: Map) -> Map {
        func wave(_ i: Int, _ salt: Int) -> Double { let x = sin(Double(i * 12 + salt * 71)) * 43758.5453; return x - x.rounded(.down) }
        let scale = kind == "group" ? 3 : 1, today = Date.now
        func date(_ key: String) -> Date { (v[key] as? String).flatMap { (try? Date($0, strategy: .iso8601)) ?? (try? Date($0, strategy: .iso8601.year().month().day())) } ?? today }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        func days(_ from: Date) -> [Date] {
            let length = today.timeIntervalSince(from) / 86400, step: Calendar.Component = length > 60 ? .month : .day
            return Array(sequence(first: calendar.dateInterval(of: step, for: from)!.start) { calendar.date(byAdding: step, value: 1, to: $0).flatMap { $0 <= today ? $0 : nil } })
        }
        func words(_ d: Date) -> String { d.formatted(.iso8601.year().month().day()) }
        switch name {
        case "Insight":
            let n = Int(today.timeIntervalSince(date("start")) / 86400) * scale
            func count(_ v: Double) -> Map { ["count": max(1, Int(v * Double(n))), "totalTimeToMerge": v * Double(n) * 71_000] }
            return ["merged": count(0.94), "mergedBefore": count(0.71), "opened": count(0.62), "openedBefore": count(0.7), "closed": count(0.8), "closedBefore": count(0.52)]
        case "FlowMetrics": return ["flowMetrics": ["now0": ["value": 19 * scale], "before0": ["value": 14 * scale], "lead": ["value": 5.4], "leadBefore": ["value": 6.1], "cycle": ["value": 2.3], "cycleBefore": ["value": 2.2]]]
        case "PipelineCounts":
            let series = days(date("from")).enumerated().map { i, d -> Map in
                let weekend = calendar.isDateInWeekend(d), all = Int((weekend ? 3 : 9) + wave(i, 1) * 9) * scale * (days(date("from")).count == 12 ? 24 : 1), failed = Int(Double(all) * (0.06 + wave(i, 2) * 0.22))
                return ["label": words(d), "all": "\(all)", "failed": "\(failed)", "passed": "\(all - failed - all / 14)"]
            }
            return ["pipelineAnalytics": ["aggregate": ["durationStatistics": ["p50": 412.0, "p95": 1184.0]], "timeSeries": series]]
        case "Dora":
            func point(_ i: Int, _ d: Any) -> Map { ["date": d, "deploymentFrequency": 0.6 + wave(i, 3) * 1.4, "leadTimeForChanges": 60_000 + wave(i, 4) * 90_000, "timeToRestoreService": 1800 + wave(i, 5) * 9000, "changeFailureRate": wave(i, 6) * 0.2] }
            return ["dora": ["whole": [["date": NSNull(), "deploymentFrequency": 1.3, "leadTimeForChanges": 97_200, "timeToRestoreService": 5400, "changeFailureRate": 0.08] as Map], "parts": days(date("from")).enumerated().map { point($0, words($1)) }]]
        default:
            let jobs: [(String, Double, Double)] = [("test: iPhone", 214, 11.4), ("build", 168, 2.1), ("test: iPad", 151, 6.8), ("snapshots", 96, 3.2), ("lint", 21, 0.4)]
            return ["jobAnalytics": ["nodes": jobs.map { ["name": $0.0, "statistics": ["durationStatistics": ["p50": $0.1], "rate": $0.2]] as Map }]]
        }
    }

    // MARK: Duo

    private mutating func assistant(_ name: String, _ v: Map) -> Answer {
        func said(_ i: Int, _ m: [Any]) -> Map { ["id": "\(i)", "requestId": "\(i / 2)", "role": m[0], "content": m[1], "timestamp": m[2], "errors": [String]()] }
        var talks = duo["talks"] as? [Map] ?? []
        defer { duo["talks"] = talks }
        let number = { (id: Any?) in Int((id as? String)?.split(separator: "/").last ?? "") }
        switch name {
        case "DuoTalks": return json(["data": ["aiConversationThreads": ["nodes": talks.map { ["id": "gid://gitlab/Ai::Conversation::Thread/\($0["id"]!)", "title": $0["title"]!, "lastUpdatedAt": $0["updated"]!] }]]])
        case "DuoMessages": return json(["data": ["aiMessages": ["nodes": (talks.first { $0["id"] as? Int == number(v["talk"]) }?["messages"] as? [[Any]] ?? []).enumerated().map(said)]]])
        case "ForgetTalk":
            talks.removeAll { $0["id"] as? Int == number((v["input"] as? Map)?["threadId"]) }
            return json(["data": ["done": ["errors": [String]()]]])
        case "AskDuo":
            let input = v["input"] as? Map ?? [:], chat = input["chat"] as? Map ?? [:], words = chat["content"] as? String ?? "", now = Date.now.formatted(.iso8601)
            var id = number(input["threadId"])
            if id == nil { next += 1; id = next; talks.insert(["id": next, "title": String(words.prefix(60)), "updated": now, "messages": [[Any]]()], at: 0) }
            let i = talks.firstIndex { $0["id"] as? Int == id } ?? 0
            talks[i]["messages"] = (talks[i]["messages"] as? [[Any]] ?? []) + [["USER", words, now], ["ASSISTANT", Self.reply(words, about: chat["resourceId"] as? String), now]]
            talks[i]["updated"] = now
            return json(["data": ["done": ["requestId": "demo-\(id!)", "threadId": "gid://gitlab/Ai::Conversation::Thread/\(id!)", "errors": [String]()]]])
        default:
            let id = Int(((v["ids"] as? [String])?.first ?? "").split(separator: "-").last ?? ""), last = (talks.first { $0["id"] as? Int == id }?["messages"] as? [[Any]])?.last
            return json(["data": ["aiMessages": ["nodes": last.map { [said(Int.random(in: 1000...9999), $0)] } ?? []]]])
        }
    }

    private static func reply(_ words: String, about: String?) -> String {
        if about?.contains("Build") == true { return "`StationTests.predictsTheNextPass()` failed: the pass begins at **21:14:08**, and the test expects **21:14:07**.\n\nThe second comes from the leap second of the epoch, which is added twice: once when the orbit is read and once more when the time is shown.\n\n```swift\nlet start = epoch.addingTimeInterval(pass.offset)\n```\n\nThe other 40 tests have passed." }
        if about?.contains("Vulnerability") == true { return "A word typed by a person becomes a part of the query. Send it apart from the query instead:\n\n```rust\nsqlx::query_as(\"select * from orbits where name like $1\")\n    .bind(format!(\"%{word}%\"))\n```\n\nThen a quote in the word is only a letter." }
        if about != nil { return "In short:\n\n- the sky is cut into tiles, and only those over the horizon are drawn\n- frames went from 60 to **120 a second** on the oldest phone\n- one question is open: what happens when the phone is turned quickly" }
        return "This is the demo, so the answer was written beforehand. On your own GitLab this is where **GitLab Duo** answers: about code, issues, merge requests and pipelines."
    }
}
