import Foundation
import Testing
@testable import GitLabAPI

/// How the answers only an administrator gets are read.
@Suite struct AdminTests {
    @Test func readsCountsWrittenForPeople() throws {
        let c = try GitLab.read(Counts.self, from: Data(#"{"users":"1,204","active_users":"987","projects":12,"merge_requests":"10 200"}"#.utf8))
        #expect(c.users == 1204 && c.activeUsers == 987 && c.projects == 12 && c.mergeRequests == 10200 && c.issues == 0)
    }
    @Test func readsAMigrationByEitherNumber() throws {
        let list = try GitLab.read([Migration].self, from: Data(#"[{"id":"12","job_class_name":"Fill","table_name":"notes","status":"active","progress":40.5},{"id":7,"job_class_name":"Drop","status":"finished"}]"#.utf8))
        #expect(list.map(\.id) == ["12", "7"] && list[1].isOver && !list[0].isOver)
    }
    @Test func readsNoLicense() throws { #expect(try GitLab.read(License?.self, from: Data("null".utf8)) == nil) }
    @Test func forgetsKeysAmongSettings() throws {
        let s = try GitLab.read(Setup.self, from: Data(#"{"signup_enabled":true,"runners_registration_token":"abc","recaptcha_private_key":"k","sentry_dsn":"https://k@s","password_authentication_enabled_for_web":true,"keep_latest_artifact":true,"home_page_url":"https://a.b","elasticsearch_password":"p"}"#.utf8))
        #expect(Set(s.fields.keys) == ["signup_enabled", "password_authentication_enabled_for_web", "keep_latest_artifact", "home_page_url"])
    }
    @Test func knowsWhoWaits() throws {
        let r = try GitLab.read(Resident.self, from: Data(#"{"id":6,"username":"ada","name":"Ada","state":"blocked_pending_approval","last_activity_on":"2026-12-27"}"#.utf8))
        #expect(r.standing == .waiting && r.lastActivityOn == "2026-12-27")
    }
}

/// The same against a throwaway GitLab where the token belongs to an administrator. Never against one with people in it:
/// `PONPOKO_ADMIN_URL=http://localhost:8929 PONPOKO_ADMIN_TOKEN=…`
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["PONPOKO_ADMIN_TOKEN"]?.isEmpty == false))
struct AdminLiveTests {
    let gitlab = GitLab(Instance(url: URL(string: ProcessInfo.processInfo.environment["PONPOKO_ADMIN_URL"] ?? "http://localhost:8929")!), credential: .token(ProcessInfo.processInfo.environment["PONPOKO_ADMIN_TOKEN"] ?? ""))
    private var now: String { String(Int(Date.now.timeIntervalSince1970)) }

    @Test func howItIsDoing() async throws {
        let c = try await gitlab.get(Calls.counts)
        #expect(c.users > 0)
        let w = try await gitlab.get(Calls.workshop)
        #expect(!w.isDown && w.jobs != nil && w.latency >= 0)
        _ = try await gitlab.get(Calls.migrations)
        // the free edition has no page about a licence at all
        if try await gitlab.get(Calls.metadata).enterprise == true { _ = try await gitlab.get(Calls.license) }
        await #expect(throws: Failure.self) { try await gitlab.get(Calls.audit) }
    }

    @Test func aPersonFromTheirAccountToItsEnd() async throws {
        let name = "try-\(now)"
        let made = try await gitlab.get(Calls.createUser(["username": .string(name), "name": "Try", "email": .string(name + "@example.com"), "force_random_password": true, "skip_confirmation": true]))
        #expect(made.standing == .active)
        for (step, state) in [(Resident.Step.block, Resident.State.blocked), (.unblock, .active), (.ban, .banned), (.unban, .active), (.deactivate, .deactivated), (.activate, .active)] {
            try await gitlab.run(Calls.take(step, made.id))
            #expect(try await gitlab.get(Calls.resident(made.id)).standing == state, "\(step)")
        }
        let changed = try await gitlab.get(Calls.update(user: made.id, ["note": "about", "external": true, "projects_limit": 3]))
        // an outsider makes no projects, whatever is asked
        #expect(changed.note == "about" && changed.external == true && changed.projectsLimit == 0)
        #expect(try await gitlab.get(Calls.resident(named: name)).map(\.id) == [made.id])
        for cut in Resident.Cut.allCases { _ = try await gitlab.page(Calls.residents(cut, "try")) }
        #expect(try await gitlab.page(Calls.residents(.external)).items.contains { $0.id == made.id })
        #expect(try await gitlab.get(Calls.memberships(made.id)).isEmpty)
        #expect(try await gitlab.get(Calls.associations(made.id)).projectsCount == 0)
        await #expect(throws: Failure.self) { try await gitlab.run(Calls.dropTwoFactor(made.id)) }
        try await gitlab.run(Calls.delete(user: made.id, whole: true))
    }

    @Test func wordsLooksAndApplications() async throws {
        let a = try await gitlab.get(Calls.createAnnouncement(["message": "Try", "broadcast_type": "banner", "theme": "red", "dismissable": true, "starts_at": .string(Date.now.formatted(.iso8601)), "ends_at": .string(Date.now.addingTimeInterval(3600).formatted(.iso8601))]))
        let server = try await Server.ask(gitlab)
        #expect((a.theme == "red" || !server.has(.bannerColours)) && a.active == true)
        #expect(try await gitlab.get(Calls.update(announcement: a.id, ["message": "Tried"])).message == "Tried")
        #expect(try await gitlab.page(Calls.announcements).items.contains { $0.id == a.id })
        try await gitlab.run(Calls.delete(announcement: a.id))
        let look = try await gitlab.get(Calls.update(appearance: ["header_message": "Try"]))
        #expect(look.text("header_message") == "Try")
        #expect(try await gitlab.get(Calls.update(appearance: ["header_message": ""])).text("header_message") == "")
        let client = try await gitlab.get(Calls.createClient(name: "Ponpoko", address: "ponpoko://oauth", scopes: ["api"], confidential: false))
        #expect(client.applicationId.count > 20 && (client.scopes ?? ["api"]) == ["api"] && client.confidential == false)
        #expect(try await gitlab.page(Calls.clients).items.contains { $0.id == client.id })
        try await gitlab.run(Calls.delete(client: client.id))
    }

    @Test func theInstanceAsAPlaceToSetUp() async throws {
        let key = "TRY_\(now)"
        let v = try await gitlab.get(Calls.createVariable(in: .instance, ["key": .string(key), "value": "one"]))
        #expect(try await gitlab.page(Calls.variables(in: .instance)).items.contains { $0.key == key })
        #expect(try await gitlab.get(Calls.update(in: .instance, variable: v, ["value": "two"])).value == "two")
        try await gitlab.run(Calls.delete(in: .instance, variable: v))
        let h = try await gitlab.get(Calls.createHook(in: .instance, ["url": "https://example.com/try", "name": "Try", "push_events": false, "repository_update_events": true]))
        #expect(h.events == [.repositoryUpdate])
        #expect(try await gitlab.get(Calls.update(in: .instance, hook: h.id, ["push_events": true])).events == [.push, .repositoryUpdate])
        try await gitlab.run(Calls.delete(in: .instance, hook: h.id))
        _ = try await gitlab.page(Calls.runners(in: .instance))
        let r = try await gitlab.get(Calls.createRunner(["runner_type": "instance_type", "description": "try", "run_untagged": true]))
        #expect(try await gitlab.page(Calls.runners(in: .instance)).items.contains { $0.id == r.id })
        try await gitlab.run(Calls.delete(runner: r.id))
        let s = try await gitlab.get(Calls.settings(.instance))
        #expect(s.on("signup_enabled") != nil)
        #expect(try await gitlab.get(Calls.update(.instance, settings: ["after_sign_up_text": "Try"])).text("after_sign_up_text") == "Try")
        _ = try await gitlab.get(Calls.update(.instance, settings: ["after_sign_up_text": ""]))
        #expect(try await gitlab.page(Calls.everyProject()).items.allSatisfy { $0.statistics != nil })
        _ = try await gitlab.page(Calls.everyGroup())
    }

    /// Without the paid tier every one of these is told plainly, and nothing breaks.
    @Test func numbersWithoutAPaidTier() async throws {
        guard let p = try await gitlab.page(Calls.everyProject()).items.first else { return }
        let space = Space.project(ProjectID(p.id))
        for period in Insight.Period.allCases {
            let i = try await gitlab.insight(in: space, path: p.pathWithNamespace, period)
            #expect(i.pipelines != nil && i.dora.isEmpty)
        }
        let server = try await Server.ask(gitlab)
        #expect((try? await gitlab.severities(in: space, path: p.pathWithNamespace)) == nil)
        // an empty list here, and only the counts tell that there is nothing of the kind
        if server.enterprise { #expect(try await gitlab.vulnerabilities(in: space, path: p.pathWithNamespace, VulnerabilityFilter()).items.isEmpty) }
        #expect(await gitlab.powers().duo == false)
        if server.has(.duoTalks) { #expect(try await gitlab.talks().isEmpty) }
    }
}
