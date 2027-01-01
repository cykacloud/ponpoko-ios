import Demo
import Foundation
import Testing
@testable import GitLabAPI

/// The demo answers as a GitLab does, so the whole client is exercised on it.
@Suite struct DemoTests {
    let gitlab = GitLab(Demo.instance, credential: nil, transport: Demo(delay: .zero))
    let sky: ProjectID = "hoshi/planetarium"

    @Test func answersEveryRead() async throws {
        #expect(try await gitlab.get(Calls.me).username == "sora")
        #expect(try await gitlab.page(Calls.todos()).items.count == 7)
        let reviews = try await gitlab.reviews()
        #expect(reviews.toReview.map(\.iid) == [214, 76, 211] && reviews.created.count == 3)
        #expect(try await gitlab.pulses().first?.project == "hoshi/ephemeris")
        #expect(try await gitlab.flow("hoshi/planetarium", pipeline: 9215).stages.map(\.status) == ["success", "failed", "skipped"])
        #expect(try await gitlab.mergeRequests(in: "hoshi/planetarium", state: "merged").items.count == 1)
        #expect(try await gitlab.get(Calls.mergeRequest(sky, 214)).labels?.count == 3)
        #expect(try await gitlab.all(Calls.diffs(sky, 214)).count == 5)
        #expect(try await gitlab.all(Calls.discussions(.mergeRequest(sky, 214))).filter(\.resolvable).count == 3)
        #expect(try await gitlab.get(Calls.issue(sky, 31)).first?.title.contains("satellites") == true)
        #expect(try await gitlab.page(Calls.issues(.assigned, IssueFilter())).items.count == 3)
        #expect(try await gitlab.all(Calls.tree(sky, path: "Sources/Sky", ref: "main")).map(\.name) == ["SkyRenderer.swift"])
        #expect(try await gitlab.get(Calls.file(sky, "README.md", ref: "main")).data != nil)
        #expect(try await gitlab.text(Calls.log(sky, job: 612)).0.contains("Job failed"))
        #expect(try await gitlab.get(Calls.commit(sky, "9b7e51d0")).stats?.additions == 52)
        #expect(try await gitlab.page(Calls.events(of: 1)).items.count == 12)
        let code: [FoundCode] = try await gitlab.page(Calls.search("metal", scope: "blobs")).items
        #expect(!code.isEmpty)
    }

    /// Every list of what a project gives out and is set up with, and a change to each.
    @Test func givesOutAndIsSetUp() async throws {
        let space = Space.project(sky)
        #expect(try await gitlab.page(Calls.releases(sky)).items.first?.assets?.links?.count == 2)
        #expect(try await gitlab.environments(sky.raw).items.first { $0.name == "production" }?.lastDeployment?.ref == "v3.1.2")
        #expect(try await gitlab.get(Calls.environment(sky, 32)).lastDeployment?.iid == 52)
        #expect(try await gitlab.page(Calls.deployments(sky, environment: "production")).items.map(\.iid) == [48, 41, 39, 33])
        #expect(try await gitlab.all(Calls.files(sky, package: 61)).count == 2)
        #expect(try await gitlab.get(Calls.tag(sky, images: 1, "latest")).totalSize == 84_120_330)
        #expect(try await gitlab.members(in: space, path: sky.raw).items.map(\.level) == [50, 40, 40, 30, 20])
        #expect(try await gitlab.level(in: space, path: sky.raw) == 50)
        #expect(try await gitlab.terraform(sky.raw).map(\.serial) == [41, 118])
        #expect(try await gitlab.get(Calls.settings(space)).text("merge_method") == "merge")
        #expect(try await gitlab.page(Calls.variables(in: .group("hoshi"))).items.count == 1)
        _ = try await gitlab.get(Calls.createVariable(in: space, ["key": "NEW", "value": "1", "environment_scope": "*", "masked_and_hidden": true]))
        #expect(try await gitlab.page(Calls.variables(in: space)).items.first?.value == nil)
        let flag = try await gitlab.get(Calls.update(sky, flag: "satellites", ["active": true]))
        #expect(flag.active && flag.strategies?.first?.kind == .people)
        #expect(try await gitlab.get(Calls.update(space, settings: ["merge_method": "ff"])).text("merge_method") == "ff")
        #expect(try await gitlab.get(Calls.runner(11)).tagList == ["macos", "xcode"])
        for page in [try await gitlab.page(Calls.hooks(in: space)).items.count, try await gitlab.page(Calls.schedules(sky)).items.count, try await gitlab.page(Calls.triggers(sky)).items.count, try await gitlab.page(Calls.protectedBranches(sky)).items.count,
                     try await gitlab.page(Calls.deployKeys(sky)).items.count, try await gitlab.page(Calls.askers(in: space)).items.count, try await gitlab.page(Calls.invitations(in: space)).items.count, try await gitlab.page(Calls.accessTokens(in: space)).items.count] { #expect(page > 0) }
    }

    @Test func remembersAReview() async throws {
        let on = Calls.Subject.mergeRequest(sky, 214)
        let before = try await gitlab.all(Calls.discussions(on)).count
        _ = try await gitlab.get(Calls.draft(sky, 214, "one more thing", at: nil, replyTo: nil))
        #expect(try await gitlab.all(Calls.drafts(sky, 214)).count == 1)
        try await _ = gitlab.run(Calls.sendDrafts(sky, 214))
        #expect(try await gitlab.all(Calls.drafts(sky, 214)).isEmpty)
        #expect(try await gitlab.all(Calls.discussions(on)).count == before + 1)
        try await _ = gitlab.run(Calls.approve(sky, 214, sha: nil))
        #expect(try await gitlab.get(Calls.approvals(sky, 214)).userHasApproved == true)
        try await _ = gitlab.run(Calls.merge(sky, 214, sha: "x", squash: true, removeBranch: true, whenPipelineSucceeds: false))
        #expect(try await gitlab.get(Calls.mergeRequest(sky, 214)).state == "merged")
    }

    @Test func takesACommitAndShowsIt() async throws {
        let before = try await gitlab.page(Calls.commits(sky, ref: "main")).items.count
        let commit = try await gitlab.get(Calls.commit(sky, on: "moon", from: "main", "add the moon", [
            .create("Sources/Moon/Moon.swift", text: "struct Moon {}\n"), .delete("LICENSE"), .move(from: "Makefile", to: "tools/Makefile"), .update("CHANGELOG.md", text: "# 3.2\n", seen: "4f1c"),
        ]))
        #expect(commit.title == "add the moon")
        #expect(try await gitlab.page(Calls.commits(sky, ref: "moon")).items.count == before + 1)
        #expect(try await gitlab.all(Calls.tree(sky, path: "", ref: "moon")).map(\.name) == [".gitlab-ci.yml", "CHANGELOG.md", "README.md", "Sources", "Tests", "data", "docs", "notebooks", "tools"])
        let file = try await gitlab.get(Calls.file(sky, "Sources/Moon/Moon.swift", ref: "moon"))
        #expect(file.data == Data("struct Moon {}\n".utf8) && file.lastCommitId == commit.id)
        #expect(try await gitlab.get(Calls.branch(sky, "moon")).commit?.id == commit.id)
        let mr = try await gitlab.get(Calls.createMergeRequest(sky, from: "moon", to: "main", title: "Add the moon"))
        #expect(try await gitlab.get(Calls.mergeRequest(sky, mr.iid)).title == "Add the moon")
    }

    @Test func hasARepositoryToLookAt() async throws {
        #expect(try await gitlab.page(Calls.tags(sky)).items.count == 3)
        #expect(try await gitlab.get(Calls.compare(sky, from: "main", to: "sky-tiles")).diffs.count == 5)
        #expect(try await gitlab.get(Calls.blame(sky, "README.md", ref: "main")).count > 2)
        #expect(try await gitlab.get(Calls.lint(sky, "a: 1")).valid == false)
        let cheers = try await gitlab.cheers("hoshi/planetarium", .mergeRequest(sky, 214))
        #expect(cheers.own.map(\.people.count) == [2, 1] && !cheers.notes.isEmpty)
        try await gitlab.cheer(cheers.subject, "rocket")
        #expect(try await gitlab.cheers("hoshi/planetarium", .mergeRequest(sky, 214)).own.first?.people == ["ines", "juno", "sora"])
        try await gitlab.cheer(cheers.subject, "rocket")
        #expect(try await gitlab.cheers("hoshi/planetarium", .mergeRequest(sky, 214)) == cheers)
        #expect(try await gitlab.cheers("hoshi/planetarium", .issue(sky, 31)).own.count == 2)
        let conflicts = try await gitlab.conflicts("hoshi/website", 41)
        #expect(conflicts.status == "has_conflicts" && conflicts.files.map { $0.places?.count } == [2, 1])
        try await gitlab.resolve("hoshi/website", 41, conflicts.files.map { f in (f, .sides(f.places!.map { ($0.id, true) })) }, message: nil)
        #expect(try await gitlab.conflicts("hoshi/website", 41).files.isEmpty)
    }

    @Test func givesWhatATextNeeds() async throws {
        #expect(try await gitlab.emoji(of: "hoshi").keys.sorted() == ["comet-go", "telescope-sky"])
        #expect(try await gitlab.emoji(of: "sora").isEmpty)
        #expect(try await gitlab.get(Calls.rendered("```plantuml\nA -> B\n```", in: "hoshi/planetarium")).html.contains("data-src=\"https://gitlab.example/demo/sequence.svg\""))
    }

    @Test func givesFilesAsTheyAre() async throws {
        func raw(_ path: String, _ ref: String) async throws -> Data { try await gitlab.bytes(#require(URL(string: "https://gitlab.example/api/v4/projects/hoshi%2Fplanetarium/repository/files/\(path)/raw?ref=\(ref)"))) }
        #expect(try await raw("docs%2Ftour.webp", "main").starts(with: Data("RIFF".utf8)))
        let new = try await raw("docs%2Fcover.webp", "main")
        let root = try await gitlab.get(Calls.root(sky, of: "main", and: "sky-tiles")).id
        let old = try await raw("docs%2Fcover.webp", root)
        #expect(old != new)
        let request = try gitlab.request(Calls.root(sky, of: "a", and: "b/c"))
        #expect(request.url?.query(percentEncoded: false) == "refs[]=a&refs[]=b/c")
    }

    @Test func narrowsAListOfIssues() async throws {
        let here = Space.project(sky)
        var filter = IssueFilter()
        filter.labels = ["type::feature", "next"]
        #expect(try await gitlab.page(Calls.issues(in: here, filter)).items.map(\.iid) == [96, 98])
        filter.milestone = "3.2 Tiles"
        #expect(filter.count == 3)
        #expect(try await gitlab.page(Calls.issues(in: .group("hoshi"), filter)).items.map(\.iid) == [96])
        filter = IssueFilter(state: "all")
        filter.assignee = .nobody
        #expect(try await gitlab.page(Calls.issues(in: here, filter)).items.allSatisfy { $0.assignees?.isEmpty != false })
        filter = IssueFilter()
        filter.order = .due
        #expect(try await gitlab.page(Calls.issues(in: here, filter)).items.prefix(3).map(\.iid) == [92, 31, 98])
    }

    @Test func keepsEverythingAroundAnIssue() async throws {
        let one = try await gitlab.get(Calls.createIssue(sky, title: "Eclipses", description: "", ["labels": "next", "assignee_ids": [1], "milestone_id": 2, "due_date": "2027-08-02"]))
        #expect(one.labels?.map(\.name) == ["next"] && one.assignees?.first?.username == "sora" && one.milestone?.title == "3.3 Satellites" && one.dueDate == "2027-08-02")
        try await gitlab.run(Calls.link(sky, issue: one.iid, to: "hoshi/planetarium", 31))
        let links = try await gitlab.get(Calls.links(sky, issue: one.iid))
        #expect(links.map(\.issue.iid) == [31] && links.first?.type == "relates_to")
        try await gitlab.run(Calls.unlink(sky, issue: one.iid, links[0].linkId))
        #expect(try await gitlab.get(Calls.links(sky, issue: one.iid)).isEmpty)
        #expect(try await gitlab.get(Calls.spend(sky, issue: one.iid, "1h 30m")).humanTotalTimeSpent == "1h 30m")
        #expect(try await gitlab.get(Calls.estimate(sky, issue: one.iid, "2d")).timeEstimate == 57600)
        #expect(try await gitlab.get(Calls.issue(sky, one.iid)).first?.timeStats?.totalTimeSpent == 5400)
        #expect(try await gitlab.get(Calls.mergeRequests(sky, issue: 31)).map(\.iid) == [215])

        var family = try await gitlab.family("hoshi/planetarium", 31)
        #expect(family.children.map(\.open) == [false, true, true] && family.parent == nil)
        try await gitlab.addTask(to: family, in: "hoshi/planetarium", title: "Name the brightest ones")
        try await gitlab.set(family.children[1], open: false)
        family = try await gitlab.family("hoshi/planetarium", 31)
        #expect(family.children.map(\.open) == [false, false, true, true])
        #expect(try await gitlab.family("hoshi/planetarium", 104).parent?.iid == 31)
        try await gitlab.part(family.children[0])
        #expect(try await gitlab.family("hoshi/planetarium", 31).children.count == 3)
        try await gitlab.run(Calls.delete(sky, issue: one.iid))
        #expect(try await gitlab.get(Calls.issue(sky, one.iid)).isEmpty)
    }

    @Test func movesCardsOnABoard() async throws {
        let here = Space.project(sky), path = "hoshi/planetarium"
        let boards = try await gitlab.boards(in: here, path: path)
        #expect(boards.map(\.name) == ["Development", "Bugs"])
        var board = try await gitlab.board(in: here, path: path, boards[0].id)
        #expect(board.columns.map(\.title) == ["Open", "next", "doing", "in review", "Closed"] && board.columns.map(\.own) == [false, true, true, true, false])
        func cards(_ i: Int) async throws -> [GitLabAPI.Issue] { try await gitlab.cards(in: here, path: path, board.id, column: board.columns[i].id, IssueFilter()).cards.items }
        let doing = try await cards(2), next = try await cards(1)
        #expect(doing.map(\.iid) == [31, 97] && next.count == 3 && doing.count == board.columns[2].count)
        try await gitlab.move(next[0], project: path, on: board.id, from: board.columns[1], to: board.columns[2], over: doing[0], under: doing[1])
        #expect(try await cards(2).map(\.iid) == [31, next[0].iid, 97])
        try await gitlab.move(doing[1], project: path, on: board.id, from: board.columns[2], to: board.columns[4])
        #expect(try await gitlab.get(Calls.issue(sky, 97)).first?.state == "closed")
        try await gitlab.addColumn(to: board.id, label: gitlab.all(Calls.labels(sky)).first { $0.name == "accessibility" }!, in: here)
        board = try await gitlab.board(in: here, path: path, board.id)
        #expect(board.columns.map(\.title) == ["Open", "next", "doing", "in review", "accessibility", "Closed"])
        try await gitlab.move(column: board.columns[4].id, to: 0)
        #expect(try await gitlab.board(in: here, path: path, board.id).columns[1].title == "accessibility")
        try await gitlab.delete(column: board.columns[4].id)
        let new = try await gitlab.createBoard(in: here, path: path, name: "Later")
        try await gitlab.rename(board: new, "Someday")
        #expect(try await gitlab.boards(in: here, path: path).last?.name == "Someday")
        try await gitlab.delete(board: new)
        #expect(try await gitlab.boards(in: here, path: path).count == 2)
    }

    @Test func hasMilestonesWikisAndSnippets() async throws {
        let here = Space.project(sky)
        let stones = try await gitlab.milestones(in: here, path: "hoshi/planetarium", state: "active").items
        #expect(stones.map(\.title) == ["3.2 Tiles", "3.3 Satellites", "Winter sky"] && stones[0].all == 5 && stones[0].closed == 2)
        #expect(stones[0].webUrl == "https://gitlab.example/hoshi/planetarium/-/milestones/4")
        #expect(try await gitlab.get(Calls.milestone(in: here, 4)).first?.description?.contains("tiles") == true)
        let made = try await gitlab.get(Calls.createMilestone(in: here, ["title": "4.0", "due_date": "2027-06-01"]))
        _ = try await gitlab.get(Calls.update(in: here, milestone: made.id, ["state_event": "close"]))
        #expect(try await gitlab.page(Calls.milestones(in: here, state: "closed")).items.map(\.title) == ["4.0", "3.1 Moon"])

        #expect(try await gitlab.get(Calls.wiki(here)).map(\.slug) == ["catalog", "guide/observing", "guide/translating", "home", "triage"])
        #expect(try await gitlab.get(Calls.wiki(here, "guide/observing")).content?.contains("North Star") == true)
        let page = try await gitlab.get(Calls.createWiki(here, title: "guide/red light", "Easy on the eyes"))
        #expect(page.slug == "guide/red-light" && page.title == "red light" && page.folder == "guide")
        try await gitlab.run(Calls.delete(here, wiki: page.slug))

        let mine = try await gitlab.page(Calls.snippets(nil)).items
        #expect(mine.map(\.parts.count) == [1, 2])
        #expect(try await gitlab.text(Calls.text(nil, snippet: mine[1].id, mine[1].parts[1])).0.hasPrefix("curl"))
        let new = try await gitlab.get(Calls.createSnippet(sky, title: "a", description: "", visibility: "private", [("a.txt", "1"), ("b.txt", "2")]))
        let changed = try await gitlab.get(Calls.update(sky, snippet: new.id, title: "b", description: "", visibility: "public", [.move(from: "a.txt", to: "c.txt", "3"), .delete("b.txt")]))
        #expect(changed.title == "b" && changed.parts.map(\.path) == ["c.txt"])
        #expect(try await gitlab.text(Calls.text(sky, snippet: new.id, changed.parts[0])).0 == "3")
    }

    @Test func hasEpics() async throws {
        #expect(try await gitlab.page(Calls.epics("hoshi")).items.map(\.iid) == [3, 4, 6, 5])
        #expect(try await gitlab.get(Calls.epics("hoshi", in: 4)).map(\.title) == ["Comets"])
        #expect(try await gitlab.get(Calls.issues("hoshi", in: 4)).count == 3)
        let on = Calls.Subject.epic("hoshi", id: 404, iid: 4)
        #expect(try await gitlab.all(Calls.discussions(on)).count == 1)
        #expect(try await gitlab.cheers("hoshi", on).own.count == 2)
        try await gitlab.run(Calls.update("hoshi", epic: 4, ["due_date_fixed": "2027-09-01", "due_date_is_fixed": true]))
        #expect(try await gitlab.get(Calls.epic("hoshi", 4)).dueDate == "2027-09-01")
    }

    /// A new project, a new group and a copy are found where they were put.
    @Test func makesProjectsAndGroups() async throws {
        let homes = try await gitlab.page(Calls.namespaces()).items
        let hoshi = try #require(homes.first { $0.fullPath == "hoshi" })
        #expect(homes.first?.kind == "user")
        let one = try await gitlab.get(Calls.createProject(["name": "Night log", "path": "night-log", "namespace_id": .int(hoshi.id), "visibility": "internal"]))
        #expect(one.pathWithNamespace == "hoshi/night-log" && one.visibility == "internal")
        #expect(try await gitlab.get(Calls.project("hoshi/night-log")).id == one.id)
        #expect(try await gitlab.get(Calls.createGroup(["name": "Lenses", "path": "lenses", "parent_id": .int(hoshi.id)])).fullPath == "hoshi/lenses")
        let copy = try await gitlab.get(Calls.fork(sky, ["name": "My sky", "path": "my-sky", "namespace_path": "sora"]))
        #expect(copy.pathWithNamespace == "sora/my-sky" && copy.id != one.id)
        #expect(try await gitlab.get(Calls.repository(2)).id == 2)
    }

    @Test func tellsAnIncident() async throws {
        let home: ProjectID = "hoshi/ephemeris"
        let one = try #require(try await gitlab.get(Calls.issue(home, 13)).first)
        #expect(one.issueType == "incident" && one.severity == "HIGH")
        let story = try await gitlab.happenings(home.raw, issue: one.id)
        #expect(story.count == 4 && story.map(\.occurredAt) == story.map(\.occurredAt).sorted() && story.first?.editable == false)
        try await gitlab.add(happening: "All fresh", at: .now, toIssue: one.id)
        let mine = try #require(try await gitlab.happenings(home.raw, issue: one.id).last)
        #expect(mine.note == "All fresh" && mine.editable)
        try await gitlab.delete(happening: mine.id)
        #expect(try await gitlab.happenings(home.raw, issue: one.id).count == 4)
        try await gitlab.set(.low, project: home.raw, issue: 13)
        #expect(try await gitlab.get(Calls.issue(home, 13)).first?.severity == "LOW")
    }
}

/// What came with 0.6: most servers haven't got some of it, so the demo is where it is seen whole.
extension DemoTests {
    @Test func findsWeaknesses() async throws {
        let group = Space.group("hoshi"), api = Space.project("hoshi/ephemeris")
        let counts = try #require(try await gitlab.severities(in: group, path: "hoshi"))
        #expect(counts[.critical] == 1 && counts[.high] == 2 && counts.grave == 3 && counts.all == 6)
        let all = try await gitlab.vulnerabilities(in: group, path: "hoshi", VulnerabilityFilter()).items
        #expect(all.first?.severity == .critical && all.first?.location?.words == "src/orbits/search.rs:42" && all.first?.number == 71)
        var filter = VulnerabilityFilter()
        filter.severities = [.high]
        filter.kinds = ["DEPENDENCY_SCANNING"]
        #expect(filter.count == 2)
        let one = try #require(try await gitlab.vulnerabilities(in: api, path: "hoshi/ephemeris", filter).items.first)
        #expect(one.location?.package == "ring-tls 0.21.4")
        try await gitlab.set(.dismissed, of: one.id, because: .risk, "Only inside the dome")
        let after = try await gitlab.vulnerability(one.number)
        #expect(after.state == .dismissed && after.reason == .risk && after.comment == "Only inside the dome" && after.scanner == "Trivy" && after.blob != nil)
        #expect(try await gitlab.vulnerability(75).issues.map(\.iid) == ["12"])
        #expect(try await gitlab.findings("hoshi/ephemeris", pipeline: 902)?.items.count == 2)
        let parts = try await gitlab.page(Calls.components("hoshi/ephemeris")).items
        #expect(parts.count == 4 && parts.first?.worst == .high)
    }

    @Test func countsAWhile() async throws {
        for period in Insight.Period.allCases {
            let i = try await gitlab.insight(in: .project(sky), path: sky.raw, period)
            let p = try #require(i.pipelines)
            #expect(p.bars.count == [.week: 7, .month: 30, .year: 12][period] && p.exact && p.all > 0 && (0.5...1).contains(p.rate ?? 0) && p.usual == 412)
            #expect(i.merged.growth! > 0 && i.waiting != nil && i.deployed?.now == 19 && i.dora.map(\.measure) == Insight.Dora.Measure.allCases && i.dora[0].points.count == p.bars.count)
            #expect(i.steps.first?.name == "test: iPhone" && abs((i.steps.first?.failures ?? 0) - 0.114) < 0.001)
        }
        #expect(try await gitlab.insight(in: .group("hoshi"), path: "hoshi", .month).steps.isEmpty)
        #expect(try await gitlab.page(Calls.contributors(sky)).items.first?.commits == 412)
        #expect(try await gitlab.get(Calls.languages(sky))["Swift"] == 84.6)
    }

    @Test func isRunByItsAdministrator() async throws {
        #expect(try await gitlab.get(Calls.me).isAdmin == true)
        #expect(try await gitlab.get(Calls.counts).projects == 2310)
        #expect(try await gitlab.get(Calls.workshop).latency == 1.4)
        #expect(try await gitlab.get(Calls.license)?.plan == "ultimate")
        try await gitlab.run(Calls.resume(migration: "117"))
        #expect(try await gitlab.page(Calls.migrations).items.map(\.status) == ["active", "active", "finished"])
        let waiting = try await gitlab.page(Calls.residents(.waiting)).items.filter { $0.standing == .waiting }
        #expect(waiting.map(\.username) == ["pavel", "noor"])
        try await gitlab.run(Calls.take(.approve, waiting[0].id))
        #expect(try await gitlab.get(Calls.resident(waiting[0].id)).standing == .active)
        #expect(try await gitlab.page(Calls.residents(.admins)).items.count == 2)
        #expect(try await gitlab.page(Calls.residents(.all, "contractor")).items.first?.external == true)
        #expect(try await gitlab.get(Calls.resident(named: "sora")).first?.email == "sora@hoshi.example")
        #expect(try await gitlab.page(Calls.memberships(1)).items.count == 2)
        #expect(try await gitlab.get(Calls.createUser(["username": "new", "name": "New", "email": "new@hoshi.example"])).standing == .active)
        #expect(try await gitlab.get(Calls.createAnnouncement(["message": "Hello"])).theme == "indigo")
        #expect(try await gitlab.get(Calls.update(appearance: ["title": "Sky"])).text("title") == "Sky")
        #expect(try await gitlab.get(Calls.createClient(name: "Ponpoko", address: "ponpoko://oauth", scopes: ["api"], confidential: false)).callbackUrl == "ponpoko://oauth")
        #expect(try await gitlab.get(Calls.settings(.instance)).on("signup_enabled") == true)
        #expect(try await gitlab.page(Calls.variables(in: .instance)).items.count == 2)
        #expect(try await gitlab.page(Calls.hooks(in: .instance)).items.first?.events == [.push, .repositoryUpdate])
        #expect(try await gitlab.page(Calls.runners(in: .instance)).items.count > 2)
        #expect(try await gitlab.page(Calls.audit).items.count == 3)
        // whoever only looks for a person isn't given addresses and notes
        #expect(try await gitlab.page(Calls.people("sora")).items.count == 1)
    }

    @Test func talksWithDuo() async throws {
        #expect(await gitlab.powers() == (true, true))
        let asked = try await gitlab.ask(duo: "Why?", about: .job(612), threads: true)
        #expect(try await gitlab.answer(duo: asked)?.text.contains("leap second") == true)
        let talk = try #require(asked.talk)
        _ = try await gitlab.ask(duo: "And then?", in: talk, threads: true)
        #expect(try await gitlab.messages(talk: talk).map(\.mine) == [true, false, true, false])
        #expect(try await gitlab.talks().count == 2)
        try await gitlab.forget(talk: talk)
        #expect(try await gitlab.talks().count == 1)
    }
}

/// What a paid GitLab adds, and comments that do something.
extension DemoTests {
    private var home: Space { .project(sky) }

    @Test func plansAnIssue() async throws {
        let path = "hoshi/planetarium"
        var one = try await gitlab.standing(path, 31)
        #expect(one.status?.name == "In progress" && one.status?.kind == .going && one.statuses.map(\.kind) == [.planned, .going, .going, .done, .cancelled])
        #expect(one.iterates && one.iteration?.state == "current" && one.iteration?.title == nil && one.iteration?.cadence?.title == "Sky team")
        try await gitlab.set(one, status: one.statuses[3])
        #expect(try await gitlab.get(Calls.issue(sky, 31)).first?.state == "closed")
        let turns = try await gitlab.iterations(in: home, path: path, state: "opened").items
        #expect(turns.map(\.state) == ["current", "upcoming", "upcoming"])
        try await gitlab.set(one, iteration: turns[1])
        one = try await gitlab.standing(path, 31)
        #expect(one.status?.name == "Done" && one.iteration == turns[1])
        try await gitlab.set(one, iteration: nil)
        #expect(try await gitlab.standing(path, 31).iteration == nil)
        #expect(try await gitlab.iterations(in: .group("hoshi"), path: "hoshi", state: "closed").items.count == 2)
        #expect(try await gitlab.iteration(in: home, path: path, 704) == turns[1])
        var filter = IssueFilter()
        filter.iteration = .one(turns[1])
        #expect(try await gitlab.page(Calls.issues(in: home, filter)).items.map(\.iid).sorted() == [92, 96, 98, 105])
        filter.iteration = .current
        #expect(try await gitlab.page(Calls.issues(in: home, filter)).items.count == 4 && filter.count == 1)
    }

    @Test func measuresAValueStream() async throws {
        let streams = try await gitlab.valueStreams(in: home, path: "hoshi/planetarium")
        #expect(streams.map(\.stages.count) == [6, 2] && streams[0].stages[0].known == "issue" && streams[0].stages[0].from == "Issue created")
        let pace = try await gitlab.pace(of: streams[1], in: home, path: "hoshi/planetarium", .month)
        #expect(pace.map(\.id) == streams[1].stages.map(\.id) && pace[1].usual?.now == 58_300 && pace[1].usual?.before == 91_000)
        let went = try await gitlab.passed(streams[1].stages[1], of: streams[1], in: home, path: "hoshi/planetarium", .year).items
        #expect(went.count == 6 && went[0].merges && went[0].seconds > went[1].seconds)
    }

    @Test func obeysAComment() async throws {
        let on = Calls.Subject.issue(sky, 95), before = try await gitlab.all(Calls.discussions(on)).count
        #expect(try await gitlab.get(Calls.comment(on, "/assign @mika\n/label ~\"priority::high\" ~next\n/close")).words?.isEmpty == false)
        let one = try #require(await gitlab.get(Calls.issue(sky, 95)).first)
        #expect(one.assignees?.map(\.username) == ["sora", "mika"] && one.labels?.count == 3 && one.state == "closed")
        #expect(try await gitlab.all(Calls.discussions(on)).count == before)
        let note = try await gitlab.get(Calls.comment(on, "Back again\n/reopen")).thing
        #expect(note?.body == "Back again")
        #expect(await gitlab.quickActions(on, path: "hoshi/planetarium").contains { $0.name == "close" })
        #expect(await gitlab.quickActions(.epic("hoshi", id: 1, iid: 1), path: "hoshi").contains { $0.name == "label" && $0.takes == .label })
    }
}

/// What is offered while something is being written.
@Suite struct UnfinishedTests {
    let actions = QuickAction.usual(.issue("a/b", 1)) + [QuickAction("status", "\"status\""), QuickAction("iteration", "*iteration:<iteration ID>")]
    private func at(_ text: String) -> Unfinished? { Unfinished(in: text, at: (text as NSString).length, actions: actions) }

    @Test func seesWhatIsBegun() {
        #expect(at("/")?.kind == .command && at("/as")?.word == "as")
        #expect(at("Hello\n/as")?.range == NSRange(location: 6, length: 3))
        #expect(at("ask @so")?.kind == .person && at("ask @so")?.range == NSRange(location: 4, length: 3))
        #expect(at("/assign ")?.kind == .person && at("/assign ")?.range.length == 0 && at("/assign mi")?.word == "mi")
        #expect(at("/assign @sora ") == nil && at("/assign @sora @")?.kind == .person)
        #expect(at("/label ~\"good fi")?.word == "good fi" && at("/label ~\"good fi")?.range == NSRange(location: 7, length: 9))
        #expect(at("/labels ~")?.kind == .label && at("/milestone 3")?.kind == .milestone)
        #expect(at("/status in pro")?.kind == .status && at("/status in pro")?.word == "in pro" && at("/iteration ")?.kind == .iteration)
        #expect(at("see ~bug")?.kind == .label && at("in %3")?.kind == .milestone && at("Привет, @ми")?.range == NSRange(location: 8, length: 3))
    }

    @Test func staysSilent() {
        for text in ["", "plain words", "a/b", "me@example", "about ~", "100%", "/title New", "/close ", "```\n/as", "```\n@so", "`@so", "see `~x"] { #expect(at(text) == nil, "\(text)") }
        #expect(at("```\nx\n```\n@so")?.kind == .person)
        // in the middle of a word
        #expect(Unfinished(in: "@sora", at: 3, actions: actions) == nil)
    }

    @Test func writesNames() {
        #expect(Unfinished.quoted("~", "bug") == "~bug" && Unfinished.quoted("~", "good first issue") == "~\"good first issue\"" && Unfinished.quoted("%", "42") == "%\"42\"")
    }

    @Test func plainWordsOfAnEvent() {
        #expect(GitLab.words("<p><span class=\"x\">a &amp; b</span> label <a href=\"\">was</a> added</p>") == "a & b label was added")
    }
}

/// What came with 1.3: trains, letters, freezes, mirrors and errors.
extension DemoTests {
    @Test func queuesMergeRequests() async throws {
        let p: ProjectID = "hoshi/ephemeris"
        #expect(try await gitlab.get(Calls.project(p)).mergeTrainsEnabled == true)
        #expect(try await gitlab.page(Calls.train(p, "main"), 1).items.map(\.mergeRequest.iid) == [74, 75, 77])
        #expect(try await gitlab.page(Calls.train(p, nil, gone: true), 1).items.allSatisfy { $0.status == "merged" && $0.duration != nil })
        try await gitlab.run(Calls.board(p, 78, sha: "1", squash: false, later: false))
        #expect(try await gitlab.page(Calls.train(p, "main"), 1).items.last?.mergeRequest.iid == 78)
        try await gitlab.run(Calls.cancelAutoMerge(p, 75))
        #expect(try await gitlab.page(Calls.train(p, "main"), 1).items.map(\.mergeRequest.iid) == [74, 77, 78])
        await #expect(throws: Failure.self) { try await gitlab.page(Calls.train(sky, "main"), 1) }
    }

    @Test func answersLetters() async throws {
        let p: ProjectID = "hoshi/website"
        let letters = try await gitlab.page(Calls.letters(in: p, state: "opened", search: ""), 1).items
        #expect(letters.map(\.iid) == [23, 22] && letters.first?.serviceDeskReplyTo == "amara@school.example")
        #expect(try await gitlab.get(Calls.project(p)).serviceDeskAddress?.contains("issue-@") == true)
        #expect(try await gitlab.page(Calls.letters(in: p, state: "all", search: "book"), 1).items.map(\.iid) == [22])
        _ = try await gitlab.get(Calls.comment(.issue(p, 23), "only for us", inside: true))
        _ = try await gitlab.get(Calls.comment(.issue(p, 23), "for everybody"))
        #expect(try await gitlab.all(Calls.discussions(.issue(p, 23))).compactMap { $0.notes.first?.internal == true } == [false, true, true, false])
    }

    @Test func putsAReleaseTextTogether() async throws {
        #expect(try await gitlab.get(Calls.changelog(sky, version: "3.2.0", to: nil)).words.hasPrefix("### Added"))
        #expect(try await gitlab.get(Calls.changelog("hoshi/ephemeris", version: "1.0.0", to: "main")).words.isEmpty)
    }

    @Test func knowsWhereAndWhenItIsPutToWork() async throws {
        #expect(try await gitlab.all(Calls.freezes(sky)).end() == nil)
        #expect(try await gitlab.all(Calls.freezes("hoshi/ephemeris")).end() != nil)
        let made = try await gitlab.get(Calls.freeze(sky, nil, from: "0 0 20 12 *", to: "0 0 5 1 *", zone: "UTC"))
        #expect(try await gitlab.get(Calls.freeze(sky, made.id, from: "0 0 21 12 *", to: "0 0 5 1 *", zone: "UTC")).freezeStart == "0 0 21 12 *")
        try await gitlab.run(Calls.delete(sky, freeze: made.id))

        let place = try await gitlab.get(Calls.protectedEnvironment(sky, "production"))
        #expect(place.deployAccessLevels?.map(\.accessLevel) == [40] && place.approvalRules?.count == 2)
        // the step changes, and the person who was named stays
        let then = try await gitlab.get(Calls.protect(sky, environment: "production", place, deploy: 30, approve: 40, approvals: 2))
        #expect(then.deployAccessLevels?.map(\.accessLevel) == [30] && then.approvalRules?.first { $0.isNamed }?.userId == 5 && then.approvalRules?.first { !$0.isNamed }?.requiredApprovals == 2)
        #expect(try await gitlab.get(Calls.protect(sky, environment: "production", then, deploy: 30, approve: 40, approvals: 0)).approvalRules?.map(\.isNamed) == [true])

        let mirrors = try await gitlab.all(Calls.mirrors(sky))
        #expect(mirrors.map(\.hasFailed) == [false, true])
        try await gitlab.run(Calls.sync(sky, mirror: 82))
        #expect(try await gitlab.all(Calls.mirrors(sky)).last?.isGoing == true)
        #expect(try await gitlab.get(Calls.addMirror(sky, ["url": "https://me:secret@code.example/a.git", "enabled": true])).url?.contains("secret") == false)
        #expect(try await gitlab.get(Calls.source("hoshi/star-catalog")).place == "code.example/stars/catalog.git")
    }

    @Test func countsWhatBreaks() async throws {
        #expect(try await gitlab.faults(sky.raw).items.map(\.id) == [501, 503, 502, 504])
        #expect(try await gitlab.faults(sky.raw, search: "telescope", by: .frequency).items.map(\.people) == [312])
        await #expect(throws: Failure.self) { try await gitlab.faults("hoshi/ephemeris") }
        let one = try await gitlab.fault(sky.raw, 501)
        // the last call comes first, and the line it stood on is among those around it
        #expect(one.fault.pace.count == 24 && one.firstRelease == "3.1.0" && one.calls.first?.function == "SkyRenderer.visible(_:)" && one.calls.first?.lines.contains { $0.number == one.calls.first?.line } == true)
    }
}

/// What the watch asks for.
extension DemoTests {
    @Test func fitsOnAWrist() async throws {
        let errands = try await gitlab.page(Calls.errands()).items
        #expect(errands.count == 7 && errands.contains { $0.review != nil })
        try await gitlab.run(Calls.done(errand: errands[0].id))
        #expect(try await gitlab.page(Calls.errands()).items.count == 6)
        let mr = try await gitlab.get(Calls.look(sky, 214))
        #expect(mr.sha != nil && mr.headPipeline != nil && mr.author != nil)
        let beats = try await gitlab.beats()
        #expect(beats.first?.project == "hoshi/ephemeris")
        let course = try await gitlab.course(beats.first { $0.project == sky.raw }!)
        #expect(!course.stages.isEmpty && course.stages.allSatisfy { !$0.jobs.isEmpty })
    }

    /// Numbers of gitlab.com, which don't fit into 32 bits.
    @Test func countsFar() throws {
        let text = #"[{"id":9007199254,"action_name":"mentioned","target_type":"Issue","body":"x","created_at":"2026-12-26T10:00:00Z","author":{"id":1,"username":"a","name":"A"},"project":{"id":1,"name":"p","path_with_namespace":"g/p"},"target":{"id":99007199254,"iid":4,"title":"T"}}]"#
        let it = try #require(GitLab.read([Wrist.Errand].self, from: Data(text.utf8)).first)
        #expect(it.id == 9_007_199_254 && it.title == "T" && it.review == nil)
    }
}
