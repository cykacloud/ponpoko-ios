import Foundation

/// What the demo's person has for themselves. The keys are random bytes and open nothing.
struct OwnThings {
    var mood: [String: Any] = ["emoji": "telescope", "message": "Watching the Geminids", "availability": "not_set", "clear_status_at": NSNull()]
    var keys: [[String: Any]] = []
    var gpg: [[String: Any]] = []
    var mails: [[String: Any]] = []
    var avatar: Data?
    var stamp = 0

    init(_ now: Date) {
        func at(_ days: Double) -> String { now.addingTimeInterval(days * 86400).formatted(.iso8601) }
        keys = [
            ["id": 1, "title": "Studio", "key": "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILeFaxglD/VXSfnzyq1eKZsgTFFkR021Dlq/AOyWi7Zk sora@studio", "usage_type": "auth_and_signing", "created_at": at(-210), "expires_at": NSNull(), "last_used_at": at(-0.1)],
            ["id": 2, "title": "Laptop", "key": "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMGPPrW4upvjPsFs/0ReE1k10l4TyEH+wNA/jTXMbr+a sora@laptop", "usage_type": "auth", "created_at": at(-355), "expires_at": at(10), "last_used_at": at(-41)],
        ]
        gpg = [["id": 1, "created_at": at(-120), "key": """
        -----BEGIN PGP PUBLIC KEY BLOCK-----

        mDMEZVPxABYJKwYBBAHaRw8BAQdAHb3/zPUecij2Tz9R7SNYySHio8OY6OoH9s2g
        0r61teq0I1NvcmEgTGluZHF2aXN0IDxzb3JhQGhvc2hpLmV4YW1wbGU+
        =qH8S
        -----END PGP PUBLIC KEY BLOCK-----
        """]]
        mails = [["id": 1, "email": "sora@observatory.example", "confirmed_at": at(-300)], ["id": 2, "email": "lindqvist@sky.example", "confirmed_at": NSNull()]]
    }
}

extension World {
    /// Everything under `/user/…` that is the person's own.
    mutating func own(_ method: String, _ path: [String], _ body: Map, _ request: URLRequest) -> Answer? {
        guard path.first == "user", path.count > 1 else { return nil }
        let id = path.count > 2 ? Int(path[2]) : nil
        next += 1
        switch path[1] {
        case "status":
            guard method != "GET" else { return json(own.mood) }
            if method == "PUT" { own.mood["clear_status_at"] = NSNull() }
            for k in ["emoji", "message", "availability"] { if let v = body[k] { own.mood[k] = v } }
            if let span = body["clear_status_after"] as? String {
                let known: [String: Double] = ["30_minutes": 0.5, "3_hours": 3, "8_hours": 8, "1_day": 24, "3_days": 72, "7_days": 168, "30_days": 720], hours = known[span] ?? 1
                own.mood["clear_status_at"] = now.addingTimeInterval(hours * 3600).formatted(.iso8601)
            }
            // one that is taken off leaves nothing to answer with
            if (own.mood["message"] as? String ?? "").isEmpty, (own.mood["emoji"] as? String ?? "").isEmpty, own.mood["availability"] as? String != "busy" {
                own.mood = ["emoji": NSNull(), "message": NSNull(), "availability": NSNull(), "clear_status_at": NSNull()]
                return Answer(body: Data("null".utf8))
            }
            return json(own.mood)
        case "keys":
            switch method {
            case "GET": return json(own.keys)
            case "DELETE": own.keys.removeAll { $0["id"] as? Int == id }; return Answer(status: 204)
            default:
                guard !own.keys.contains(where: { ($0["key"] as! String).split(separator: " ")[1] == (body["key"] as? String ?? "").split(separator: " ").dropFirst().first }) else { return Answer(status: 400, body: Data(#"{"message":{"fingerprint":["has already been taken"]}}"#.utf8)) }
                let new: Map = ["id": next, "title": body["title"] ?? "", "key": body["key"] ?? "", "usage_type": body["usage_type"] ?? "auth_and_signing", "created_at": now.formatted(.iso8601), "expires_at": (body["expires_at"] as? String).map { $0 + "T00:00:00Z" } ?? NSNull(), "last_used_at": NSNull()]
                own.keys.insert(new, at: 0)
                return json(new)
            }
        case "gpg_keys":
            switch method {
            case "GET": return json(own.gpg)
            case "DELETE": own.gpg.removeAll { $0["id"] as? Int == id }; return Answer(status: 204)
            default: let new: Map = ["id": next, "key": body["key"] ?? "", "created_at": now.formatted(.iso8601)]; own.gpg.insert(new, at: 0); return json(new)
            }
        case "emails":
            switch method {
            case "GET": return json(own.mails)
            case "DELETE": own.mails.removeAll { $0["id"] as? Int == id }; return Answer(status: 204)
            default: let new: Map = ["id": next, "email": body["email"] ?? "", "confirmed_at": NSNull()]; own.mails.append(new); return json(new)
            }
        case "avatar":
            // the picture lies between the two empty lines of a form
            guard let form = request.httpBody, let head = form.range(of: Data("image/jpeg\r\n\r\n".utf8)), let end = form.range(of: Data("\r\n--".utf8), options: .backwards) else { return Answer(status: 400) }
            own.avatar = Data(form[head.upperBound..<end.lowerBound])
            own.stamp += 1
            return json(["avatar_url": "https://gitlab.example/uploads/-/me/\(own.stamp).jpg"])
        default: return nil
        }
    }
}
