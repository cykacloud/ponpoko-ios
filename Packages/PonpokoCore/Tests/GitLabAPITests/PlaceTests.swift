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
        #expect(place("https://git.example.org/groups/a/-/boards") == nil)
        #expect(place("https://git.example.org/a/b/-/settings/ci_cd") == nil)
        #expect(place("https://git.example.org/help") == nil)
        #expect(place("https://elsewhere.org/a/b/-/issues/7") == nil)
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
        _ = try await gitlab.page(Calls.groups())
        _ = try await gitlab.page(Calls.issues(.all))
        let found: [Project] = try await gitlab.page(Calls.search("a", scope: "projects")).items; print("found", found.count)
        try await withThrowingTaskGroup(of: Void.self) { group in
            for p in projects.items.prefix(3) { group.addTask { try await read(p) } }
            try await group.waitForAll()
        }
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
                _ = try await gitlab.all(Calls.diffs(id, m.iid))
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
