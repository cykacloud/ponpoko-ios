import Foundation

/// What a made-up project gives out and how it is set up: releases, environments, registries, people, everything in settings.
extension World {
    private var setup: Map { get { all["setup"] as? Map ?? [:] } set { all["setup"] = newValue } }
    private var time: String { Date.now.formatted(.iso8601) }
    private static let home = "hoshi/planetarium"

    /// The things of one kind that `place` has, a project's or a group's path.
    private func things(_ kind: String, in place: String) -> [Map] {
        (setup[kind] as? [Map] ?? []).filter { let whose = $0["_in"] as? String ?? Self.home; return whose == place || whose == "*" }
    }

    /// The first word of the rest of an address, what a thing is kept as and what names it.
    private static let kinds: [String: (String, String)] = [
        "releases": ("releases", "tag_name"), "environments": ("environments", "id"), "packages": ("packages", "id"), "variables": ("variables", "key"), "pipeline_schedules": ("schedules", "id"), "triggers": ("triggers", "id"),
        "runners": ("runners", "id"), "protected_branches": ("protected_branches", "name"), "protected_tags": ("protected_tags", "name"), "hooks": ("hooks", "id"), "deploy_keys": ("deploy_keys", "id"), "deploy_tokens": ("deploy_tokens", "id"),
        "access_tokens": ("access_tokens", "id"), "feature_flags": ("flags", "name"), "invitations": ("invitations", "invite_email"), "access_requests": ("askers", "id"),
        "freeze_periods": ("freezes", "id"), "protected_environments": ("protected_environments", "name"), "remote_mirrors": ("mirrors", "id"),
    ]

    /// nil: not about any of this.
    mutating func given(_ method: String, in place: String, _ path: [String], _ query: [String: String], _ body: Map) -> Answer? {
        switch path[2] {
        case "deployments": return page(things("deployments", in: place).filter { query["environment"] == nil || ($0["environment"] as? Map)?["name"] as? String == query["environment"] }.sorted { ($0["iid"] as! Int) > ($1["iid"] as! Int) }, query)
        case "pages": return place == Self.home ? pages(method, path, query, body) : .nothing
        case "registry": return images(method, place, path, query)
        case "members": return people(method, place, path, body)
        case "share": return json(Map())
        case "fork" where method == "POST": return made("projects", body, out: list("projects").first { $0["path_with_namespace"] as? String == place })
        case "archive", "unarchive", "restore", "transfer", "fork": return json(list("projects").first { $0["path_with_namespace"] as? String == place } ?? Map())
        default: break
        }
        guard let (kind, key) = Self.kinds[path[2]] else { return nil }
        guard path.count > 3 else {
            guard method == "POST" else {
                let word = (query["package_name"] ?? query["search"])?.lowercased()
                return page(things(kind, in: place).filter { m in (word == nil || (m["name"] as? String)?.lowercased().contains(word!) == true) && (query["package_type"] == nil || m["package_type"] as? String == query["package_type"]) }, query)
            }
            return json(add(kind, key, place, body))
        }
        let scope = query["filter[environment_scope]"], name = path[3]
        let mine = { (m: Map) in "\(m[key] ?? "")" == name && (scope == nil || m["environment_scope"] as? String == scope) }
        guard let thing = things(kind, in: place).first(where: mine) else { return .nothing }
        if path.count > 4 { return part(method, kind, thing, mine, path, query, body) }
        switch method {
        case "DELETE": drop(kind, mine); return json(Map())
        case "PUT", "PATCH": return change(kind, mine) { m in Self.pour(body, into: &m, kind) }
        default: return json(kind == "environments" ? thing.merging(["last_deployment": things("deployments", in: place).filter { ($0["environment"] as? Map)?["id"] as? Int == thing["id"] as? Int && $0["status"] as? String == "success" }.max { ($0["iid"] as! Int) < ($1["iid"] as! Int) } ?? NSNull()]) { $1 } : thing)
        }
    }

    private mutating func drop(_ kind: String, _ mine: (Map) -> Bool) { setup[kind] = (setup[kind] as? [Map] ?? []).filter { !mine($0) } }
    private mutating func change(_ kind: String, _ mine: (Map) -> Bool, _ work: (inout Map) -> Void) -> Answer {
        var items = setup[kind] as? [Map] ?? []
        guard let i = items.firstIndex(where: mine) else { return .nothing }
        work(&items[i])
        setup[kind] = items
        return json(items[i])
    }

    /// The answer to a change differs from what was sent in a few places.
    private static func pour(_ body: Map, into m: inout Map, _ kind: String) {
        func level(_ v: Any) -> [Map] { [["id": 1, "access_level": (v as? [Map])?.first?["access_level"] ?? v]] }
        for (k, v) in body {
            switch k {
            case "allowed_to_push", "push_access_level": m["push_access_levels"] = level(v)
            case "allowed_to_merge", "merge_access_level": m["merge_access_levels"] = level(v)
            case "create_access_level": m["create_access_levels"] = level(v)
            case "deploy_access_levels", "approval_rules": m[k] = steps(v, over: m[k])
            case "url" where kind == "mirrors": m[k] = (v as? String)?.replacing(/\/\/[^\/@]+@/, with: "//*****:*****@")
            case "strategies":
                m[k] = (v as? [Map] ?? []).filter { $0["_destroy"] == nil }.enumerated().map { i, s in s.merging(["id": s["id"] ?? 500 + i]) { a, _ in a } }
            case "ref" where kind == "schedules": m[k] = "refs/heads/\(v)"
            case "ref" where kind == "releases": break
            default: m[k] = v
            }
        }
    }

    private mutating func add(_ kind: String, _ key: String, _ place: String, _ body: Map) -> Map {
        next += 1
        var m: Map = ["_in": place, "created_at": time]
        if key == "id" { m["id"] = next }
        let token = "glpat-" + String(repeating: "demo", count: 4)
        switch kind {
        case "releases": m.merge(["released_at": time, "author": person(me), "commit": list("commits")[0], "assets": ["count": 2, "sources": ["zip", "tar.gz"].map { ["format": $0, "url": "https://gitlab.example/\(place)/-/archive/x.\($0)"] }, "links": [Map]()]]) { $1 }
        case "environments": m["state"] = "available"
        case "schedules": m.merge(["owner": person(me), "next_run_at": now.addingTimeInterval(9 * 3600).formatted(.iso8601), "variables": [Map](), "active": true]) { $1 }
        case "triggers": m.merge(["token": "glptt-" + String(repeating: "demo", count: 3), "owner": person(me)]) { $1 }
        case "deploy_tokens": m.merge(["token": "gldt-" + String(repeating: "demo", count: 4), "username": "gitlab+deploy-token-\(next)", "revoked": false, "expired": false]) { $1 }
        case "access_tokens": m.merge(["token": token, "active": true, "revoked": false]) { $1 }
        case "invitations": m.merge(["invite_email": body["email"] ?? "", "created_by_name": person(me)["name"]!]) { $1 }
        case "hooks": m["alert_status"] = "executable"
        default: break
        }
        Self.pour(body, into: &m, kind)
        var kept = m
        // a word that is shown once
        if ["deploy_tokens", "access_tokens"].contains(kind) { kept["token"] = nil }
        if kind == "variables", body["masked_and_hidden"] as? Bool == true { kept["value"] = NSNull(); kept["hidden"] = true; kept["masked"] = true; m = kept }
        setup[kind] = [kept] + (setup[kind] as? [Map] ?? [])
        return m
    }

    /// What stands under one thing: its links, its files, its own actions.
    private mutating func part(_ method: String, _ kind: String, _ thing: Map, _ mine: (Map) -> Bool, _ path: [String], _ query: [String: String], _ body: Map) -> Answer {
        switch (kind, path[4]) {
        case ("releases", "assets"):
            next += 1
            let link = body.merging(["id": next]) { $1 }
            _ = change(kind, mine) { m in
                var assets = m["assets"] as? Map ?? [:], links = assets["links"] as? [Map] ?? []
                if method == "DELETE" { links.removeAll { "\($0["id"]!)" == path.last } } else { links.append(link) }
                assets["links"] = links
                m["assets"] = assets
            }
            return json(link)
        case ("mirrors", _): _ = change(kind, mine) { $0["update_status"] = "started"; $0["last_error"] = NSNull() }; return Answer(status: 204)
        case ("environments", "stop"): return change(kind, mine) { $0["state"] = "stopped" }
        case ("packages", "package_files"):
            let files = (setup["package_files"] as? [Map] ?? [])
            if method == "DELETE" { setup["package_files"] = files.filter { "\($0["id"]!)" != path.last }; return json(Map()) }
            return page(files.filter { $0["_package"] as? Int == thing["id"] as? Int }, query)
        case ("schedules", "play"): return json(["message": "201 Created"])
        case ("schedules", "take_ownership"): let who = person(me); return change(kind, mine) { $0["owner"] = who }
        case ("schedules", "variables"):
            return change(kind, mine) { m in
                var v = (m["variables"] as? [Map] ?? []).filter { $0["key"] as? String != (path.count > 5 ? path[5] : body["key"] as? String) }
                if method != "DELETE" { v.append(body) }
                m["variables"] = v
            }
        case ("hooks", "events"): return path.count > 5 ? json(Map()) : page(setup["deliveries"] as? [Map] ?? [], query)
        case ("hooks", "test"): return json(["message": "201 Created"])
        case ("access_tokens", "rotate"): return json(thing.merging(["token": "glpat-" + String(repeating: "new.", count: 4)].merging(body) { $1 }) { $1 })
        case ("askers", "approve"):
            drop(kind, mine)
            all["people"] = list("people") + [thing.merging(["web_url": "https://gitlab.example/\(thing["username"]!)", "state": "active"]) { $1 }]
            setup["members"] = (setup["members"] as? [Map] ?? []) + [["user": thing["username"]!, "level": body["access_level"] ?? 30]]
            return json(Map())
        default: return .nothing
        }
    }

    private mutating func people(_ method: String, _ place: String, _ path: [String], _ body: Map) -> Answer? {
        // a plain list of them is answered where people are picked
        guard method != "GET" else { return nil }
        let id = body["user_id"] as? Int ?? Int(path.last!) ?? 0
        guard let name = list("people").first(where: { $0["id"] as? Int == id })?["username"] as? String else { return .nothing }
        var members = setup["members"] as? [Map] ?? []
        let old = members.firstIndex { $0["user"] as? String == name }
        if method == "DELETE" { if let old { members.remove(at: old) } } else {
            var m: Map = ["user": name, "level": body["access_level"] ?? 30]
            if let day = body["expires_at"] as? String, !day.isEmpty { m["expires"] = day }
            if let old { members[old].merge(m) { $1 } } else { members.append(m) }
        }
        setup["members"] = members
        return json(Map())
    }

    private mutating func images(_ method: String, _ place: String, _ path: [String], _ query: [String: String]) -> Answer {
        guard path.count > 4 else { return page(place == Self.home || Self.home.hasPrefix(place + "/") ? setup["images"] as? [Map] ?? [] : [], query) }
        let id = Int(path[4]), tags = (setup["image_tags"] as? [Map] ?? [])
        if path.count == 5 { if method == "DELETE" { _ = change("images", { $0["id"] as? Int == id }) { $0["status"] = "delete_scheduled" } }; return json(Map()) }
        guard path.count > 6 else { return page(tags.filter { $0["_repo"] as? Int == id }.map { t in ["name": t["name"]!, "path": t["path"]!, "location": t["location"]!] }, query) }
        let mine = { (m: Map) in m["_repo"] as? Int == id && m["name"] as? String == path[6] }
        if method == "DELETE" { drop("image_tags", mine); return json(Map()) }
        return tags.first(where: mine).map { json($0) } ?? .nothing
    }

    /// Where a project can live: one's own name, then the groups.
    func spaces(_ words: String?) -> [Map] {
        let own = person(me), word = words?.lowercased() ?? ""
        let all: [Map] = [["id": 1, "name": own["name"]!, "path": own["username"]!, "kind": "user", "full_path": own["username"]!]] + list("groups").map { ["id": $0["id"]!, "name": $0["name"]!, "path": $0["path"] ?? $0["full_path"]!, "kind": "group", "full_path": $0["full_path"]!] }
        return all.filter { word.isEmpty || ($0["full_path"] as! String).lowercased().contains(word) }
    }

    /// A new project or group, or a copy of a project.
    mutating func made(_ kind: String, _ body: Map, out source: Map? = nil) -> Answer {
        guard var one = source ?? list(kind).first else { return .nothing }
        let id = (list(kind).compactMap { $0["id"] as? Int }.max() ?? 0) + 1, path = body["path"] as? String ?? "new", name = body["name"] as? String ?? path
        let home = body[kind == "groups" ? "parent_id" : "namespace_id"] as? Int
        let space = spaces(nil).first { $0["id"] as? Int == home && home != nil } ?? spaces(nil)[0]
        let full = kind == "groups" && home == nil ? path : "\(space["full_path"]!)/\(path)"
        one.merge(["id": id, "name": name, "path": path, "description": body["description"] ?? source?["description"] ?? "", "visibility": body["visibility"] ?? "private", "web_url": "https://gitlab.example/\(kind == "groups" ? "groups/" : "")\(full)", "avatar_url": NSNull()]) { $1 }
        if kind == "groups" { one.merge(["full_path": full, "full_name": name, "parent_id": home as Any? ?? NSNull()]) { $1 } }
        else {
            one.merge(["path_with_namespace": full, "name_with_namespace": "\(space["name"]!) / \(name)", "namespace": space, "star_count": 0, "forks_count": 0, "open_issues_count": 0]) { $1 }
            if let source { one["forked_from_project"] = source }
        }
        all[kind] = list(kind) + [one]
        return json(one)
    }

    /// The job behind a deployment. Run again, it puts the same version there once more.
    mutating func deploying(_ method: String, _ path: [String]) -> Answer? {
        let all = setup["deployments"] as? [Map] ?? []
        guard let old = all.first(where: { "\(($0["deployable"] as? Map)?["id"] ?? "")" == path[3] }), var job = old["deployable"] as? Map else { return nil }
        if path.last == "trace" { return Answer(body: Data(((self.all["logs"] as? [String: String])?[""] ?? "").utf8), plain: true) }
        if method == "POST", path.last == "retry" {
            let next = (all.compactMap { $0["id"] as? Int }.max() ?? 0) + 1
            job["id"] = next + 100
            job["status"] = "running"
            var new = old
            new.merge(["id": next, "iid": next, "status": "running", "created_at": time, "updated_at": time, "deployable": job, "user": person(me)]) { $1 }
            setup["deployments"] = [new] + all
        }
        job.merge(["created_at": job["created_at"] ?? old["created_at"]!, "started_at": old["created_at"]!, "duration": 48, "allow_failure": false, "web_url": "https://gitlab.example/\(Self.home)/-/jobs/\(job["id"]!)", "pipeline": ["id": 9215, "status": "success"] as Map]) { old, _ in old }
        return json(job)
    }

    /// `registry/repositories/21`: one by its number alone.
    func image(_ path: [String]) -> Answer { (setup["images"] as? [Map] ?? []).first { path.count == 3 && $0["id"] as? Int == Int(path[2]) }.map { json($0) } ?? .nothing }

    private mutating func pages(_ method: String, _ path: [String], _ query: [String: String], _ body: Map) -> Answer {
        if path.count > 3 { return page(setup["domains"] as? [Map] ?? [], query) }
        guard let site = setup["pages"] as? Map else { return .nothing }
        if method == "DELETE" { setup["pages"] = NSNull(); return json(Map()) }
        if method == "PATCH" { let new = site.merging(["is_unique_domain_enabled": body["pages_unique_domain_enabled"] ?? site["is_unique_domain_enabled"]!, "force_https": body["pages_https_only"] ?? site["force_https"]!]) { $1 }; setup["pages"] = new; return json(new) }
        return json(site)
    }

    /// A project or a group with what its settings say.
    mutating func whole(_ method: String, _ kind: String, _ thing: Map, _ body: Map) -> Answer {
        let id = thing["id"] as? Int, more = setup[kind] as? Map ?? [:]
        guard method == "PUT" else { return json(more.merging(thing) { $1 }) }
        var items = list(kind + "s")
        guard let i = items.firstIndex(where: { $0["id"] as? Int == id }) else { return .nothing }
        items[i].merge(body) { $1 }
        all[kind + "s"] = items
        return json(more.merging(items[i]) { $1 })
    }

    mutating func runner(_ method: String, _ path: [String], _ query: [String: String], _ body: Map) -> Answer {
        let mine = { (m: Map) in "\(m["id"]!)" == path[1] }
        if path.count > 2 {
            return page([["id": 612, "name": "test: iPhone", "stage": "test", "status": "failed", "ref": "sky-tiles", "created_at": now.addingTimeInterval(-540).formatted(.iso8601), "duration": 214.0, "project": ["id": 101, "path_with_namespace": Self.home]],
                         ["id": 601, "name": "build", "stage": "build", "status": "success", "ref": "main", "created_at": now.addingTimeInterval(-900).formatted(.iso8601), "duration": 168.0, "project": ["id": 101, "path_with_namespace": Self.home]]], query)
        }
        if method == "DELETE" { drop("runners", mine); return json(Map()) }
        return change("runners", mine) { m in if method == "PUT" { m.merge(body) { $1 } } }
    }

    // MARK: GraphQL

    mutating func setups(_ name: String, _ query: String, _ variables: Map) -> Answer? {
        let place = variables["path"] as? String ?? "", kind = query.contains("group(fullPath") ? "group" : "project"
        func answer(_ inside: Map) -> Answer { json(["data": [kind: inside]]) }
        switch name {
        case "Level": return answer(["maxAccessLevel": ["integerValue": place.hasPrefix("night-sky-club") ? 20 : 50]])
        case "Environments":
            let states = variables["states"] as? [String] ?? [], word = (variables["search"] as? String)?.lowercased(), done = things("deployments", in: place)
            let found = things("environments", in: place).filter { states.contains($0["state"] as! String) && (word == nil || ($0["name"] as! String).lowercased().contains(word!)) }
            return answer(["environments": ["pageInfo": Self.last, "nodes": found.map { e -> Map in
                let last = done.filter { ($0["environment"] as? Map)?["id"] as? Int == e["id"] as? Int && $0["status"] as? String == "success" }.max { ($0["iid"] as! Int) < ($1["iid"] as! Int) }
                return ["id": "gid://gitlab/Environment/\(e["id"]!)", "name": e["name"]!, "state": e["state"]!, "tier": (e["tier"] as? String ?? "other").uppercased(), "externalUrl": e["external_url"] ?? NSNull(), "autoStopAt": e["auto_stop_at"] ?? NSNull(), "createdAt": e["created_at"]!, "updatedAt": e["updated_at"] ?? NSNull(),
                        "lastDeployment": last.map { d -> Map in
                            let c = (d["deployable"] as! Map)["commit"] as! Map
                            return ["id": "gid://gitlab/Deployment/\(d["id"]!)", "iid": "\(d["iid"]!)", "status": "SUCCESS", "ref": d["ref"]!, "tag": d["tag"]!, "createdAt": d["created_at"]!, "finishedAt": d["updated_at"]!, "commit": ["id": "gid://gitlab/Commit/\(c["id"]!)", "sha": c["id"]!, "shortId": c["short_id"]!, "title": c["title"]!], "triggerer": graphPerson(d["user"] as! Map)]
                        } ?? NSNull()]
            }]])
        case "Members":
            let word = (variables["search"] as? String)?.lowercased()
            let found = (setup["members"] as? [Map] ?? []).filter { m in place.hasPrefix("hoshi") && (word == nil || (person(m["user"] as! String)["name"] as! String).lowercased().contains(word!)) && (kind == "project" || m["from"] != nil) }.sorted { ($0["level"] as! Int) > ($1["level"] as! Int) }
            return answer(["list": ["pageInfo": Self.last, "nodes": found.map { m -> Map in
                ["id": "gid://gitlab/ProjectMember/1", "accessLevel": ["integerValue": m["level"]!], "expiresAt": m["expires"] ?? NSNull(), "user": graphPerson(person(m["user"] as! String)), "group": m["from"].map { ["fullPath": $0] } ?? NSNull()]
            }]])
        case "States":
            return answer(["terraformStates": ["nodes": things("states", in: place).map { s -> Map in
                ["id": "gid://gitlab/Terraform::State/\(s["id"]!)", "name": s["name"]!, "lockedAt": s["locked_at"]!, "updatedAt": s["updated_at"]!, "lockedByUser": (s["locked_by"] as? String).map { graphPerson(person($0)) } ?? NSNull(), "latestVersion": ["serial": s["serial"]!, "downloadPath": "/api/v4/projects/101/terraform/state/\(s["name"]!)"]]
            }]])
        case "LockState", "UnlockState", "DeleteState":
            let id = Int(((variables["input"] as? Map)?["id"] as? String ?? "").split(separator: "/").last ?? ""), mine = { (m: Map) in m["id"] as? Int == id }, (when, who) = (time, me)
            if name == "DeleteState" { drop("states", mine) } else { _ = change("states", mine) { $0["locked_at"] = name == "LockState" ? when as Any : NSNull(); $0["locked_by"] = name == "LockState" ? who as Any : NSNull() } }
            return json(["data": ["done": ["errors": [String]()]]])
        default: return nil
        }
    }
}
