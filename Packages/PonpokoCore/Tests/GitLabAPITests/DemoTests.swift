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
        #expect(try await gitlab.all(Calls.diffs(sky, 214)).count == 4)
        #expect(try await gitlab.all(Calls.discussions(.mergeRequest(sky, 214))).filter(\.resolvable).count == 3)
        #expect(try await gitlab.get(Calls.issue(sky, 31)).first?.title.contains("satellites") == true)
        #expect(try await gitlab.page(Calls.issues(.assigned)).items.count == 3)
        #expect(try await gitlab.all(Calls.tree(sky, path: "Sources/Sky", ref: "main")).map(\.name) == ["SkyRenderer.swift"])
        #expect(try await gitlab.get(Calls.file(sky, "README.md", ref: "main")).data != nil)
        #expect(try await gitlab.text(Calls.log(sky, job: 612)).0.contains("Job failed"))
        #expect(try await gitlab.get(Calls.commit(sky, "9b7e51d0")).stats?.additions == 52)
        #expect(try await gitlab.page(Calls.events(of: 1)).items.count == 6)
        let code: [FoundCode] = try await gitlab.page(Calls.search("metal", scope: "blobs")).items
        #expect(!code.isEmpty)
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
        #expect(try await gitlab.all(Calls.tree(sky, path: "", ref: "moon")).map(\.name) == [".gitlab-ci.yml", "CHANGELOG.md", "README.md", "Sources", "Tests", "tools"])
        let file = try await gitlab.get(Calls.file(sky, "Sources/Moon/Moon.swift", ref: "moon"))
        #expect(file.data == Data("struct Moon {}\n".utf8) && file.lastCommitId == commit.id)
        #expect(try await gitlab.get(Calls.branch(sky, "moon")).commit?.id == commit.id)
        let mr = try await gitlab.get(Calls.createMergeRequest(sky, from: "moon", to: "main", title: "Add the moon"))
        #expect(try await gitlab.get(Calls.mergeRequest(sky, mr.iid)).title == "Add the moon")
    }

    @Test func hasARepositoryToLookAt() async throws {
        #expect(try await gitlab.page(Calls.tags(sky)).items.count == 3)
        #expect(try await gitlab.get(Calls.compare(sky, from: "main", to: "sky-tiles")).diffs.count == 4)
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
}
