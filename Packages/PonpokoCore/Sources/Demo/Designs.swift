import Foundation

/// Pictures of an issue and what is said about them.
extension World {
    private static let site = "https://gitlab.example/hoshi/planetarium/-/design_management/designs/"

    /// The picture itself, asked for by the address it has on the site.
    func design(at path: String) -> Answer? {
        guard let range = path.range(of: "/-/design_management/designs/"), let id = path[range.upperBound...].split(separator: "/").first,
              let d = list("designs").first(where: { ($0["id"] as! String).hasSuffix("/\(id)") }) else { return nil }
        if let raw = d["raw"] as? Data { return Answer(body: raw) }
        return Answer(body: Data((d["svg"] as? String ?? "").utf8))
    }

    mutating func designs(_ name: String, _ variables: Map) -> Answer? {
        let input = variables["input"] as? Map ?? [:], fine = json(["data": ["done": ["errors": [String]()]]])
        let place = "\(variables["path"] ?? "")#\(variables["iid"] ?? "")"
        var all = list("designs")
        defer { self.all["designs"] = all }
        func remark(_ id: Any?) -> (Int, Int)? {
            for (i, d) in all.enumerated() { if let j = (d["remarks"] as! [Map]).firstIndex(where: { $0["id"] as? String == id as? String }) { return (i, j) } }
            return nil
        }
        func change(_ i: Int, _ work: (inout [Map]) -> Void) { var list = all[i]["remarks"] as! [Map]; work(&list); all[i]["remarks"] = list }
        func word(_ text: Any?) -> Map { ["id": "gid://gitlab/DiffNote/\(UUID().uuidString)", "who": me, "body": text ?? "", "at": Date.now.formatted(.iso8601)] }
        switch name {
        case "Designs":
            let shown = all.filter { $0["_issue"] as? String == place }.map { d -> Map in
                let id = (d["id"] as! String).split(separator: "/").last!
                return ["id": d["id"]!, "filename": d["filename"]!, "fullPath": "designs/\(d["filename"]!)", "image": "\(Self.site)\(id)/raw_image", "small": NSNull(), "notesCount": (d["remarks"] as! [Map]).reduce(0) { $0 + ($1["words"] as! [Map]).count },
                        "diffRefs": ["baseSha": "0", "headSha": "1", "startSha": "0"]]
            }
            return json(["data": ["project": ["issue": ["userPermissions": ["readDesign": true, "createDesign": true, "destroyDesign": true], "designCollection": ["designs": ["nodes": shown]]]]]])
        case "Remarks":
            let threads = (all.first { $0["id"] as? String == variables["id"] as? String }?["remarks"] as? [Map] ?? []).map { r -> Map in
                ["id": r["id"]!, "resolved": r["resolved"]!, "notes": ["nodes": (r["words"] as! [Map]).map { n -> Map in
                    ["id": n["id"]!, "body": n["body"]!, "system": false, "createdAt": n["at"]!, "author": graphPerson(person(n["who"] as! String)), "position": ["x": r["x"]!, "y": r["y"]!, "width": r["width"]!, "height": r["height"]!], "userPermissions": ["adminNote": n["who"] as? String == me]]
                }]]
            }
            return json(["data": ["project": ["issue": ["designCollection": ["design": ["discussions": ["nodes": threads]]]]]]])
        case "AddRemark":
            guard let i = all.firstIndex(where: { $0["id"] as? String == input["noteableId"] as? String }), let p = input["position"] as? Map else { return .nothing }
            change(i) { $0.append(["id": "gid://gitlab/Discussion/\(UUID().uuidString)", "resolved": false, "x": p["x"]!, "y": p["y"]!, "width": p["width"]!, "height": p["height"]!, "words": [word(input["body"])]]) }
            return fine
        case "AnswerRemark":
            if let (i, j) = remark(input["discussionId"]) { change(i) { $0[j]["words"] = ($0[j]["words"] as! [Map]) + [word(input["body"])] } }
            return fine
        case "ResolveRemark":
            if let (i, j) = remark(input["id"]) { change(i) { $0[j]["resolved"] = input["resolve"] } }
            return fine
        case "DeleteRemark":
            for i in all.indices { change(i) { list in for j in list.indices { list[j]["words"] = (list[j]["words"] as! [Map]).filter { $0["id"] as? String != input["id"] as? String } }; list.removeAll { ($0["words"] as! [Map]).isEmpty } } }
            return fine
        case "DeleteDesign":
            let names = input["filenames"] as? [String] ?? []
            all.removeAll { $0["_issue"] as? String == "\(input["projectPath"] ?? "")#\(input["iid"] ?? "")" && names.contains($0["filename"] as! String) }
            return fine
        default: return nil
        }
    }

    /// A form with a picture in it: its first part says what is asked, its last is the file.
    mutating func addDesign(_ form: Data, _ type: String) -> Answer {
        guard let mark = type.split(separator: "boundary=").last, let head = form.range(of: Data("\r\n\r\n".utf8)), let end = form.range(of: Data("\r\n--\(mark)".utf8), in: head.upperBound..<form.endIndex),
              let asked = try? JSONSerialization.jsonObject(with: form[head.upperBound..<end.lowerBound]) as? Map, let variables = asked["variables"] as? Map,
              let named = form.range(of: Data("filename=\"".utf8)), let quote = form.range(of: Data("\"".utf8), in: named.upperBound..<form.endIndex),
              let start = form.range(of: Data("\r\n\r\n".utf8), in: quote.upperBound..<form.endIndex), let last = form.range(of: Data("\r\n--\(mark)--".utf8), options: .backwards) else { return .nothing }
        let place = "\(variables["path"] ?? "")#\(variables["iid"] ?? "")", name = String(decoding: form[named.upperBound..<quote.lowerBound], as: UTF8.self), raw = Data(form[start.upperBound..<last.lowerBound])
        var all = list("designs")
        next += 1
        all.removeAll { $0["_issue"] as? String == place && $0["filename"] as? String == name }
        all.append(["id": "gid://gitlab/DesignManagement::Design/\(next)", "_issue": place, "filename": name, "raw": raw, "remarks": [Map]()])
        self.all["designs"] = all
        return json(["data": ["done": ["errors": [String]()]]])
    }
}
