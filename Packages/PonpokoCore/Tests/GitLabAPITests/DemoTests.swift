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
}
