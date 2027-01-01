import Foundation

// What the demo answers to widgets, to questions in GLQL and to the share sheet.

extension World {
    /// Every event of some days: a made-up half a year of work, the same every time for one day.
    func busy(_ query: [String: String]) -> Answer {
        guard let after = query["after"].flatMap(Self.day), let before = query["before"].flatMap(Self.day) else { return .nothing }
        var events: [Map] = []
        var day = before.addingTimeInterval(-86400)
        let author = person(me)
        while day > after {
            let n = Int(day.timeIntervalSince1970 / 86400), weekend = [2, 3].contains(n % 7), mess = Int((UInt32(n) &* 2_654_435_761) >> 7 & 0xFFFF)
            let count = weekend ? (mess % 5 == 0 ? mess % 4 : 0) : mess % 11 == 0 ? 0 : 1 + mess % 13
            for i in 0..<count { events.append(["id": n * 100 + i, "action_name": "pushed to", "created_at": day.addingTimeInterval(Double(9 + i % 10) * 3600).formatted(.iso8601), "author": author]) }
            day.addTimeInterval(-86400)
        }
        // what has a name is told of by itself, and the rest only fills the days
        let named = list("events").filter { e in Self.time(e["created_at"]).map { $0 >= after.addingTimeInterval(86400) && $0 < before } ?? false }
        return page(named + events, query)
    }

    private static func time(_ value: Any?) -> Date? { (value as? String).flatMap { try? Date($0, strategy: .iso8601) } }
    private static func day(_ text: String) -> Date? { try? Date(text, strategy: .iso8601.year().month().day()) }

    /// The language as far as the demo's own questions go: a type, a state, a person, a label, a project.
    func glql(_ block: String) -> Answer {
        func setting(_ name: String) -> String? { block.split(separator: "\n").first { $0.trimmingCharacters(in: .whitespaces).hasPrefix(name + ":") }.map { $0.split(separator: ":", maxSplits: 1).last!.trimmingCharacters(in: CharacterSet(charactersIn: " \"")) } }
        // a value may end with a quote of its own: `label = ~"type::bug"`
        let text = block.split(separator: "\n").first { $0.hasPrefix("query:") }.map { $0.dropFirst(6).trimmingCharacters(in: .whitespaces) } ?? block
        func said(_ name: String) -> String? {
            guard let regex = try? Regex("(?i)\\b\(name)\\s*(=|in|<|>)\\s*(\"[^\"]*\"|~\"[^\"]*\"|[\\w./()-]+)"), let m = text.firstMatch(of: regex), let v = m.output[2].substring else { return nil }
            return v.trimmingCharacters(in: CharacterSet(charactersIn: "\"~"))
        }
        func refuse(_ why: String) -> Answer { Answer(status: 400, body: try! JSONSerialization.data(withJSONObject: ["error": "Error: " + why])) }
        guard text.contains("=") || text.contains("<") || text.contains(">") else { return refuse("Unexpected token at end of input: `\(text)`") }
        let type = said("type")?.lowercased() ?? "issue"
        guard ["issue", "mergerequest", "pipeline"].contains(type) else { return refuse("`\(type)` is not in the demo.") }
        let place = setting("project") ?? said("project"), group = setting("group") ?? said("group")
        guard place != nil || group != nil else { return refuse("`project or group` is required for work items.") }
        func here(_ project: String) -> Bool { place.map { $0 == project } ?? project.hasPrefix(group! + "/") }
        func mine(_ who: String?) -> Int? { who.flatMap { w in w.hasPrefix("currentUser") ? person(me)["id"] as? Int : list("people").first { $0["username"] as? String == w }?["id"] as? Int } }
        func people(_ list: Any?) -> Map { ["nodes": (list as? [Map] ?? []).map(graphPerson)] }

        var found: [Map] = []
        switch type {
        case "pipeline":
            found = list("flows").filter { here($0["project"] as! String) && (said("status") == nil || $0["status"] as? String == said("status")!.lowercased()) }.map { f in
                ["id": f["id"]!, "status": (f["status"] as! String).uppercased(), "ref": f["ref"]!, "name": f["title"]!, "duration": f["duration"]!, "createdAt": f["created_at"]!, "path": "/\(f["project"]!)/-/pipelines/\(f["id"]!)"]
            }
        default:
            let merges = type == "mergerequest", mark = merges ? "!" : "#"
            func nobody(_ name: String, _ list: Any?) -> Bool { said(name)?.lowercased() != "none" || (list as? [Any])?.isEmpty != false }
            let late = said("due") != nil, today = Date.now.formatted(.iso8601.year().month().day())
            let state = said("state"), assignee = mine(said("assignee")), author = mine(said("author")), reviewer = mine(said("reviewer")), label = said("label")
            found = list(merges ? "mrs" : "issues").filter { t in
                let full = (t["references"] as! Map)["full"] as! String
                return here(String(full.split(separator: Character(mark))[0])) && (state == nil || t["state"] as? String == state) && (assignee == nil || holds(t["assignees"], assignee!)) && (reviewer == nil || holds(t["reviewers"], reviewer!))
                    && (author == nil || (t["author"] as? Map)?["id"] as? Int == author) && (label == nil || (t["labels"] as! [Map]).contains { $0["name"] as? String == label })
                    && nobody("assignee", t["assignees"]) && nobody("reviewer", t["reviewers"]) && (!late || (t["due_date"] as? String).map { $0 < today } == true)
            }.map { t in
                var out: Map = ["id": "gid://gitlab/\(merges ? "MergeRequest" : "WorkItem")/\(t["id"]!)", "iid": "\(t["iid"]!)", "title": t["title"]!, "webUrl": t["web_url"]!, "reference": "\(mark)\(t["iid"]!)", "state": t["state"] as? String == "opened" && !merges ? "OPEN" : t["state"]!]
                out["author"] = graphPerson(t["author"] as! Map)
                out["assignees"] = people(t["assignees"])
                out["reviewers"] = people(t["reviewers"])
                out["labels"] = ["nodes": (t["labels"] as! [Map]).map { ["title": $0["name"]!, "color": $0["color"]!] }]
                out["milestone"] = (t["milestone"] as? Map).map { ["title": $0["title"]!] as Any } ?? NSNull()
                out["dueDate"] = t["due_date"] ?? NSNull()
                out["createdAt"] = t["created_at"]
                out["updatedAt"] = t["updated_at"]
                out["approved"] = t["_approved"] ?? NSNull()
                out["draft"] = t["draft"] ?? NSNull()
                return out
            }
        }
        let names = ["due": "dueDate", "created": "createdAt", "updated": "updatedAt", "assignee": "assignees", "reviewer": "reviewers", "label": "labels"]
        let fields: [Map] = (setting("fields") ?? "title").split(separator: ",").map { f in
            let key = f.trimmingCharacters(in: .whitespaces)
            return ["key": key, "label": key == "id" ? "ID" : key.prefix(1).uppercased() + key.dropFirst(), "name": names[key] ?? key, "field": key]
        }
        let most = setting("limit").flatMap(Int.init) ?? 100
        let nodes = found.prefix(most).map { n in fields.reduce(into: n) { $0[$1["key"] as! String] = n[$1["name"] as! String] ?? NSNull() } }
        return json(["data": ["count": found.count, "nodes": nodes, "pageInfo": ["hasNextPage": false, "endCursor": NSNull()]] as Map, "error": NSNull(), "fields": fields, "success": true] as Map)
    }
}
