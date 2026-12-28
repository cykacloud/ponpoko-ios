import Foundation

/// What a paid GitLab adds to issues and numbers in the made-up one, and what the lines of a comment beginning with `/` do.
extension World {
    private static let statuses: [(String, String, String)] = [("To do", "#737278", "to_do"), ("In progress", "#1f75cb", "in_progress"), ("In review", "#7759C2", "in_progress"), ("Done", "#108548", "done"), ("Won't do", "#DD2B0E", "canceled")]
    private func whole(_ m: Map) -> String { (m["references"] as? Map)?["full"] as? String ?? "" }
    private func status(_ i: Int) -> Map { let s = Self.statuses[i]; return ["id": "gid://gitlab/WorkItems::Statuses::SystemDefined::Status/\(i + 1)", "name": s.0, "color": s.1, "category": s.2] }
    private func status(of issue: Map) -> Int {
        if let own = issue["_status"] as? Int { return own }
        if issue["state"] as? String == "closed" { return 3 }
        let labels = (issue["labels"] as? [Map] ?? []).compactMap { $0["name"] as? String }
        return labels.contains("in review") ? 2 : labels.contains("doing") ? 1 : 0
    }
    private func turn(_ i: Map) -> Map {
        ["id": "gid://gitlab/Iteration/\(i["id"]!)", "title": i["title"] ?? NSNull(), "description": NSNull(), "startDate": i["start_date"]!, "dueDate": i["due_date"]!, "state": i["state"]!, "webUrl": i["web_url"]!, "iterationCadence": ["id": "gid://gitlab/Iterations::Cadence/70", "title": "Sky team"]]
    }
    /// A finished status closes an issue, and one that isn't opens it again.
    private func put(_ n: Int, on issue: inout Map) { issue["_status"] = n; issue["state"] = n >= 3 ? "closed" : "opened" }
    private func plan(_ id: Int?, for issue: inout Map) { issue["iteration"] = list("iterations").first { $0["id"] as? Int == id } ?? NSNull() }

    mutating func paid(_ name: String, _ query: String, _ v: Map) -> Answer? {
        let path = v["path"] as? String ?? "", input = v["input"] as? Map ?? [:], field = query.contains("group(fullPath") ? "group" : "project"
        func number(_ id: Any?) -> Int { Int((id as? String ?? "").split(separator: "/").last ?? "") ?? 0 }
        func answer(_ inside: Map) -> Answer { json(["data": [field: inside]]) }
        let fine = json(["data": ["done": ["errors": [String]()]]])
        switch name {
        case "Standing":
            guard let one = list("issues").first(where: { whole($0) == "\(path)#\(v["iid"] ?? "")" }) else { return answer(["workItems": ["nodes": [Map]()]]) }
            let widgets: [Map] = [["type": "STATUS", "status": status(status(of: one))], ["type": "ITERATION", "iteration": (one["iteration"] as? Map).map { turn($0) as Any } ?? NSNull()]]
            return answer(["workItems": ["nodes": [["id": "gid://gitlab/WorkItem/\(one["id"]!)", "workItemType": ["widgetDefinitions": [[:] as Map, ["allowedStatuses": Self.statuses.indices.map(status)]]], "widgets": widgets] as Map]]])
        case "SetStatus", "SetIteration":
            guard let one = list("issues").first(where: { $0["id"] as? Int == number(input["id"]) }) else { return .nothing }
            let then = self
            _ = edit("issues", whole(one)) { i in
                if name == "SetStatus" { then.put(number((input["statusWidget"] as? Map)?["status"]) - 1, on: &i) } else { then.plan(number((input["iterationWidget"] as? Map)?["iterationId"]), for: &i) }
            }
            return fine
        case "Iterations":
            let state = v["state"] as? String, word = (v["search"] as? String)?.lowercased()
            let kept = list("iterations").filter { i in let s = i["state"] as? String; return state == "all" || (state == "opened" ? s != "closed" : s == state) }.filter { _ in word == nil || "sky team".contains(word!) }
            return answer(["iterations": ["nodes": (state == "opened" ? kept : kept.reversed()).map(turn), "pageInfo": Self.last]])
        case "Iteration": return answer(["iterations": ["nodes": list("iterations").filter { $0["id"] as? Int == number(v["id"]) }.map(turn)]])
        case "ValueStreams", "Pace", "Passed": return answer(["valueStreams": ["nodes": streams(name, query, v, group: field == "group")]])
        case "QuickActions":
            let epic = field == "group", issue = query.contains("issue(iid")
            let one = list(epic ? "epics" : issue ? "issues" : "mrs").first { whole($0) == "\(path)\(epic ? "&" : issue ? "#" : "!")\(v["iid"] ?? "")" } ?? [:]
            let what: Map = ["availableQuickActions": commands(one, issue: issue, epic: epic)]
            return json(["data": ["place": epic ? ["things": ["nodes": [what]]] : ["thing": what]]])
        default: return nil
        }
    }

    // MARK: how work goes

    private func streams(_ name: String, _ query: String, _ v: Map, group: Bool) -> [Map] {
        // seconds a half stays within, how many, and how it was before
        let stages: [(String, String, String, Double, Int, Double)] = [
            ("Issue", "Issue created", "Issue first associated with a milestone or first added to a board", 93_600, 34, 118_000), ("Plan", "Issue first associated with a milestone or first added to a board", "Issue first mentioned in a commit", 201_600, 27, 188_000),
            ("Code", "Issue first mentioned in a commit", "Merge request created", 79_200, 31, 104_000), ("Test", "Merge request last build started", "Merge request last build finished", 412, 58, 455),
            ("Review", "Merge request created", "Merge request merged", 58_300, 29, 91_000), ("Staging", "Merge request merged", "Merge request first deployed to production", 151_200, 22, 149_800),
        ]
        let all = [(11, "Delivery", 0..<6), (12, "Reviews only", 3..<5)]
        let scale = group ? 3 : 1, past = !query.contains(Date.now.formatted(.iso8601.year().month().day())), asked = all.filter { query.contains("ValueStream/\($0.0)\"") || !query.contains("valueStreams(id") }
        return asked.map { id, title, part in
            ["id": "gid://gitlab/Analytics::CycleAnalytics::ValueStream/\(id)", "name": title, "stages": part.filter { v["stage"] == nil || v["stage"] as? String == "gid://gitlab/Analytics::CycleAnalytics::Stage/\(id * 10 + $0)" }.map { n -> Map in
                let s = stages[n]
                var out: Map = ["id": "gid://gitlab/Analytics::CycleAnalytics::Stage/\(id * 10 + n)", "name": s.0, "custom": false, "hidden": false, "startEventHtmlDescription": "<p>\(s.1)</p>", "endEventHtmlDescription": "<p>\(s.2)</p>"]
                if name == "Pace" { out["metrics"] = ["count": ["value": s.4 * scale], "median": ["value": past ? s.5 : s.3]] as Map }
                if name == "Passed" { out["metrics"] = ["items": ["nodes": went(n, s.3), "pageInfo": Self.last]] as Map }
                return out
            }] as Map
        }
    }

    private func went(_ stage: Int, _ usual: Double) -> [Map] {
        let things = stage < 2 ? list("issues").filter { $0["project_id"] as? Int == 101 } : list("mrs")
        return things.prefix(6).enumerated().map { n, m in
            ["durationInMilliseconds": String(Int(usual * 1000 * (5.2 / Double(n + 1)))), "endEventTimestamp": m["updated_at"]!, "record": ["__typename": stage < 2 ? "Issue" : "MergeRequest", "title": m["title"]!, "webUrl": m["web_url"]!, "reference": whole(m), "state": m["state"]!]]
        }
    }

    // MARK: commands

    private func commands(_ one: Map, issue: Bool, epic: Bool) -> [Map] {
        let open = one["state"] as? String != "closed"
        var all: [(String, String, String, [String])] = [
            ("assign", "@user", "Assign", []), ("unassign", "@user", "Remove assignee", []), ("label", "~label1 ~\"label 2\"", "Add labels", ["labels"]), ("unlabel", "~label1 ~\"label 2\"", "Remove all or specific labels", ["remove_label"]), ("milestone", "%\"milestone\"", "Set milestone", []),
            open ? ("close", "", "Close this", []) : ("reopen", "", "Reopen this", []), ("title", "<New title>", "Change title", []), ("todo", "", "Add a to-do item", []), ("estimate", "<1w 3d 2h 14m>", "Set time estimate", ["estimate_time"]), ("spend", "time(1h30m | -1h30m) <date(YYYY-MM-DD)>", "Add or subtract spent time", ["spent", "spend_time"]),
            ("react", ":emoji:", "Toggle emoji reaction", ["award"]), ("shrug", "", "Add ¯\\_(ツ)_/¯", []),
        ]
        if issue { all += [("due", "<in 2 days | this Friday | December 31st>", "Set due date", []), ("status", "\"status\"", "Set status", []), ("iteration", "*iteration:<iteration ID>", "Set iteration", []), ("confidential", "", "Turn on confidentiality", []), ("relate", "<#item | group/project#item | item URL>", "Link items related to this item", []), ("create_merge_request", "<branch name>", "Create a merge request", [])] }
        if !issue, !epic { all += [("approve", "", "Approve a merge request", []), ("merge", "", "Merge immediately", []), ("draft", "", "Set the Draft status", []), ("request_review", "@user", "Request a review", ["assign_reviewer", "reviewer"]), ("rebase", "", "Rebase source branch", [])] }
        return all.map { ["name": $0.0, "params": $0.1.isEmpty ? [String]() : [$0.1], "description": $0.2, "aliases": $0.3, "warning": ""] }
    }

    /// Does what the commands of a comment say. What is left of the text comes back with the server's words about them; nil when there were none.
    mutating func obey(_ text: String, on full: String) -> (rest: String, said: String)? {
        let kind = full.contains("#") ? "issues" : full.contains("!") ? "mrs" : "epics"
        var rest: [String] = [], said: [String] = []
        for line in text.components(separatedBy: "\n") {
            guard let m = line.wholeMatch(of: /\/([a-z_]+)\s*(.*)/) else { rest.append(line); continue }
            let word = String(m.2).trimmingCharacters(in: .whitespaces), then = self
            func names(_ sign: Character) -> [String] { word.matches(of: /[@~%](?:"([^"]+)"|([^\s"]+))/).filter { $0.0.first == sign }.map { String($0.1 ?? $0.2 ?? "") } }
            let people = names("@").compactMap { n in list("people").first { $0["username"] as? String == n } }, labels = names("~").compactMap { n in list("labels").first { $0["name"] as? String == n } }
            var words: String?
            _ = edit(kind, full) { one in
                func have(_ key: String) -> [Map] { one[key] as? [Map] ?? [] }
                func without(_ all: [Map], _ some: [Map]) -> [Map] { all.filter { a in !some.contains { $0["id"] as? Int == a["id"] as? Int } } }
                let who = people.map { "@\($0["username"]!)" }.joined(separator: " "), what = labels.map { "~\"\($0["name"]!)\"" }.joined(separator: " ")
                switch m.1 {
                case "assign" where !people.isEmpty: one["assignees"] = without(have("assignees"), people) + people; words = "Assigned \(who)."
                case "unassign": one["assignees"] = people.isEmpty ? [Map]() : without(have("assignees"), people); words = "Removed assignee \(who)."
                case "request_review" where !people.isEmpty: one["reviewers"] = without(have("reviewers"), people) + people; words = "Requested a review from \(who)."
                case "label" where !labels.isEmpty: one["labels"] = without(have("labels"), labels) + labels; words = "Added \(what) label."
                case "unlabel": one["labels"] = labels.isEmpty ? [Map]() : without(have("labels"), labels); words = "Removed \(what) label."
                case "milestone": if let stone = then.list("milestones").first(where: { $0["title"] as? String == names("%").first }) { one["milestone"] = stone; words = "Set the milestone to %\"\(stone["title"]!)\"." }
                case "close": one["state"] = "closed"; one["_status"] = nil; words = "Closed this."
                case "reopen": one["state"] = "opened"; one["_status"] = nil; words = "Reopened this."
                case "title" where !word.isEmpty: one["title"] = word; words = "Changed the title to \"\(word)\"."
                case "confidential": one["confidential"] = true; words = "Made this confidential."
                case "draft": one["draft"] = true; words = "Set the Draft status."
                case "status": if let n = Self.statuses.firstIndex(where: { $0.0.lowercased() == word.trimmingCharacters(in: .init(charactersIn: "\"")).lowercased() }) { then.put(n, on: &one); words = "Status set to \(Self.statuses[n].0)." }
                case "iteration": if let id = word.firstMatch(of: /iteration:(\d+)/).flatMap({ Int($0.1) }) { then.plan(id, for: &one); words = "Set the iteration to *iteration:\(id)." }
                case "todo": words = "Added a to-do item."
                default: break
                }
            }
            said.append(words ?? "Could not apply \(m.1) command.")
        }
        return said.isEmpty ? nil : (rest.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines), said.joined(separator: " "))
    }
}
