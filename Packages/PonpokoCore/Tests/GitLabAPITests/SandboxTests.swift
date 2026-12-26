import Foundation
import Testing
@testable import GitLabAPI

/// Everything that writes, on a project made for it: `PONPOKO_SANDBOX` is its number and turns this on together with
/// `PONPOKO_URL` and `PONPOKO_TOKEN`. Never point it at a project somebody needs.
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["PONPOKO_SANDBOX"] != nil))
struct Sandbox {
    let gitlab = GitLab(Instance(url: URL(string: ProcessInfo.processInfo.environment["PONPOKO_URL"] ?? "https://gitlab.example")!),
                        credential: .token(ProcessInfo.processInfo.environment["PONPOKO_TOKEN"] ?? ""))
    let project = ProjectID(Int(ProcessInfo.processInfo.environment["PONPOKO_SANDBOX"] ?? "") ?? 0)

    /// GitLab works out whether something can be merged, and its diff, a moment after it is made.
    private func ready(_ iid: Int, _ done: (MergeRequest) -> Bool) async throws -> MergeRequest {
        for _ in 0..<30 {
            let mr = try await gitlab.get(Calls.mergeRequest(project, iid))
            if done(mr) { return mr }
            try await Task.sleep(for: .seconds(1))
        }
        return try await gitlab.get(Calls.mergeRequest(project, iid))
    }

    @Test func aReviewFromTheFirstCommentToTheMerge() async throws {
        let branch = "sky-\(Int(Date.now.timeIntervalSince1970))"
        let old = (1...12).map { "line \($0)" }.joined(separator: "\n") + "\n"
        _ = try await gitlab.get(Calls.commit(project, on: "main", "add \(branch)", [.create("\(branch).txt", text: old)]))
        let commit = try await gitlab.get(Calls.commit(project, on: branch, from: "main", "draw the sky", [
            .update("\(branch).txt", text: old.replacing("line 5\n", with: "line five\n")), .create("docs/\(branch).md", text: "# Sky\n"),
        ]))
        #expect(commit.title == "draw the sky")

        let made = try await gitlab.get(Calls.createMergeRequest(project, from: branch, to: "main", title: "Draft: Draw the sky", description: "- [ ] one\n- [x] two"))
        let iid = made.iid, on = Calls.Subject.mergeRequest(project, iid)
        var mr = try await ready(iid) { $0.diffRefs?.headSha != nil && !["preparing", "checking", "unchecked"].contains($0.detailedMergeStatus ?? "") }
        #expect(mr.draft == true && mr.detailedMergeStatus == "draft_status")
        let refs = try #require(mr.diffRefs)
        #expect(try await gitlab.get(Calls.diffs(project, iid)).count == 2)

        // a comment, its edit, an answer to it, and gone again
        let note = try await gitlab.get(Calls.comment(on, "hello"))
        #expect(try await gitlab.get(Calls.edit(on, note: note.id, "hello again")).body == "hello again")
        try await gitlab.run(Calls.delete(on, note: note.id))

        // a thread on a changed line, with a suggestion in it
        let place = Position(refs: refs, oldPath: "\(branch).txt", newPath: "\(branch).txt", oldLine: nil, newLine: 5)
        let thread = try await gitlab.get(Calls.discuss(on, "```suggestion:-0+0\nline 5!\n```", at: place))
        #expect(thread.notes.first?.position?.newLine == 5)
        _ = try await gitlab.get(Calls.reply(on, thread.id, "sure"))
        // on a line that didn't change both numbers are needed
        let still = Position(refs: refs, oldPath: "\(branch).txt", newPath: "\(branch).txt", oldLine: 7, newLine: 7)
        let other = try await gitlab.get(Calls.discuss(on, "and here?", at: still))
        try await gitlab.run(Calls.resolve(on, other.id, true))
        try await gitlab.run(Calls.resolve(on, other.id, false))
        try await gitlab.run(Calls.resolve(on, other.id, true))
        #expect(try await gitlab.get(Calls.discussions(on)).first { $0.id == other.id }?.resolved == true)

        // a review sent at once
        let draft = try await gitlab.get(Calls.draft(project, iid, "a thought", at: still, replyTo: nil))
        _ = try await gitlab.get(Calls.draft(project, iid, "an answer", at: nil, replyTo: thread.id))
        try await gitlab.run(Calls.dropDraft(project, iid, draft.id))
        #expect(try await gitlab.get(Calls.drafts(project, iid)).count == 1)
        try await gitlab.run(Calls.sendDrafts(project, iid))
        for _ in 0..<10 where try await !gitlab.get(Calls.drafts(project, iid)).isEmpty { try await Task.sleep(for: .seconds(1)) }
        #expect(try await gitlab.get(Calls.drafts(project, iid)).isEmpty)

        // the suggestion becomes a commit
        let suggestion = try #require(try await gitlab.get(Calls.discussions(on)).first { $0.id == thread.id }?.notes.first?.suggestions?.first)
        try await gitlab.run(Calls.apply(suggestion: suggestion.id))
        mr = try await ready(iid) { $0.sha != refs.headSha }
        #expect(mr.sha != refs.headSha)

        // title, draft, closing and opening
        mr = try await gitlab.get(Calls.update(project, mr: iid, ["title": "Draw the sky"]))
        #expect(mr.draft == false)
        _ = try await gitlab.get(Calls.update(project, mr: iid, ["state_event": "close"]))
        _ = try await gitlab.get(Calls.update(project, mr: iid, ["state_event": "reopen"]))

        mr = try await ready(iid) { ["mergeable", "discussions_not_resolved", "not_approved", "ci_must_pass"].contains($0.detailedMergeStatus ?? "") }
        try await gitlab.run(Calls.approve(project, iid, sha: mr.sha))
        #expect(try await gitlab.get(Calls.approvals(project, iid)).userHasApproved == true)
        try await gitlab.run(Calls.unapprove(project, iid))

        // what was looked at is what is merged: an older commit is refused
        await #expect(throws: Failure.self) { try await gitlab.run(Calls.merge(project, iid, sha: refs.headSha ?? "", squash: true, removeBranch: true, whenPipelineSucceeds: false)) }
        try await gitlab.run(Calls.merge(project, iid, sha: #require(mr.sha), squash: true, removeBranch: true, whenPipelineSucceeds: false))
        #expect(try await ready(iid) { $0.state == "merged" }.state == "merged")
        #expect(try await gitlab.mergeRequests(in: gitlab.get(Calls.project(project)).pathWithNamespace, state: "merged", search: "Draw the sky").items.contains { $0.iid == iid })
    }

    @Test func anIssue() async throws {
        try await gitlab.run(Calls.createIssue(project, title: "The compass drifts", description: "- [ ] look"))
        let issue = try #require(try await gitlab.get(Calls.issues(in: project, state: "opened")).first)
        let on = Calls.Subject.issue(project, issue.iid)
        _ = try await gitlab.get(Calls.comment(on, "seen"))
        try await gitlab.run(Calls.update(project, issue: issue.iid, ["description": "- [x] look", "state_event": "close"]))
        #expect(try await gitlab.get(Calls.issue(project, issue.iid)).first?.state == "closed")
        #expect(try await gitlab.get(Calls.discussions(on)).contains { $0.notes.first?.body == "seen" })
    }
}

extension Sandbox {
    /// Nobody runs jobs for the sandbox, so its pipeline waits, and can be cancelled and started again.
    @Test func aPipelineIsStoppedAndStartedWhileSomebodyWatches() async throws {
        let branch = "run-\(Int(Date.now.timeIntervalSince1970))"
        _ = try await gitlab.get(Calls.commit(project, on: branch, from: "main", "add a job", [.create("\(branch).yml", text: "job:\n  tags: [nobody-has-this-tag]\n  script: echo hi\n"), .create("\(branch).txt", text: "x")]))
        _ = try await gitlab.get(Calls.commit(project, on: branch, "run it", [.create(".gitlab-ci.yml", text: "job:\n  tags: [nobody-has-this-tag]\n  script: echo hi\n")]))
        var made: Pipeline?
        for _ in 0..<15 where made == nil {
            made = try await gitlab.get(Calls.pipelines(project, ref: branch)).first
            if made == nil { try await Task.sleep(for: .seconds(1)) }
        }
        let pipeline = try #require(made)
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace
        #expect(try await gitlab.flow(path, pipeline: pipeline.id).stages.flatMap(\.jobs).count == 1)

        let live = Live(gitlab)
        let heard = Task { for await _ in await live.changes(.pipeline(pipeline.id)) { return true }; return false }
        for _ in 0..<10 where await !live.connected { try await Task.sleep(for: .seconds(1)) }
        #expect(await live.connected)
        try await Task.sleep(for: .seconds(1))
        try await gitlab.run(Calls.cancel(project, pipeline: pipeline.id))
        let timer = Task { try? await Task.sleep(for: .seconds(15)); heard.cancel() }
        #expect(await heard.value)
        timer.cancel()

        try await gitlab.run(Calls.retry(project, pipeline: pipeline.id))
        let job = try #require(try await gitlab.get(Calls.jobs(project, pipeline: pipeline.id)).first)
        _ = try await gitlab.get(Calls.act(project, job: job.id, .cancel))
        #expect(try await ["canceled", "canceling"].contains(gitlab.get(Calls.job(project, job.id)).status))
        try await gitlab.run(Endpoint(.delete, ["projects", project.raw, "repository", "branches", branch]))
    }
}
