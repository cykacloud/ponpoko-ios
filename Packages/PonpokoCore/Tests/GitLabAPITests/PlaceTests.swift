import Foundation
import Testing
@testable import GitLabAPI

@Suite struct PlaceTests {
    let lab = Instance(url: URL(string: "https://git.example.org")!)
    func place(_ s: String) -> Place? { Place(url: URL(string: s)!, on: lab) }

    @Test func readsAddresses() {
        #expect(place("https://git.example.org/a/b/-/merge_requests/12/diffs#note_4") == .mergeRequest("a/b", 12))
        #expect(place("https://git.example.org/a/b/c/-/issues/7") == .issue("a/b/c", 7))
        #expect(place("https://git.example.org/a/b/-/work_items/7") == .issue("a/b", 7))
        #expect(place("https://git.example.org/a/b/-/pipelines") == .pipelines("a/b"))
        #expect(place("https://git.example.org/a/b/-/blob/main/src/x.swift#L10-12") == .file("a/b", ref: "main", path: "src/x.swift", line: 10))
        #expect(place("https://git.example.org/a/b/-/merge_requests/12/diffs") == .mergeRequestPart("a/b", 12, .changes))
        #expect(place("https://git.example.org/a/b/-/blame/main/src/x.swift") == .blame("a/b", ref: "main", path: "src/x.swift"))
        #expect(place("https://git.example.org/a/b/-/compare/v1...fix/sky") == .compare("a/b", from: "v1", to: "fix/sky"))
        #expect(place("https://git.example.org/a/b/-/tags") == .tags("a/b"))
        #expect(place("https://git.example.org/a/b") == .project("a/b"))
        #expect(place("https://git.example.org/someone") == .owner("someone"))
        #expect(place("https://git.example.org/groups/a/b") == .group("a/b"))
        #expect(place("https://git.example.org/a/b/-/settings/ci_cd#js-cicd-variables-settings") == .manage(.project("a/b"), .variables))
        #expect(place("https://git.example.org/a/b/-/releases/v1.0") == .release("a/b", "v1.0"))
        #expect(place("https://git.example.org/a/b/-/releases/app%2F1.0") == .release("a/b", "app/1.0"))
        #expect(place("https://git.example.org/a/b/-/releases/v1.0/downloads/sky.zip") == nil)
        #expect(place("https://git.example.org/a/b/-/environments/12") == .environment("a/b", 12))
        #expect(place("https://git.example.org/a/b/-/packages") == .packages(.project("a/b")))
        #expect(place("https://git.example.org/a/b/-/packages/7") == .package("a/b", 7))
        #expect(place("https://git.example.org/groups/a/-/container_registries") == .images(.group("a")))
        #expect(place("https://git.example.org/a/b/-/container_registry/3") == .image("a/b", 3))
        #expect(place("https://git.example.org/a/b/edit#js-shared-permissions") == .manage(.project("a/b"), .features))
        #expect(place("https://git.example.org/groups/a/-/edit") == .manage(.group("a"), .general))
        #expect(place("https://git.example.org/a/b/-/settings/ci_cd#js-pipeline-triggers") == .manage(.project("a/b"), .triggers))
        #expect(place("https://git.example.org/a/b/-/settings/repository#js-protected-tags-settings") == .manage(.project("a/b"), .tags))
        // the page of images is the one that has no dash
        #expect(place("https://git.example.org/a/b/container_registry") == .images(.project("a/b")))
        #expect(place("https://git.example.org/a/b/container_registry/3") == .image("a/b", 3))
        #expect(place("https://git.example.org/a/container_registry") == .project("a/container_registry"))
        #expect(place("https://git.example.org/a/b/-/project_members") == .members(.project("a/b")))
        #expect(place("https://git.example.org/groups/a/-/group_members") == .members(.group("a")))
        #expect(place("https://git.example.org/a/b/-/hooks/4/edit") == .hook(.project("a/b"), 4))
        #expect(place("https://git.example.org/groups/a/-/runners/4") == .runner(.group("a"), 4))
        #expect(place("https://git.example.org/a/b/-/pipeline_schedules") == .manage(.project("a/b"), .schedules))
        #expect(place("https://git.example.org/a/b/-/boards/4") == .board(.project("a/b"), 4))
        #expect(place("https://git.example.org/groups/a/b/-/boards") == .board(.group("a/b"), nil))
        #expect(place("https://git.example.org/groups/a/-/milestones/2") == .milestone(.group("a"), 2))
        #expect(place("https://git.example.org/a/b/-/milestones") == .milestones(.project("a/b")))
        #expect(place("https://git.example.org/a/b/-/wikis/guide/how%20to") == .wiki(.project("a/b"), "guide/how to"))
        #expect(place("https://git.example.org/a/b/-/wikis/pages") == .wiki(.project("a/b"), nil))
        #expect(place("https://git.example.org/groups/a/-/epics/9#note_1") == .epic("a", 9))
        #expect(place("https://git.example.org/groups/a/-/work_items/9") == .epic("a", 9))
        #expect(place("https://git.example.org/groups/a/-/issues") == .groupIssues("a"))
        #expect(place("https://git.example.org/groups/a/-/merge_requests") == .groupMergeRequests("a"))
        #expect(place("https://git.example.org/-/snippets/3") == .snippet(nil, 3))
        #expect(place("https://git.example.org/a/b/-/snippets/3") == .snippet("a/b", 3))
        #expect(place("https://git.example.org/dashboard/snippets") == nil && place("https://git.example.org/-/snippets") == .snippets(nil))
        #expect(place("https://git.example.org/groups/a/-/settings") == .manage(.group("a"), nil))
        #expect(place("https://git.example.org/a/b/-/security/dashboard") == .vulnerabilities(.project("a/b")))
        #expect(place("https://git.example.org/groups/a/-/security/vulnerabilities") == .vulnerabilities(.group("a")))
        #expect(place("https://git.example.org/a/b/-/security/vulnerabilities/12") == .vulnerability("a/b", 12))
        #expect(place("https://git.example.org/a/b/-/dependencies") == .dependencies(.project("a/b")))
        #expect(place("https://git.example.org/a/b/-/pipelines/charts") == .analytics(.project("a/b")))
        #expect(place("https://git.example.org/a/b/-/pipelines/7/test_report") == .tests("a/b", 7) && place("https://git.example.org/a/b/-/pipelines/7") == .pipeline("a/b", 7))
        #expect(place("https://git.example.org/a/b/-/graphs/main/charts") == .analytics(.project("a/b")))
        #expect(place("https://git.example.org/groups/a/-/analytics/value_stream_analytics") == .analytics(.group("a")))
        #expect(place("https://git.example.org/admin") == .admin(nil))
        #expect(place("https://git.example.org/admin/users") == .admin(.users))
        #expect(place("https://git.example.org/admin/users/nora") == .account("nora"))
        #expect(place("https://git.example.org/admin/runners/4") == .runner(.instance, 4))
        #expect(place("https://git.example.org/admin/hooks") == .manage(.instance, .hooks))
        #expect(place("https://git.example.org/admin/broadcast_messages") == .admin(.announcements))
        #expect(place("https://git.example.org/admin/application_settings/general") == .admin(.settings))
        #expect(place("https://git.example.org/help") == nil)
        #expect(place("https://elsewhere.org/a/b/-/issues/7") == nil)
    }

    @Test func completesAnAddress() {
        #expect("hoshi.example/look".asAddress == "https://hoshi.example/look")
        #expect(" http://localhost:3000/hook ".asAddress == "http://localhost:3000/hook")
        #expect("https://hoshi.example?a=1".asAddress == "https://hoshi.example?a=1")
        for no in ["", " ", "https:", "https:/", "https://", "two words", "/look"] { #expect(no.asAddress == nil, "\(no)") }
    }

    @Test func knowsAnInstanceUnderAPath() {
        let under = Instance(url: URL(string: "https://example.org/git")!)
        #expect(Place(url: URL(string: "https://example.org/git/a/b/-/jobs/5")!, on: under) == .job("a/b", 5))
        #expect(Place(url: URL(string: "https://example.org/a/b/-/jobs/5")!, on: under) == nil)
    }

    @Test func offersOtherReadingsOfABranchWithSlashes() {
        #expect(place("https://git.example.org/a/b/-/blob/feat/x/src/m.swift")?.otherReadings
            == [.file("a/b", ref: "feat/x", path: "src/m.swift", line: nil), .file("a/b", ref: "feat/x/src", path: "m.swift", line: nil)])
        #expect(place("https://git.example.org/a/b/-/tree/feat/x")?.otherReadings == [.tree("a/b", ref: "feat/x", path: "")])
    }

    @Test func readsLabelsEitherWay() throws {
        let labels = try GitLab.read([Label].self, from: Data(##"["bug", {"id": 1, "name": "ui", "color": "#ff0000", "text_color": "#fff"}]"##.utf8))
        #expect(labels.map(\.name) == ["bug", "ui"] && labels[1].color == "#ff0000" && labels[1].textColor == "#fff")
    }
}

/// Against a real server, only reading. `PONPOKO_URL` and `PONPOKO_TOKEN` turn it on; prints numbers, never names.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["PONPOKO_TOKEN"] != nil)) struct RealServerTests {
    let gitlab = GitLab(Instance(url: URL(string: ProcessInfo.processInfo.environment["PONPOKO_URL"] ?? "https://gitlab.com")!),
                        credential: .token(ProcessInfo.processInfo.environment["PONPOKO_TOKEN"] ?? ""))

    @Test func composedQueries() async throws {
        let r = try await gitlab.reviews()
        print("reviews", r.toReview.count, r.assigned.count, r.created.count)
        let pulses = try await gitlab.pulses()
        print("pulses", pulses.count)
        var stages = 0, jobs = 0
        for p in pulses.prefix(4) {
            let f = try await gitlab.flow(p.project, pipeline: p.pipeline.id)
            stages += f.stages.count
            jobs += f.stages.map(\.jobs.count).reduce(0, +)
        }
        print("stages", stages, "jobs", jobs)
        if let p = pulses.first { print("mrs", try await gitlab.mergeRequests(in: p.project, state: "all").items.count) }
    }

    @Test func everyKindOfRead() async throws {
        let me = try await gitlab.get(Calls.me)
        let server = try await Server.ask(gitlab)
        print("version", server.version, server.enterprise, server.scopes?.count ?? -1)
        let todos = try await gitlab.page(Calls.todos(done: true)); print("todos", todos.items.count)
        let events = try await gitlab.page(Calls.events(of: me.id)); print("events", events.items.count)
        let projects = try await gitlab.page(Calls.projects(.mine)); print("projects", projects.items.count)
        for g in try await gitlab.page(Calls.groups()).items.prefix(3) { try await read(g) }
        _ = try await gitlab.page(Calls.issues(.all, IssueFilter()))
        let found: [Project] = try await gitlab.page(Calls.search("a", scope: "projects")).items; print("found", found.count)
        try await withThrowingTaskGroup(of: Void.self) { group in
            for p in projects.items.prefix(3) { group.addTask { try await read(p) } }
            try await group.waitForAll()
        }
    }

    func read(_ g: GitLabAPI.Group) async throws {
        let space = Space.group(g.fullPath)
        let boards = try await gitlab.boards(in: space, path: g.fullPath)
        if let b = boards.first { for c in try await gitlab.board(in: space, path: g.fullPath, b.id).columns { _ = try await gitlab.cards(in: space, path: g.fullPath, b.id, column: c.id, IssueFilter()) } }
        let stones = try await gitlab.milestones(in: space, path: g.fullPath, state: nil).items, issues = try await gitlab.page(Calls.issues(in: space, IssueFilter(state: "all"))).items
        _ = try await gitlab.page(Calls.labels(in: space))
        _ = try await gitlab.page(Calls.members(in: space))
        let mrs = try await gitlab.mergeRequests(group: g.fullPath, state: "all").items
        print("group", boards.count, stones.count, issues.count, mrs.count)
    }

    func read(_ p: Project) async throws {
            let id = ProjectID(path: p.pathWithNamespace)
            guard p.emptyRepo != true, let branch = p.defaultBranch else { return }
            let tree = try await gitlab.all(Calls.tree(id, path: "", ref: nil))
            if let f = tree.first(where: { !$0.isFolder }) { #expect(try await gitlab.get(Calls.file(id, f.path, ref: branch)).data != nil) }
            let commits = try await gitlab.page(Calls.commits(id, ref: branch)).items
            if let c = commits.first { _ = try await gitlab.get(Calls.commit(id, c.id)); _ = try await gitlab.all(Calls.diff(id, commit: c.id)) }
            _ = try await gitlab.page(Calls.branches(id))
            let mrs = try await gitlab.page(Calls.mergeRequests(in: id, state: "all")).items
            print("tree", tree.count, "commits", commits.count, "mrs", mrs.count)
            if let m = mrs.first {
                _ = try await gitlab.get(Calls.mergeRequest(id, m.iid))
                _ = try await gitlab.changes(id, m.iid)
                _ = try await gitlab.all(Calls.discussions(.mergeRequest(id, m.iid)))
                _ = try await gitlab.get(Calls.approvals(id, m.iid))
                _ = try await gitlab.all(Calls.drafts(id, m.iid))
                _ = try await gitlab.page(Calls.pipelines(id, mr: m.iid))
                _ = try await gitlab.page(Calls.commits(id, mr: m.iid))
            }
            if let run = try await gitlab.page(Calls.pipelines(id)).items.first, let job = try await gitlab.all(Calls.jobs(id, pipeline: run.id)).first {
                _ = try await gitlab.get(Calls.job(id, job.id))
                let (log, _) = try await gitlab.text(Calls.log(id, job: job.id))
                print("log", log.utf8.count)
            }
    }
}

/// What nobody has to sign in for on gitlab.com: the only place with epics to look at. `PONPOKO_PUBLIC` turns it on.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["PONPOKO_PUBLIC"] != nil)) struct PublicServerTests {
    let gitlab = GitLab(Instance(url: URL(string: "https://gitlab.com")!), credential: nil)

    @Test func epics() async throws {
        let list = try await gitlab.page(Calls.epics("gitlab-org"), 1, size: 20).items
        #expect(list.count == 20 && list.contains { $0.labels?.isEmpty == false } && list.allSatisfy { $0.group?.hasPrefix("gitlab-org") == true })
        let one = try await gitlab.get(Calls.epic(#require(list[0].group), list[0].iid))
        #expect(one.id == list[0].id)
        _ = try await gitlab.cheers(#require(one.group), .epic(#require(one.group), id: one.id, iid: one.iid))
    }

    @Test func planning() async throws {
        let space = Space.group("gitlab-org"), path = "gitlab-org"
        let board = try await gitlab.board(in: space, path: path, #require(gitlab.boards(in: space, path: path).first).id)
        #expect(board.columns.count > 1)
        _ = try await gitlab.cards(in: space, path: path, board.id, column: board.columns[1].id, IssueFilter())
        #expect(try await gitlab.milestones(in: space, path: path, state: "active").items.contains { ($0.all ?? 0) > 0 })
        #expect(try await gitlab.page(Calls.issues(in: space, IssueFilter()), 1, size: 5).items.count == 5)
        #expect(try await gitlab.mergeRequests(group: path, state: "opened").items.count > 5)
        let runner = Space.project("gitlab-org/gitlab-runner")
        #expect(try await !gitlab.milestones(in: runner, path: "gitlab-org/gitlab-runner", state: nil).items.isEmpty)
        let issue = try await #require(gitlab.page(Calls.issues(in: runner, IssueFilter()), 1, size: 1).items.first)
        _ = try await gitlab.family("gitlab-org/gitlab-runner", issue.iid)
    }

    /// What only a paid GitLab has.
    @Test func statusesIterationsAndValueStreams() async throws {
        let space = Space.project("gitlab-org/gitlab"), path = "gitlab-org/gitlab"
        let turn = try #require(await gitlab.iterations(in: space, path: path, state: "opened").items.first { $0.state == "current" })
        #expect(try await gitlab.iteration(in: space, path: path, turn.id) == turn)
        #expect(try await gitlab.iterations(in: .group("gitlab-org"), path: "gitlab-org", state: "closed", search: "Pipeline").items.isEmpty == false)
        var filter = IssueFilter()
        filter.iteration = .current
        let issue = try #require(await gitlab.page(Calls.issues(in: space, filter), 1, size: 1).items.first)
        let standing = try await gitlab.standing(path, issue.iid)
        #expect(standing.status != nil && standing.statuses.count > 3 && standing.iterates && standing.iteration?.state == "current")
        let stream = try #require(await gitlab.valueStreams(in: space, path: path).first), stage = try #require(stream.stages.first)
        #expect(stage.tells && !stage.from.contains("<"))
        #expect(try await !gitlab.passed(stage, of: stream, in: space, path: path, .week).items.isEmpty)
    }

    /// What has an address comes back from it as the same place.
    @Test func addresses() {
        let lab = Instance(url: URL(string: "https://git.example.org")!)
        let p = ProjectID(path: "a/b"), project = Space.project(p), group = Space.group("a/c")
        let places: [Place] = [
            .project(p), .owner("mika"), .group("a/c"), .mergeRequest(p, 4), .mergeRequestPart(p, 4, .changes), .mergeRequests(p), .issue(p, 5), .issues(p), .groupIssues("a/c"), .groupMergeRequests("a/c"),
            .board(project, nil), .board(group, 7), .milestones(project), .milestone(group, 2), .iterations(project), .iterations(group), .iteration(project, 88), .iteration(group, 88), .wiki(project, nil), .wiki(group, "guide/one two"), .snippets(nil), .snippets(p), .snippet(nil, 3), .snippet(p, 3), .epics("a/c"), .epic("a/c", 9),
            .pipeline(p, 1), .tests(p, 1), .pipelines(p), .job(p, 2), .commit(p, "abc"), .commits(p, ref: nil), .commits(p, ref: "feature/one"), .branches(p), .tags(p), .compare(p, from: nil, to: nil), .compare(p, from: "main", to: "x/y"),
            .blame(p, ref: "main", path: "a b/c#.swift"), .tree(p, ref: "main", path: ""), .tree(p, ref: "main", path: "Sources"), .file(p, ref: "main", path: "Sources/Имя.swift", line: 12), .releases(p), .release(p, "v1.0"), .environments(p), .environment(p, 1),
            .packages(project), .package(p, 1), .images(project), .images(group), .image(p, 1), .members(project), .members(group), .hook(project, 1), .hook(.instance, 1), .runner(project, 1), .runner(.instance, 1),
            .manage(project, .general), .manage(group, .general), .manage(project, .hooks), .manage(project, .flags), .manage(.instance, .runners),
            .manage(project, .freezes), .manage(project, .environments), .manage(project, .mirrors), .train(p, branch: nil), .train(p, branch: "feature/one"), .desk(p), .faults(p), .fault(p, 7),
            .vulnerabilities(project), .vulnerabilities(group), .vulnerability(p, 1), .dependencies(project), .analytics(project), .analytics(group), .admin(nil), .admin(.users), .admin(.settings), .admin(.audit), .account("mika"),
        ]
        for instance in [lab, try! Instance(typed: "https://example.org/git")] {
            for place in places { #expect(place.address(on: instance).flatMap { Place(url: $0, on: instance) } == place, "\(place)") }
        }
        #expect(Place.issue(ProjectID(12), 5).address(on: lab) == nil)
    }
}
