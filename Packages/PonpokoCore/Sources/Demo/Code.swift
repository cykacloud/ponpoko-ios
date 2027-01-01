import Foundation
import GitLabAPI

/// The demo's repository. One tree stands for every branch: enough to see a commit come back.
extension World {
    private var files: [String: Map] { all["files"] as! [String: Map] }
    private func text(_ path: String) -> String? { (files[path]?["content"] as? String).flatMap { Data(base64Encoded: $0) }.map { String(decoding: $0, as: UTF8.self) } }

    func firstTags() -> [Map] {
        let commits = list("commits")
        return [("v3.1.0", "Names in twelve languages", 1), ("v3.0.2", "", 3), ("v3.0.0", "The sky, redrawn", 4)].map { name, message, i in
            let c = commits[min(i, commits.count - 1)]
            return ["name": name, "message": message, "target": c["id"]!, "commit": c, "protected": name == "v3.1.0", "created_at": c["created_at"]!]
        }
    }

    mutating func repository(_ method: String, _ project: String, _ path: [String], _ query: [String: String], _ body: Map) -> Answer {
        let word = query["search"]?.lowercased()
        func found(_ items: [Map]) -> [Map] { items.filter { word == nil || ($0["name"] as! String).lowercased().contains(word!) } }
        let name = path.count > 4 ? path[4] : ""
        switch (path.count > 3 ? path[3] : "", method) {
        case ("tree", _) where query["recursive"] == "true": return page((all["trees"] as! [String: [Map]]).filter { [path = query["path"] ?? ""] in path.isEmpty || $0.key == path || $0.key.hasPrefix(path + "/") }.sorted { $0.key < $1.key }.flatMap(\.value), query)
        case ("tree", _): return (all["trees"] as! [String: [Map]])[query["path"] ?? ""].map { page($0, query) } ?? .nothing
        case ("files", _) where path.last == "blame": return blame(name)
        case ("files", _) where path.last == "raw": return raw(name, at: query["ref"] ?? "")
        case ("changelog", _): return changelog(project, query)
        case ("merge_base", _): return json(list("commits")[3])
        case ("files", _):
            if let i = growth.firstIndex(where: { $0["id"] as? String == query["ref"] }), let text = grown(name, i) { return json(["encoding": "base64", "file_path": name, "file_name": name, "ref": query["ref"]!, "blob_id": "", "commit_id": "", "last_commit_id": query["ref"]!, "size": text.utf8.count, "content": Data(text.utf8).base64EncodedString()] as Map) }
            guard query["ref"] == Self.changed, let text = ahead[name] else { return files[name].map { json($0) } ?? .nothing }
            var file: Map = files[name] ?? ["encoding": "base64", "blob_id": name, "commit_id": name, "last_commit_id": name, "file_path": name, "file_name": name.split(separator: "/").last.map(String.init) ?? name]
            file["content"] = Data(text.utf8).base64EncodedString()
            file["size"] = text.utf8.count
            file["ref"] = Self.changed
            return json(file)
        case ("archive.tar", _): return Answer(body: tar(), plain: true)
        case ("branches", "POST"):
            guard let from = list("branches").first(where: { $0["name"] as? String == body["ref"] as? String }) ?? list("branches").first, let new = body["branch"] as? String else { return .nothing }
            guard !list("branches").contains(where: { $0["name"] as? String == new }) else { return Answer(status: 400, body: Data(#"{"message":"Branch already exists"}"#.utf8)) }
            return json(branch(new, from["commit"] as! Map))
        case ("branches", "DELETE"): all["branches"] = list("branches").filter { $0["name"] as? String != name }; return Answer(status: 204)
        case ("branches", _): return name.isEmpty ? page(found(list("branches")), query) : list("branches").first { $0["name"] as? String == name }.map { json($0) } ?? .nothing
        case ("tags", "POST"):
            tags.insert(["name": body["tag_name"] ?? "", "message": body["message"] ?? "", "target": list("commits")[0]["id"]!, "commit": list("commits")[0], "protected": false, "created_at": Date.now.formatted(.iso8601)], at: 0)
            return json(tags[0])
        case ("tags", "DELETE"): tags.removeAll { $0["name"] as? String == name }; return Answer(status: 204)
        case ("tags", _): return page(found(tags), query)
        case ("compare", _):
            let same = query["from"] == query["to"]
            return json(["commits": same ? [Map]() : Array(list("commits").prefix(3)), "diffs": same ? [Map]() : query["straight"] == nil ? list("diffs") : Array(list("diffs").prefix(1)), "compare_timeout": false, "compare_same_ref": same])
        case ("commits", "POST"): return commit(project, body)
        case ("commits", _):
            if name.isEmpty { return page(query["path"] == Self.renderer ? growth : list("commits"), query) }
            if path.last == "diff" { return page(list("diffs"), query) }
            return (list("commits") + growth).first { ($0["id"] as! String).hasPrefix(name) }.map { json($0) } ?? .nothing
        default: return .nothing
        }
    }

    // MARK: a file that has a past

    private static let renderer = "Sources/Sky/SkyRenderer.swift"
    /// What was otherwise before each of its commits, the newest first.
    private static let steps: [(String, String, Double, [(String, String)])] = [
        ("one buffer for all the stars", "mika", 31, [
            ("    private var buffer: MTLBuffer?\n", ""), ("        buffer = device.makeBuffer(bytes: stars, length: stars.count * MemoryLayout<Star>.stride)\n", ""), ("guard let buffer, let pass", "guard let pass"),
            ("        encoder.setVertexBuffer(buffer, offset: 0, index: 0)\n        encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: stars.count)\n",
             "        for star in stars {\n            var star = star\n            encoder.setVertexBytes(&star, length: MemoryLayout<Star>.stride, index: 0)\n            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: 1)\n        }\n"),
        ]),
        ("take the stars from the catalog", "sora", 64, [("    private var stars: [Star] = []\n", "    private let stars = Star.brightest\n"), ("    func load(_ catalog: StarCatalog) {\n        stars = catalog.stars\n    }\n\n", "")]),
        ("draw the brightest stars", "mika", 90, [("import simd\n", ""), ("/// Draws the stars that are above the horizon.\n", "/// Clears the sky.\n"), ("    private let stars = Star.brightest\n", ""),
                                               ("        for star in stars {\n            var star = star\n            encoder.setVertexBytes(&star, length: MemoryLayout<Star>.stride, index: 0)\n            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: 1)\n        }\n", "")]),
        ("a window with a night sky", "mika", 97, []),
    ]
    private var growth: [Map] {
        Self.steps.enumerated().map { i, step in
            let who = person(step.1), id = String(format: "%08x", 0x5e1f_0000 + i * 7_919) + "2a9b7e51d03c6f2a9b7e51d03c6f2a9b", time = now.addingTimeInterval(-step.2 * 86400).formatted(.iso8601)
            return ["id": id, "short_id": String(id.prefix(8)), "title": step.0, "message": step.0, "author_name": who["name"]!, "author_email": "\(step.1)@hoshi.example", "authored_date": time, "created_at": time, "parent_ids": [String](), "web_url": "https://gitlab.example/hoshi/planetarium/-/commit/\(id)"]
        }
    }
    private func grown(_ path: String, _ steps: Int) -> String? {
        guard path == Self.renderer, let text = text(path) else { return nil }
        return Self.steps.prefix(steps).reduce(text) { $1.3.reduce($0) { $0.replacing($1.0, with: $1.1) } }
    }

    /// The branch of the merge request everybody looks at first.
    private static let changed = "sky-tiles"

    func firstAhead() -> [String: String] {
        var out: [String: String] = [:]
        for diff in list("diffs") {
            guard let path = diff["new_path"] as? String, let patch = diff["diff"] as? String else { continue }
            var lines = text(path)?.components(separatedBy: "\n") ?? [""], shift = 0, at = 0
            for line in patch.components(separatedBy: "\n") where !line.isEmpty {
                switch line.first {
                case "@": at = max((line.split(separator: " ")[1].dropFirst().split(separator: ",").first.flatMap { Int($0) } ?? 1) - 1, 0) + shift
                case "-": lines.remove(at: at); shift -= 1
                case "+": lines.insert(String(line.dropFirst()), at: at); at += 1; shift += 1
                default: at += 1
                }
            }
            out[path] = lines.joined(separator: "\n")
        }
        return out
    }

    /// A commit to that branch changes what the merge request shows.
    private mutating func write(_ new: String, to path: String) {
        ahead[path] = new
        let old = text(path)?.components(separatedBy: "\n") ?? [], lines = new.components(separatedBy: "\n"), steps = lines.difference(from: old)
        let gone = Set(steps.removals.map { if case let .remove(i, _, _) = $0 { i } else { -1 } }), came = Set(steps.insertions.map { if case let .insert(i, _, _) = $0 { i } else { -1 } })
        var out = ["@@ -\(old.isEmpty ? 0 : 1),\(old.count) +1,\(lines.count) @@"], i = 0, k = 0
        while i < old.count || k < lines.count {
            if gone.contains(i) { out.append("-" + old[i]); i += 1 } else if came.contains(k) { out.append("+" + lines[k]); k += 1 } else { out.append(" " + lines[k]); i += 1; k += 1 }
        }
        all["diffs"] = list("diffs").map { diff in
            guard diff["new_path"] as? String == path else { return diff }
            var diff = diff
            diff["diff"] = out.joined(separator: "\n") + "\n"
            return diff
        }
    }

    private mutating func branch(_ name: String, _ commit: Map) -> Map {
        let new: Map = ["name": name, "commit": commit, "default": false, "merged": false, "protected": false, "can_push": true]
        all["branches"] = list("branches").filter { $0["name"] as? String != name } + [new]
        return new
    }

    private mutating func commit(_ project: String, _ body: Map) -> Answer {
        next += 1
        let id = String(format: "%08x", next * 7919) + "c4d85e2f7a1b9c4d85e2f7a1b9c4d85e", time = Date.now.formatted(.iso8601), message = body["commit_message"] as? String ?? "", me = person(me)
        var files = files
        for action in body["actions"] as? [Map] ?? [] {
            let path = action["file_path"] as? String ?? ""
            if body["branch"] as? String == Self.changed, let text = action["content"] as? String { write(text, to: path); continue }
            var file: Map = files[action["previous_path"] as? String ?? path] ?? ["encoding": "base64", "ref": "main", "blob_id": id, "commit_id": id, "size": 0, "content": ""]
            if let gone = action["action"] as? String == "delete" ? path : action["previous_path"] as? String { files[gone] = nil }
            if action["action"] as? String == "delete" { continue }
            if let text = action["content"] as? String { file["content"] = Data(text.utf8).base64EncodedString(); file["size"] = text.utf8.count }
            file["file_path"] = path
            file["file_name"] = path.split(separator: "/").last.map(String.init) ?? path
            file["last_commit_id"] = id
            files[path] = file
        }
        all["files"] = files
        all["trees"] = trees(files.keys.sorted())
        let new: Map = ["id": id, "short_id": String(id.prefix(8)), "title": message.split(separator: "\n").first.map(String.init) ?? "", "message": message, "author_name": me["name"]!, "author_email": "\(me["username"]!)@hoshi.example", "authored_date": time, "created_at": time,
                        "parent_ids": [list("commits")[0]["id"]!], "web_url": "https://gitlab.example/\(project)/-/commit/\(id)", "stats": ["additions": 1, "deletions": 0, "total": 1]]
        all["commits"] = [new] + list("commits")
        if let name = body["branch"] as? String { _ = branch(name, new) }
        return json(new)
    }

    func trees(_ paths: [String]) -> [String: [Map]] {
        var out: [String: [Map]] = ["": []]
        for path in paths {
            let words = path.split(separator: "/").map(String.init)
            for i in words.indices {
                let folder = words[..<i].joined(separator: "/"), whole = words[...i].joined(separator: "/")
                if out[folder]?.contains(where: { $0["path"] as? String == whole }) != true {
                    out[folder, default: []].append(["id": whole, "name": words[i], "path": whole, "mode": "100644", "type": i == words.count - 1 ? "blob" : "tree"])
                }
            }
        }
        return out
    }

    private func blame(_ path: String) -> Answer {
        guard let text = text(path) else { return .nothing }
        let lines = text.components(separatedBy: "\n"), commits = list("commits")
        // a few lines to each of the commits, over and over
        var out: [Map] = [], at = 0, i = 1
        while at < lines.count {
            let end = min(lines.count, at + 2 + (i * 5) % 7)
            out.append(["commit": commits[i % commits.count], "lines": Array(lines[at..<end])])
            (at, i) = (end, i + 1)
        }
        return json(out)
    }

    /// A `.tar` as GitLab's: everything in one folder.
    private func tar() -> Data {
        var out = Data()
        for path in files.keys.sorted() {
            guard let body = (files[path]?["content"] as? String).flatMap({ Data(base64Encoded: $0) }) else { continue }
            var head = Data(count: 512)
            func put(_ s: String, _ at: Int) { head.replaceSubrange(at..<(at + s.utf8.count), with: Data(s.utf8)) }
            put("planetarium-main/" + path, 0)
            put("0000644", 100)
            put(String(body.count, radix: 8), 124)
            put("0", 156)
            put("ustar", 257)
            out += head + body + Data(count: (512 - body.count % 512) % 512)
        }
        return out + Data(count: 1024)
    }

    /// Only what the demo's own file needs: jobs with a stage, tags and lines of a script.
    func lint(_ body: Map) -> Answer {
        let text = body["content"] as? String ?? "", lines = text.components(separatedBy: "\n")
        if let i = lines.firstIndex(where: { $0.contains("\t") }) { return json(["valid": false, "errors": ["(<unknown>): found character that cannot start any token while scanning for the next token at line \(i + 1) column 1"], "warnings": [String]()] as Map) }
        var jobs: [Map] = [], list = ""
        for line in lines where !line.trimmingCharacters(in: .whitespaces).isEmpty {
            let word = line.trimmingCharacters(in: .whitespaces)
            if !line.hasPrefix(" ") {
                if word.hasSuffix(":"), !["variables:", "default:", "include:", "workflow:"].contains(word) { jobs.append(["name": String(word.dropLast()), "stage": "test", "script": [String](), "when": "on_success", "allow_failure": false]) }
                list = ""
            } else if !jobs.isEmpty {
                let i = jobs.count - 1
                if word.hasPrefix("- "), list == "script" { jobs[i]["script"] = (jobs[i]["script"] as! [String]) + [String(word.dropFirst(2))]; continue }
                guard let colon = word.firstIndex(of: ":") else { continue }
                let key = String(word[..<colon]), value = word[word.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                if line.hasPrefix("  "), !line.hasPrefix("   ") { list = key }
                switch key {
                case "stage", "when", "environment": jobs[i][key] = value
                case "tags": jobs[i]["tag_list"] = value.trimmingCharacters(in: CharacterSet(charactersIn: "[]")).components(separatedBy: ", ")
                default: break
                }
            }
        }
        let good = jobs.contains { !($0["script"] as! [String]).isEmpty } || text.contains("include:")
        return json(["valid": good, "errors": good ? [] : ["jobs config should contain at least one visible job"], "warnings": [String](), "merged_yaml": "---\n" + text, "jobs": jobs] as Map)
    }

    mutating func createMergeRequest(_ p: Map, _ body: Map) -> Answer {
        next += 1
        let iid = (list("mrs").filter { $0["project_id"] as? Int == p["id"] as? Int }.compactMap { $0["iid"] as? Int }.max() ?? 0) + 1, name = p["path_with_namespace"] as! String, time = Date.now.formatted(.iso8601), title = body["title"] as? String ?? ""
        var new = list("mrs")[0]
        for (key, value) in ["id": next, "iid": iid, "project_id": p["id"]!, "title": title, "description": body["description"] ?? "", "state": "opened", "draft": title.hasPrefix("Draft:"), "created_at": time, "updated_at": time, "author": person(me), "assignees": [Map](), "reviewers": [Map](), "labels": [Map](),
                             "user_notes_count": 0, "source_branch": body["source_branch"] ?? "", "target_branch": body["target_branch"] ?? "main", "has_conflicts": false, "detailed_merge_status": "not_approved", "head_pipeline": NSNull(), "milestone": NSNull(), "_approved": false, "_mine": false,
                             "web_url": "https://gitlab.example/\(name)/-/merge_requests/\(iid)", "references": ["short": "!\(iid)", "relative": "!\(iid)", "full": "\(name)!\(iid)"]] as Map { new[key] = value }
        all["mrs"] = [new] + list("mrs")
        return json(new)
    }

    // MARK: emoji

    private func subject(_ full: String) -> Map? { (list("mrs") + list("issues") + list("epics")).first { ($0["references"] as? Map)?["full"] as? String == full } }
    func reactions(on full: String) -> Answer { json((reactions["\(subject(full)?["id"] ?? 0)"] ?? first("\(subject(full)?["id"] ?? 0)")).enumerated().map { i, r in ["id": i + 1, "name": r["name"]!, "user": person(r["user"] as! String)] as Map }) }

    func cheers(_ full: String, _ kind: String) -> Map {
        func nodes(_ list: [Map]) -> Map { ["nodes": list.map { ["name": $0["name"]!, "user": ["username": $0["user"]!]] as Map }] }
        let id = "\(subject(full)?["id"] ?? 0)", notes = ((all["talk"] as! [String: [Map]])[full] ?? []).flatMap { $0["notes"] as! [Map] }
        return ["id": "gid://gitlab/\(kind)/\(id)", "awardEmoji": nodes(reactions[id] ?? first(id)), "notes": ["nodes": notes.enumerated().map { i, n in
            ["id": "gid://gitlab/Note/\(n["id"]!)", "awardEmoji": nodes(reactions["\(n["id"]!)"] ?? (i == 0 ? liked("\(n["id"]!)") : []))] as Map
        }]]
    }

    mutating func cheer(_ gid: String, _ name: String) -> Answer {
        let id = String(gid.split(separator: "/").last ?? "")
        var list = reactions[id] ?? (gid.contains("Note") ? liked(id) : first(id))
        if let i = list.firstIndex(where: { $0["name"] as? String == name && $0["user"] as? String == me }) { list.remove(at: i) } else { list.append(["name": name, "user": me]) }
        reactions[id] = list
        return json(["data": ["awardEmojiToggle": ["errors": [String]()]]])
    }
    /// What was there from the start has a few already; what a person makes here has none.
    private func isNew(_ id: String) -> Bool { (Int(id) ?? 0) > 90000 }
    private func liked(_ id: String) -> [Map] { isNew(id) ? [] : [["name": "thumbsup", "user": "ines"], ["name": "thumbsup", "user": me]] }
    private func first(_ id: String) -> [Map] { isNew(id) ? [] : [["name": "rocket", "user": "ines"], ["name": "rocket", "user": "juno"], ["name": "eyes", "user": "ines"]] }

    func conflicts(_ project: String, _ iid: String) -> Map {
        guard let mr = list("mrs").first(where: { ($0["references"] as? Map)?["full"] as? String == "\(project)!\(iid)" }), mr["has_conflicts"] as? Bool == true else { return ["conflictStatus": "NO_CONFLICTS", "conflictFiles": NSNull()] }
        func marked(_ parts: [(ours: [String], theirs: [String])], _ around: [[String]]) -> String {
            var out = around[0]
            for (i, p) in parts.enumerated() { out += ["<<<<<<< shots-3.1"] + p.ours + ["======="] + p.theirs + [">>>>>>> main"] + around[i + 1] }
            return out.joined(separator: "\n") + "\n"
        }
        let page: [(ours: [String], theirs: [String])] = [
            (["  <h1>The whole sky, in your pocket</h1>", "  <p>Version 3.1 draws it four times faster.</p>"], ["  <h1>Every star has a name</h1>"]),
            (["  <img src=\"/shots/3.1/iphone.webp\" width=\"390\" alt=\"The sky over Reykjavík\">"], ["  <img src=\"/shots/3.0/iphone.avif\" width=\"402\" alt=\"The sky over Lisbon\">"]),
        ]
        let style: [(ours: [String], theirs: [String])] = [(["  --night: #0b1026;", "  --star: #ffe9b8;"], ["  --night: #0a0d1f;"])]
        func file(_ path: String, _ parts: [(ours: [String], theirs: [String])], _ around: [[String]]) -> Map {
            ["ourPath": path, "theirPath": path, "content": marked(parts, around), "sections": parts.enumerated().map { ["sectionId": "\(path)_\($0)", "ourLines": $1.ours, "theirLines": $1.theirs] as Map }]
        }
        return ["conflictStatus": "HAS_CONFLICTS", "conflictFiles": [
            file("src/index.html", page, [["<main>", "<section class=\"hero\">"], ["</section>", "", "<section class=\"shots\">"], ["</section>", "</main>"]]),
            file("src/style.css", style, [[":root {"], ["  --ink: #f5f3ff;", "}"]]),
        ]]
    }
}
