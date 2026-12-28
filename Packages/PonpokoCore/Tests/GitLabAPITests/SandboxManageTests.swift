import Foundation
import Testing
@testable import GitLabAPI

/// What a project gives out and how it is set up, written and taken back on the sandbox project.
extension Sandbox {
    private var space: Space { .project(project) }
    private var now: String { String(Int(Date.now.timeIntervalSince1970)) }
    private func inAMonth() -> String { Date.now.addingTimeInterval(30 * 86400).formatted(.iso8601.year().month().day()) }

    @Test func aReleaseAndItsLinks() async throws {
        let tag = "try/\(now)"
        var r = try await gitlab.get(Calls.createRelease(project, tag: tag, from: "main", ["name": "Sky", "description": "- one"]))
        #expect(r.tagName == tag && r.title == "Sky" && r.commit != nil && r.assets?.sources?.isEmpty == false)
        let link = try await gitlab.get(Calls.addLink(project, release: tag, name: "sky.zip", url: "https://example.org/sky.zip", .package))
        #expect(link.kind == .package)
        r = try await gitlab.get(Calls.update(project, release: tag, ["name": "", "description": "- two"]))
        #expect(r.description == "- two" && r.assets?.links?.map(\.id) == [link.id])
        try await gitlab.run(Calls.delete(project, release: tag, link: link.id))
        #expect(try await gitlab.page(Calls.releases(project)).items.contains { $0.tagName == tag })
        for format in ["zip", "tar.gz"] {
            let file = try await gitlab.file(Calls.archive(project, ref: tag, format: format))
            #expect(try Data(contentsOf: file).prefix(2) == (format == "zip" ? Data("PK".utf8) : Data([0x1f, 0x8b])))
        }
        try await gitlab.run(Calls.delete(project, release: tag))
        try await gitlab.run(Calls.deleteTag(project, tag))
    }

    @Test func anEnvironmentFromItsStartToItsEnd() async throws {
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace, name = "review/\(now)"
        let made = try await gitlab.get(Calls.createEnvironment(project, ["name": .string(name), "external_url": "https://example.org", "tier": "staging"]))
        #expect(made.folder == "review" && made.tier == "staging")
        #expect(try await gitlab.get(Calls.update(project, environment: made.id, ["external_url": "https://example.com"])).externalUrl == "https://example.com")
        #expect(try await gitlab.environments(path, search: name).items.map(\.id) == [made.id])
        #expect(try await gitlab.page(Calls.deployments(project, environment: name)).items.isEmpty)
        try await gitlab.run(Calls.stop(project, environment: made.id, force: true))
        #expect(try await gitlab.environments(path, stopped: true).items.contains { $0.id == made.id && $0.isStopped })
        try await gitlab.run(Calls.delete(project, environment: made.id))
        #expect(try await gitlab.level(in: space, path: path) >= 40)
    }

    @Test func variablesSchedulesAndTriggers() async throws {
        let key = "SKY_\(now)"
        for scope in ["*", "production"] {
            let v = try await gitlab.get(Calls.createVariable(in: space, ["key": .string(key), "value": "one", "environment_scope": .string(scope), "description": "about"]))
            #expect(v.scope == scope && v.description == "about")
        }
        let all = try await gitlab.all(Calls.variables(in: space)).filter { $0.key == key }
        #expect(Set(all.map(\.id)).count == 2)
        let one = try #require(all.first { $0.scope == "production" })
        #expect(try await gitlab.get(Calls.update(in: space, variable: one, ["value": "two", "protected": true])).value == "two")
        #expect(try await gitlab.all(Calls.variables(in: space)).first { $0.key == key && $0.scope == "*" }?.value == "one")
        for v in all { try await gitlab.run(Calls.delete(in: space, variable: v)) }

        var s = try await gitlab.get(Calls.createSchedule(project, ["description": "try", "ref": "main", "cron": "0 4 * * 1", "cron_timezone": "Europe/Moscow", "active": false]))
        #expect(s.branch == "main" && !s.active)
        try await gitlab.run(Calls.set(project, schedule: s.id, variable: Variable(key: "DEEP", value: "yes"), new: true))
        try await gitlab.run(Calls.set(project, schedule: s.id, variable: Variable(key: "DEEP", value: "no"), new: false))
        s = try await gitlab.get(Calls.schedule(project, s.id))
        #expect(s.variables?.first?.value == "no")
        try await gitlab.run(Calls.delete(project, schedule: s.id, variable: "DEEP"))
        #expect(try await gitlab.get(Calls.update(project, schedule: s.id, ["cron": "0 5 * * *"])).cron == "0 5 * * *")
        #expect(try await gitlab.get(Calls.own(project, schedule: s.id)).owner != nil)
        try await gitlab.run(Calls.delete(project, schedule: s.id))

        let t = try await gitlab.get(Calls.createTrigger(project, "try"))
        #expect(try await gitlab.all(Calls.triggers(project)).contains { $0.id == t.id })
        #expect(!t.token.isEmpty)
        try await gitlab.run(Calls.delete(project, trigger: t.id))
    }

    @Test func guardsHooksKeysAndTokens() async throws {
        let mask = "try-\(now)-*"
        var b = try await gitlab.get(Calls.protect(project, branch: mask, push: 40, merge: 30, force: false))
        b = try await gitlab.change(project, b, push: 0, merge: 40, force: true)
        #expect(b.pushAccessLevels?.map(\.accessLevel) == [0] && b.mergeAccessLevels?.map(\.accessLevel) == [40] && b.allowForcePush == true)
        try await gitlab.run(Calls.unprotect(project, branch: mask))
        #expect(try await gitlab.get(Calls.protect(project, tag: mask, create: 40)).createAccessLevels?.first?.accessLevel == 40)
        try await gitlab.run(Calls.unprotect(project, tag: mask))

        var h = try await gitlab.get(Calls.createHook(in: space, ["url": "https://example.org/try", "name": "try", "push_events": true, "issues_events": true, "enable_ssl_verification": true]))
        #expect(h.events == [.push, .issues])
        h = try await gitlab.get(Calls.update(in: space, hook: h.id, ["push_events": false, "url": "https://example.org/try"]))
        #expect(h.events == [.issues])
        if try await has("17.4") { _ = try await gitlab.page(Calls.deliveries(in: space, hook: h.id), size: 20) }
        try await gitlab.run(Calls.delete(in: space, hook: h.id))

        let deploy = try await gitlab.get(Calls.createDeployToken(in: space, name: "try", scopes: ["read_repository"], until: inAMonth()))
        #expect(deploy.token != nil && deploy.scopes == ["read_repository"])
        try await gitlab.run(Calls.delete(in: space, deployToken: deploy.id))
        let made = try await gitlab.get(Calls.createAccessToken(in: space, name: "try", 20, scopes: ["read_api"], until: inAMonth()))
        let turned = try await gitlab.get(Calls.rotate(in: space, accessToken: made.id, until: inAMonth()))
        #expect(made.token != nil && turned.token != nil && turned.token != made.token)
        try await gitlab.run(Calls.delete(in: space, accessToken: turned.id))
    }

    /// With a token made for it: one that is renewed stops working, and the tests' own is still needed.
    @Test func aTokenRenewsItself() async throws {
        // before that only a person's own token may, not a project's
        guard try await has("18.0") else { return }
        let made = try await gitlab.get(Calls.createAccessToken(in: space, name: "try to renew", 40, scopes: ["api"], until: inAMonth()))
        let old = GitLab(gitlab.instance, credential: .token(made.token ?? ""))
        let day = Date.now.addingTimeInterval(60 * 86400).formatted(.iso8601.year().month().day())
        let new = try await old.get(Calls.renewToken(until: day))
        #expect(new.token != nil && new.token != made.token && new.expiresAt == day)
        let same = try await GitLab(gitlab.instance, credential: .token(new.token ?? "")).get(Calls.token)
        #expect(same.expiresAt == day && same.scopes == ["api"])
        await #expect(throws: Failure.self) { _ = try await old.get(Calls.token) }
        try await gitlab.run(Calls.delete(in: space, accessToken: same.id ?? 0))
    }

    @Test func aConfigurationIsChecked() async throws {
        let text = "stages: [build, test]\ncompile:\n  stage: build\n  script: make\nunit:\n  stage: test\n  script: make test\n  rules:\n    - if: $CI_COMMIT_BRANCH == \"main\"\n"
        let plain = try await gitlab.get(Calls.lint(project, text, jobs: true))
        #expect(plain.valid && plain.jobs?.map(\.name) == ["compile", "unit"] && plain.mergedYaml?.contains("make test") == true)
        let imitated = try await gitlab.get(Calls.lint(project, text, jobs: true, imitating: "main"))
        #expect(imitated.valid && imitated.jobs?.map(\.name) == ["compile", "unit"])
        let wrong = try await gitlab.get(Calls.lint(project, "compile:\n  stage: nowhere\n  script: make\n", jobs: true))
        #expect(!wrong.valid && !wrong.errors.isEmpty)
    }

    @Test func flagsStatesPeopleAndSettings() async throws {
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace, name = "try_\(now)"
        var f = try await gitlab.get(Calls.createFlag(project, name: name, about: "about", active: true, [.init(.everybody)]))
        #expect(f.strategies?.first?.kind == .everybody)
        f = try await gitlab.get(Calls.update(project, flag: name, ["active": false, "strategies": Calls.strategies([.init(.percent, ["percentage": "20", "groupId": "default"], in: ["production"])], instead: f.strategies ?? [])]))
        #expect(!f.active && f.strategies?.map(\.percentage) == [20] && f.strategies?.first?.scopes?.map(\.environmentScope) == ["production"])
        try await gitlab.run(Calls.delete(project, flag: name))

        if let state = try await gitlab.terraform(path).first {
            try await gitlab.lock(state, true)
            #expect(try await gitlab.terraform(path).first?.lockedAt != nil)
            try await gitlab.lock(state, false)
        }

        #expect(try await gitlab.members(in: space, path: path).items.first?.level == 50)
        _ = try await gitlab.page(Calls.invitations(in: space))
        #expect(try await gitlab.page(Calls.askers(in: space)).items.isEmpty)

        let setup = try await gitlab.get(Calls.settings(space)), was = setup.text("description") ?? ""
        #expect(try await gitlab.get(Calls.update(space, settings: ["description": "try", "wiki_access_level": "private"])).text("description") == "try")
        let back = try await gitlab.get(Calls.update(space, settings: ["description": .string(was), "wiki_access_level": .string(setup.text("wiki_access_level") ?? "enabled")]))
        #expect(back.text("wiki_access_level") == setup.text("wiki_access_level"))
        try await gitlab.run(Calls.archive(project, true))
        #expect(try await gitlab.get(Calls.project(project)).archived == true)
        try await gitlab.run(Calls.archive(project, false))
    }

    @Test func registries() async throws {
        let packages = try await gitlab.page(Calls.packages(in: space)).items
        if let p = packages.first {
            let files = try await gitlab.all(Calls.files(project, package: p.id))
            #expect(try await gitlab.get(Calls.package(project, p.id)).name == p.name && !files.isEmpty)
            if let file = files.first, let call = Calls.download(project, p, file) {
                let here = try await gitlab.file(call)
                #expect(try Data(contentsOf: here).count == file.size)
                try? FileManager.default.removeItem(at: here)
            }
        }
        if let r = try await gitlab.page(Calls.images(in: space)).items.first, let t = try await gitlab.page(Calls.tags(project, images: r.id)).items.first {
            #expect(try await gitlab.get(Calls.tag(project, images: r.id, t.name)).totalSize ?? 0 > 0)
        }
        for r in try await gitlab.page(Calls.runners(in: space)).items.prefix(1) { #expect(try await gitlab.get(Calls.runner(r.id)).id == r.id) }
    }

    @Test func anIncidentAndItsStory() async throws {
        let one = try await gitlab.get(Calls.createIssue(project, title: "Incident \(now)", description: "", ["issue_type": "incident"]))
        do {
            let path = one.path
            try await gitlab.set(.high, project: path, issue: one.iid)
            #expect(try await gitlab.get(Calls.issue(project, one.iid)).first?.severity == "HIGH")
            try await gitlab.add(happening: "Looked at it", at: .now.addingTimeInterval(-60), toIssue: one.id)
            let story = try await gitlab.happenings(path, issue: one.id)
            let mine = try #require(story.first { $0.note == "Looked at it" })
            #expect(mine.editable && story.contains { !$0.editable })
            try await gitlab.delete(happening: mine.id)
        } catch { _ = try? await gitlab.run(Calls.delete(project, issue: one.iid)); throw error }
        try await gitlab.run(Calls.delete(project, issue: one.iid))
    }

    /// Takes away for good what a test has made: a server keeps a deleted project for some days otherwise.
    private func erase(_ id: Int) async {
        let space = Space.project(ProjectID(id))
        _ = try? await gitlab.run(Calls.delete(space))
        for _ in 0..<5 {
            guard let left = try? await gitlab.get(Calls.settings(space)) else { return }
            _ = try? await gitlab.run(Endpoint<Nothing>(.delete, space.path, query: ["permanently_remove": "true", "full_path": left.text("path_with_namespace")]))
            try? await Task.sleep(for: .seconds(2))
        }
    }

    /// Without a group: one of the first level can't be taken away at once.
    @Test func aProjectAndItsCopy() async throws {
        let name = "ponpoko-test-\(now)", me = try await gitlab.get(Calls.me).username
        #expect(try await gitlab.page(Calls.namespaces(me)).items.contains { $0.fullPath == me && $0.kind == "user" })
        let one = try await gitlab.get(Calls.createProject(["name": .string(name), "path": .string(name), "visibility": "private", "initialize_with_readme": true]))
        var copy: Project?
        do {
            #expect(one.pathWithNamespace == "\(me)/\(name)" && one.defaultBranch != nil)
            copy = try await gitlab.get(Calls.fork(ProjectID(one.id), ["name": .string(name + "-copy"), "path": .string(name + "-copy"), "namespace_path": .string(me), "visibility": "private"]))
            #expect(copy?.pathWithNamespace == "\(me)/\(name)-copy")
        } catch { await erase(one.id); throw error }
        if let copy { await erase(copy.id) }
        await erase(one.id)
        await #expect(throws: Failure.self) { try await gitlab.get(Calls.settings(.project(ProjectID(one.id)))) }
    }
}
