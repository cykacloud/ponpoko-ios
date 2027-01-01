import Foundation

/// What lies in the demo's repository as real files: a guide with everything a text may hold, a film, a table, a notebook.
extension World {
    mutating func addExtra() {
        guard let root = Bundle.module.url(forResource: "Extra", withExtension: nil), let all = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else { return }
        var files = all.compactMap { $0 as? URL }.filter { !$0.hasDirectoryPath }.reduce(into: self.all["files"] as! [String: Map]) { files, file in
            guard let data = try? Data(contentsOf: file) else { return }
            let path = file.standardizedFileURL.path.split(separator: "/Extra/").last.map(String.init) ?? file.lastPathComponent
            let id = list("commits")[2]["id"]!
            files[path] = ["encoding": "base64", "ref": "main", "blob_id": path, "commit_id": id, "last_commit_id": id, "file_path": path, "file_name": file.lastPathComponent, "size": data.count, "content": data.base64EncodedString()]
        }
        files[".DS_Store"] = nil
        before = files.removeValue(forKey: Self.cover + ".old")
        // a picture is among what the big merge request changes
        self.all["diffs"] = list("diffs") + [["old_path": Self.cover, "new_path": Self.cover, "diff": "", "new_file": false, "renamed_file": false, "deleted_file": false, "a_mode": "100644", "b_mode": "100644"]]
        self.all["files"] = files
        self.all["trees"] = trees(files.keys.sorted())
    }

    /// A file as it is, and not wrapped into JSON.
    func raw(_ path: String, at ref: String) -> Answer {
        let old = path == Self.cover && (list("mrs").contains { ($0["diff_refs"] as? Map)?["base_sha"] as? String == ref } || ref == list("commits")[3]["id"] as? String)
        return ((old ? before : (all["files"] as! [String: Map])[path])?["content"] as? String).flatMap { Data(base64Encoded: $0) }.map { Answer(body: $0, plain: true) } ?? .nothing
    }
    static let cover = "docs/cover.webp"

    static let emoji = ["telescope-sky": "https://gitlab.example/demo/telescope.svg", "comet-go": "https://gitlab.example/demo/comet.svg"]

    /// What a server of diagrams and the group's own emoji would give.
    func drawing(at path: String) -> Answer? {
        guard path.hasPrefix("/demo/") else { return nil }
        let svg: String
        switch path {
        case "/demo/telescope.svg": svg = ##"<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><path d="M14 36 46 14l9 13-32 22z" fill="#6f7bd8"/><path d="m8 40 8-6 7 11-8 5z" fill="#ffd27a"/><path d="M32 42 22 62M33 42l10 20M33 41v21" stroke="#8a8fa8" stroke-width="4" stroke-linecap="round"/></svg>"##
        case "/demo/comet.svg": svg = ##"<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><path d="M4 8q26 8 40 30L36 46Q20 22 4 8z" fill="#7fb4ff" opacity=".7"/><circle cx="44" cy="45" r="13" fill="#ffd27a"/></svg>"##
        case "/demo/sequence.svg":
            let rows = [("where am I pointed?", 90, 260, false), ("azimuth, height", 260, 90, true), ("stars in view", 90, 430, false), ("1 204 stars", 430, 90, true)]
            let arrows = rows.enumerated().map { i, r in
                let y = 88 + i * 44, head = r.2 > r.1 ? "M\(r.2 - 9) \(y - 5)l9 5-9 5" : "M\(r.2 + 9) \(y - 5)l-9 5 9 5"
                return "<path d='M\(r.1) \(y)H\(r.2)' \(r.3 ? "stroke-dasharray='5 4'" : "")/><path d='\(head)'/><text x='\((r.1 + r.2) / 2)' y='\(y - 8)' stroke='none' fill='#333' text-anchor='middle'>\(r.0)</text>"
            }.joined()
            let heads = [("Phone", 90), ("Compass", 260), ("Catalog", 430)].map { "<path d='M\($0.1) 48V250' stroke-dasharray='3 5' stroke='#a9a4c9'/><rect x='\($0.1 - 48)' y='16' width='96' height='32' rx='6' fill='#ece9ff'/><text x='\($0.1)' y='37' stroke='none' fill='#333' text-anchor='middle'>\($0.0)</text>" }.joined()
            svg = "<svg xmlns='http://www.w3.org/2000/svg' width='520' height='266'><rect width='520' height='266' fill='#fff'/><g fill='none' stroke='#6257c4' stroke-width='1.5' font-family='-apple-system, sans-serif' font-size='13'>\(heads)\(arrows)</g></svg>"
        default: return nil
        }
        return Answer(body: Data(svg.utf8), plain: true)
    }

    /// A text as GitLab draws it: here only what it does with a diagram.
    func rendered(_ text: String) -> Answer {
        json(["html": text.contains("plantuml") ? #"<div class="js-markdown-code"><img src="data:image/gif;base64,R0lGODlhAQABAAAAACH5BAEKAAEALAAAAAABAAEAAAICTAEAOw==" class="plantuml lazy" data-diagram="plantuml" data-src="https://gitlab.example/demo/sequence.svg"></div>"# : "<pre>\(text.count)</pre>"])
    }
}
