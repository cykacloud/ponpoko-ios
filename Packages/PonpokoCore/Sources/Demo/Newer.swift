import Foundation

/// A queue into a branch, letters from people without an account, times when nothing is deployed, mirrors, and what breaks while people use the app.
extension World {
    private func ago(_ minutes: Double) -> String { now.addingTimeInterval(-minutes * 60).formatted(.iso8601) }

    mutating func addNewer() {
        var projects = list("projects")
        for i in projects.indices {
            switch projects[i]["path_with_namespace"] as? String {
            case "hoshi/ephemeris": projects[i]["merge_trains_enabled"] = true
            case "hoshi/website": projects[i]["service_desk_enabled"] = true; projects[i]["service_desk_address"] = "hello+hoshi-website-105-issue-@gitlab.example"
            default: break
            }
        }
        all["projects"] = projects
        addTrain()
        addLetters()
        addPlaces()
    }

    // MARK: the queue

    private mutating func addTrain() {
        guard let like = list("mrs").first(where: { $0["iid"] as? Int == 76 }) else { return }
        let new: [(Int, String, String, String, String, String, Double)] = [
            (74, "Keep a year of orbits instead of a month", "taro", "year-of-orbits", "ci_still_running", "running", 31), (75, "Answer in the units the caller asks for", "ines", "units", "ci_still_running", "running", 24),
            (77, "Tides for a place by the sea", "mika", "tides", "ci_still_running", "pending", 9), (78, "Say when a comet can be seen with the naked eye", "juno", "comets", "mergeable", "success", 70),
            (73, "Leap seconds come from a file", "taro", "leap-seconds", "not_open", "success", 190), (72, "Close the database before the server stops", "mika", "close-database", "not_open", "success", 260),
        ]
        var cars: [Map] = []
        for (n, (iid, title, who, branch, standing, run, minutes)) in new.enumerated() {
            let full = "hoshi/ephemeris!\(iid)", web = "https://gitlab.example/hoshi/ephemeris/-/merge_requests/\(iid)", gone = standing == "not_open"
            let pipeline: Map = ["id": 9100 + iid, "iid": iid, "project_id": 102, "ref": gone ? "main" : "refs/merge-requests/\(iid)/train", "sha": String(repeating: "\(iid % 10)c", count: 20), "status": run, "created_at": ago(minutes), "duration": gone ? 398.0 : NSNull()]
            all["mrs"] = list("mrs") + [like.merging([
                "id": 6000 + iid, "iid": iid, "title": title, "description": "", "author": person(who), "reviewers": [Map](), "labels": [Map](), "source_branch": branch, "detailed_merge_status": standing, "state": gone ? "merged" : "opened", "user_notes_count": 0,
                "created_at": ago(minutes + 2000), "updated_at": ago(minutes), "merged_at": gone ? ago(minutes - 14) : NSNull(), "head_pipeline": pipeline, "web_url": web, "references": ["short": "!\(iid)", "relative": "!\(iid)", "full": full], "_added": 20 + iid, "_removed": iid % 9, "_approved": true,
            ]) { $1 }]
            guard iid != 78 else { continue }
            cars.append(car(700 + n, iid: iid, title: title, by: who, pipeline, minutes, status: gone ? "merged" : iid == 77 ? "stale" : "fresh"))
        }
        all["cars"] = cars
    }

    private func car(_ id: Int, iid: Int, title: String, by who: String, _ pipeline: Any, _ minutes: Double, status: String) -> Map {
        ["id": id, "merge_request": ["id": 6000 + iid + (iid == 76 ? 20 : 0), "iid": iid, "project_id": 102, "title": title, "state": status == "merged" ? "merged" : "opened", "web_url": "https://gitlab.example/hoshi/ephemeris/-/merge_requests/\(iid)"] as Map, "user": person(who), "pipeline": pipeline,
         "created_at": ago(minutes), "updated_at": ago(minutes), "target_branch": "main", "status": status, "merged_at": status == "merged" ? ago(minutes - 14) : NSNull(), "duration": status == "merged" ? 840 : NSNull()]
    }

    mutating func train(_ method: String, _ project: String, _ path: [String], _ query: [String: String], _ body: Map) -> Answer {
        guard project == "hoshi/ephemeris" else { return Answer(status: 403, body: Data(#"{"message":"403 Forbidden"}"#.utf8)) }
        if method == "POST", let iid = Int(path.last ?? "") {
            guard let mr = list("mrs").first(where: { ($0["references"] as? Map)?["full"] as? String == "\(project)!\(iid)" }) else { return .nothing }
            if body["auto_merge"] as? Bool == true { _ = edit("mrs", "\(project)!\(iid)") { $0["merge_when_pipeline_succeeds"] = true }; return Answer(status: 202, body: Data("[]".utf8)) }
            next += 1
            all["cars"] = list("cars") + [car(next, iid: iid, title: mr["title"] as? String ?? "", by: me, mr["head_pipeline"] ?? NSNull(), 0, status: "fresh")]
            return Answer(status: 201, body: Data("[]".utf8))
        }
        let gone = query["scope"] == "complete", cars = list("cars").filter { ($0["status"] as? String == "merged") == gone && (path.count < 4 || $0["target_branch"] as? String == path[3]) }
        return page(cars, query)
    }
    mutating func leaveTrain(_ iid: String) { all["cars"] = list("cars").filter { "\(($0["merge_request"] as? Map)?["iid"] ?? 0)" != iid || $0["status"] as? String == "merged" } }

    // MARK: letters

    private mutating func addLetters() {
        let bot: Map = ["id": 90, "username": "support-bot", "name": "GitLab Support Bot", "state": "active", "avatar_url": NSNull(), "web_url": "https://gitlab.example/support-bot"]
        let new: [(Int, String, String, String, Double, Int, String?)] = [
            (23, "The map is mirrored in the southern hemisphere", "amara@school.example", "We use the planetarium in our astronomy club in Cape Town. Orion stands on his head, which is right, but the map turns the other way from the sky. Is there a setting for it?", 42, 2, "juno"),
            (22, "May we print the star chart in a book?", "editor@press.example", "We are making a children's book about constellations and would like to use the chart from your front page, with your name under it.", 320, 0, nil),
            (19, "No sound in the night tour", "luis@home.example", "The tour plays without any sound on my tablet. Everything else has sound.", 4100, 0, "mika"),
        ]
        let issues: [Map] = new.map { iid, title, from, text, minutes, notes, who in
            ["id": 8500 + iid, "iid": iid, "project_id": 105, "title": title, "description": text, "state": iid == 19 ? "closed" : "opened", "created_at": ago(minutes + 30), "updated_at": ago(minutes), "author": bot, "assignees": who.map { [person($0)] } ?? [], "labels": [Map](), "user_notes_count": notes,
             "subscribed": false, "issue_type": "issue", "confidential": true, "service_desk_reply_to": from, "web_url": "https://gitlab.example/hoshi/website/-/issues/\(iid)", "references": ["short": "#\(iid)", "relative": "#\(iid)", "full": "hoshi/website#\(iid)"]]
        }
        all["issues"] = list("issues") + issues
        func note(_ id: Int, _ who: String, _ text: String, _ minutes: Double, inside: Bool) -> Map { ["id": "l\(id)", "individual_note": true, "notes": [["id": 31000 + id, "author": person(who), "body": text, "created_at": ago(minutes), "updated_at": ago(minutes), "system": false, "resolvable": false, "resolved": NSNull(), "internal": inside] as Map]] }
        var talk = all["talk"] as? [String: [Map]] ?? [:]
        talk["hoshi/website#23"] = [note(1, "juno", "Thank you for writing! The map should turn with the sky, so this is our mistake. I'll answer here as soon as it is mended.", 50, inside: false),
                                    note(2, "mika", "The latitude loses its sign on the way to the renderer. It is hoshi/planetarium#92 once more, in another place.", 42, inside: true)]
        all["talk"] = talk
    }

    /// What the commits say of themselves for the changelog.
    func changelog(_ project: String, _ query: [String: String]) -> Answer {
        let head = "## \(query["version"] ?? "") (\(now.formatted(.iso8601.year().month().day())))\n\n"
        guard project == "hoshi/planetarium" else { return json(["notes": head + "No changes.\n"]) }
        func line(_ n: Int, _ text: String) -> String { let sha = list("commits")[n]["id"] as? String ?? ""; return "- [\(text)](https://gitlab.example/hoshi/planetarium/-/commit/\(sha)) ([merge request](https://gitlab.example/hoshi/planetarium/-/merge_requests/214))" }
        return json(["notes": head + "### Added (2 changes)\n\n\(line(0, "The sky is drawn in tiles"))\n\(line(1, "Constellation names in twelve languages"))\n\n### Fixed (1 change)\n\n\(line(2, "The compass no longer drifts next to a magnetic case"))\n"])
    }

    // MARK: where it is put to work

    private mutating func addPlaces() {
        var setup = all["setup"] as? Map ?? [:]
        func things(_ kind: String) -> [Map] { setup[kind] as? [Map] ?? [] }
        // one project is frozen whenever it is looked at, the other never is at that moment
        func cron(_ days: Double, _ hour: Int) -> String { var c = Calendar(identifier: .gregorian); c.timeZone = .gmt; return "0 \(hour) * * \(c.component(.weekday, from: now.addingTimeInterval(days * 86400)) - 1)" }
        setup["freezes"] = [["id": 61, "freeze_start": cron(3, 18), "freeze_end": cron(5, 8), "cron_timezone": "UTC"], ["id": 62, "_in": "hoshi/ephemeris", "freeze_start": cron(-1, 18), "freeze_end": cron(1, 8), "cron_timezone": "UTC"]] as [Map]
        setup["protected_environments"] = [["name": "production", "deploy_access_levels": [["id": 71, "access_level": 40, "access_level_description": "Maintainers", "user_id": NSNull(), "group_id": NSNull()] as Map], "required_approval_count": 0,
            "approval_rules": [["id": 72, "access_level": 40, "access_level_description": "Maintainers", "required_approvals": 1, "user_id": NSNull(), "group_id": NSNull()], ["id": 73, "user_id": 5, "access_level": NSNull(), "access_level_description": person("ines")["name"]!, "required_approvals": 1, "group_id": NSNull()]] as [Map]]] as [Map]
        setup["mirrors"] = [
            ["id": 81, "enabled": true, "url": "https://*****:*****@github.example/hoshi/planetarium.git", "update_status": "finished", "last_update_at": ago(47), "last_successful_update_at": ago(47), "last_error": NSNull(), "only_protected_branches": false, "keep_divergent_refs": false],
            ["id": 82, "enabled": true, "url": "https://*****:*****@code.example/sky/planetarium.git", "update_status": "failed", "last_update_at": ago(44), "last_successful_update_at": ago(8700), "last_error": "remote: Invalid username or token.\nfatal: Authentication failed for 'https://code.example/sky/planetarium.git/'", "only_protected_branches": true, "keep_divergent_refs": true],
        ] as [Map]
        if let place = things("environments").first(where: { $0["name"] as? String == "production" }), let was = things("deployments").first(where: { ($0["environment"] as? Map)?["name"] as? String == "production" && $0["status"] as? String == "success" }) {
            setup["environments"] = things("environments") + [place.merging(["id": 41, "_in": "hoshi/ephemeris", "external_url": "https://api.hoshi.example", "description": ""]) { $1 }]
            setup["deployments"] = things("deployments") + [was.merging(["id": 4100, "iid": 12, "_in": "hoshi/ephemeris", "ref": "main", "tag": false, "environment": ["id": 41, "name": "production"]]) { $1 }]
        }
        all["setup"] = setup
    }

    func source(_ method: String, _ project: String) -> Answer {
        guard project == "hoshi/star-catalog" else { return Answer(status: 400, body: Data(#"{"message":"Pull mirroring isn't enabled"}"#.utf8)) }
        return json(["id": 3, "enabled": true, "url": "https://code.example/stars/catalog.git", "update_status": "finished", "last_error": NSNull(), "last_update_at": ago(28), "last_successful_update_at": ago(28)] as Map)
    }

    /// Who may deploy comes as a list of what is added and what is taken away.
    static func steps(_ new: Any, over old: Any?) -> [Map] {
        let all = new as? [Map] ?? [], away = Set(all.filter { $0["_destroy"] as? Bool == true }.compactMap { $0["id"] as? Int })
        let kept = (old as? [Map] ?? []).filter { !away.contains($0["id"] as? Int ?? 0) }
        return kept + all.filter { $0["_destroy"] == nil }.enumerated().map { n, m in m.merging(["id": 900 + n + kept.count]) { a, _ in a } }
    }

    // MARK: what breaks

    private var faults: [Map] {
        let all: [(Int, String, String, String, Int, Int, Double, Double, String, String)] = [
            (501, "Index out of range", "Fatal error: Index out of range: 300 of 300", "SkyRenderer.visible(_:)", 214, 87, 4, 1500, "UNRESOLVED", "PLANETARIUM-7K"),
            (502, "The compass gave no answer", "CompassError.timeout after 5.0 s", "Compass.heading()", 96, 41, 38, 15800, "UNRESOLVED", "PLANETARIUM-6C"),
            (503, "Lost connection to the telescope", "POSIXErrorCode(rawValue: 54): Connection reset by peer", "Telescope.send(_:)", 1842, 312, 11, 220_000, "IGNORED", "PLANETARIUM-2A"),
            (504, "Orbit has no epoch", "DecodingError.valueNotFound: epoch", "Orbit.init(from:)", 58, 52, 9300, 21000, "RESOLVED", "PLANETARIUM-5F"),
        ]
        return all.map { id, title, message, place, count, people, last, first, status, short in
            ["id": "gid://gitlab/Gitlab::ErrorTracking::DetailedError/\(id)", "title": title, "message": message, "culprit": place, "shortId": short, "status": status, "externalUrl": NSNull(), "count": count, "userCount": people, "firstSeen": ago(first), "lastSeen": ago(last),
             "frequency": (0..<24).map { h in ["time": ago(Double(23 - h) * 60), "count": status == "RESOLVED" ? 0 : max(0, (h * 7 + id * 3) % 13 + (h > 17 ? 6 : 0) - 3)] as Map }]
        }
    }

    func broken(_ name: String, _ v: Map) -> Answer? {
        guard name.hasPrefix("Fault") else { return nil }
        guard v["path"] as? String == "hoshi/planetarium" else { return json(["data": ["project": ["sentryErrors": ["errors": NSNull()] as Map] as Map] as Map, "errors": [["message": "Error Tracking is not enabled"]]] as Map) }
        let id = v["id"] as? String, one = faults.first { $0["id"] as? String == id }
        switch name {
        case "Faults":
            let word = (v["search"] as? String)?.lowercased(), sort = v["sort"] as? String
            let kept = faults.filter { word == nil || "\($0["title"]!) \($0["message"]!)".lowercased().contains(word!) }
            let sorted = sort == "frequency" ? kept.sorted { $0["count"] as! Int > $1["count"] as! Int } : kept.sorted { ($0[sort == "first_seen" ? "firstSeen" : "lastSeen"] as! String) > ($1[sort == "first_seen" ? "firstSeen" : "lastSeen"] as! String) }
            return json(["data": ["project": ["sentryErrors": ["errors": ["nodes": sorted, "pageInfo": ["hasNextPage": false, "endCursor": NSNull()]]]]]])
        case "FaultTrace":
            func call(_ file: String, _ function: String, _ line: Int, _ code: [String]) -> Map { ["fileName": file, "function": function, "line": String(line), "traceContext": code.enumerated().map { ["line": line - code.count / 2 + $0.offset, "code": $0.element] as Map }] }
            return json(["data": ["project": ["sentryErrors": ["errorStackTrace": ["stackTraceEntries": [
                call("App/SkyScreen.swift", "SkyScreen.body.getter", 41, ["        Canvas { context, size in", "            renderer.draw(in: context, size)", "        }"]),
                call("Sources/Sky/SkyRenderer.swift", "SkyRenderer.draw(in:_:)", 88, ["    func draw(in context: GraphicsContext, _ size: CGSize) {", "        for star in visible(bounds) { star.draw(in: context) }", "    }"]),
                call("Sources/Sky/SkyRenderer.swift", "SkyRenderer.visible(_:)", 63, ["        let last = index(of: bounds.maxX)", "        // the catalog is sorted from west to east", "        return stars[first...last]", "    }", ""]),
            ]]]]]] as Map)
        default: return json(["data": ["project": ["one": one as Any? ?? NSNull(), "more": ["firstReleaseShortVersion": "3.1.0", "lastReleaseShortVersion": "3.1.2", "gitlabIssuePath": id?.hasSuffix("/502") == true ? "https://gitlab.example/hoshi/planetarium/-/issues/92" as Any : NSNull()] as Map] as Map]] as Map)
        }
    }
}
