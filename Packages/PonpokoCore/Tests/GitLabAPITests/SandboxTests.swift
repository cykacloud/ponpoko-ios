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

    /// The same tests are run against the oldest GitLab the app promises, and what isn't there yet isn't asked of it.
    func has(_ version: Version) async throws -> Bool { try await Version(gitlab.get(Calls.metadata).version) >= version }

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
        #expect(try await gitlab.changes(project, iid).count == 2)

        // a comment, its edit, an answer to it, and gone again
        let note = try #require(await gitlab.get(Calls.comment(on, "hello")).thing)
        #expect(try await gitlab.get(Calls.edit(on, note: note.id, "hello again")).body == "hello again")
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace, me = try await gitlab.get(Calls.me).username
        try await gitlab.cheer(gitlab.cheers(path, on).subject, "rocket")
        try await gitlab.cheer("gid://gitlab/Note/\(note.id)", "eyes")
        let cheers = try await gitlab.cheers(path, on)
        #expect(cheers.own == [.init(name: "rocket", people: [me])] && cheers.notes[note.id] == [.init(name: "eyes", people: [me])])
        try await gitlab.cheer(cheers.subject, "rocket")
        #expect(try await gitlab.cheers(path, on).own.isEmpty)
        try await gitlab.run(Calls.delete(on, note: note.id))

        // a thread on a changed line, with a suggestion in it
        let place = Position(refs: refs, oldPath: "\(branch).txt", newPath: "\(branch).txt", oldLine: nil, newLine: 5)
        let thread = try #require(await gitlab.get(Calls.discuss(on, "```suggestion:-0+0\nline 5!\n```", at: place)).thing)
        #expect(thread.notes.first?.position?.newLine == 5)
        _ = try await gitlab.get(Calls.reply(on, thread.id, "sure"))
        // on a line that didn't change both numbers are needed
        let still = Position(refs: refs, oldPath: "\(branch).txt", newPath: "\(branch).txt", oldLine: 7, newLine: 7)
        let other = try #require(await gitlab.get(Calls.discuss(on, "and here?", at: still)).thing)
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
        if try await has("18.1") {
            let suggestion = try #require(try await gitlab.get(Calls.discussions(on)).first { $0.id == thread.id }?.notes.first?.suggestions?.first)
            try await gitlab.run(Calls.apply(suggestion: suggestion.id))
        } else { _ = try await gitlab.get(Calls.commit(project, on: branch, "line 5!", [.update("\(branch).txt", text: old.replacing("line 5\n", with: "line 5!\n"))])) }
        mr = try await ready(iid) { $0.sha != refs.headSha }
        #expect(mr.sha != refs.headSha)

        // since the last word only that was pushed, and only the file it is in
        let versions = try await gitlab.all(Calls.versions(project, iid))
        let word = try #require(await gitlab.all(Calls.discussions(on)).lastWord(of: me))
        let then = try #require(versions.standing(at: word))
        #expect(versions.count == 2 && then.headCommitSha == refs.headSha)
        #expect(try await gitlab.get(Calls.compare(project, from: then.headCommitSha, to: #require(mr.sha), straight: true)).diffs.map(\.newPath) == ["\(branch).txt"])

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
        let issue = try await gitlab.get(Calls.createIssue(project, title: "The compass drifts", description: "- [ ] look", [:]))
        #expect(try await gitlab.get(Calls.issues(in: .project(project), IssueFilter())).contains { $0.iid == issue.iid })
        let on = Calls.Subject.issue(project, issue.iid)
        _ = try await gitlab.get(Calls.comment(on, "seen"))
        try await gitlab.run(Calls.update(project, issue: issue.iid, ["description": "- [x] look", "state_event": "close"]))
        #expect(try await gitlab.get(Calls.issue(project, issue.iid)).first?.state == "closed")
        #expect(try await gitlab.get(Calls.discussions(on)).contains { $0.notes.first?.body == "seen" })
    }
}

/// What the share sheet and the clip button send.
extension Sandbox {
    @Test func aPictureGoesIntoAnIssueAndAComment() async throws {
        let png = try #require(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="))
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace
        // the app knows a project by its path here, not by its number
        let home = ProjectID(path: path)
        let picture = try await gitlab.upload(png, name: "the sky \"at night\".png", type: "image/png", to: home)
        let log = try await gitlab.upload(Data("one\ntwo\n".utf8), name: "журнал.log", type: "text/plain", to: home)
        #expect(picture.markdown.hasPrefix("![") && log.markdown.hasPrefix("[") && !log.markdown.hasPrefix("!["))
        let issue = try await gitlab.get(Calls.createIssue(home, title: "A picture from the phone", description: picture.markdown, [:]))
        let note = try #require(await gitlab.get(Calls.comment(.issue(home, issue.iid), log.markdown)).thing)
        #expect(note.body == log.markdown)
        // and comes back the way screens ask for it
        let page = try #require(URL(string: gitlab.instance.url.absoluteString + (picture.fullPath ?? "")))
        let url = try #require(gitlab.instance.viaAPI(page))
        if try await has("17.4") { #expect(try await gitlab.bytes(url) == png) }
        try await gitlab.run(Calls.update(home, issue: issue.iid, ["state_event": "close"]))
    }
}

/// Issues with all that is around them, boards, milestones, wikis, snippets.
extension Sandbox {
    @Test func whatIsAroundAnIssue() async throws {
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace, me = try await gitlab.get(Calls.me), mark = "m\(Int(Date.now.timeIntervalSince1970))"
        let here = Space.project(project)
        let stone = try await gitlab.get(Calls.createMilestone(in: here, ["title": .string(mark), "due_date": "2027-02-01", "description": "All of it"]))
        let issue = try await gitlab.get(Calls.createIssue(project, title: "Around \(mark)", description: "", ["assignee_ids": [.int(me.id)], "labels": .string(mark), "milestone_id": .int(stone.id), "due_date": "2027-01-20", "confidential": true]))
        let other = try await gitlab.get(Calls.createIssue(project, title: "Another \(mark)", description: "", [:]))
        #expect(issue.milestone?.title == mark && issue.dueDate == "2027-01-20" && issue.confidential == true)

        var filter = IssueFilter()
        filter.labels = [mark]; filter.milestone = mark; filter.assignee = .user(me); filter.author = me; filter.confidential = true
        #expect(try await gitlab.get(Calls.issues(in: here, filter)).map(\.iid) == [issue.iid])
        #expect(try await gitlab.get(Calls.issues(.all, filter)).map(\.iid) == [issue.iid])
        for order in IssueFilter.Order.allCases { filter.order = order; #expect(try await gitlab.get(Calls.issues(in: here, filter)).count == 1) }
        filter = IssueFilter(); filter.assignee = .nobody; filter.milestone = "None"; filter.search = mark
        #expect(try await gitlab.get(Calls.issues(in: here, filter)).map(\.iid) == [other.iid])

        try await gitlab.run(Calls.link(project, issue: issue.iid, to: path, other.iid))
        let links = try await gitlab.get(Calls.links(project, issue: issue.iid))
        #expect(links.map(\.issue.iid) == [other.iid])
        try await gitlab.run(Calls.unlink(project, issue: issue.iid, links[0].linkId))
        #expect(try await gitlab.get(Calls.spend(project, issue: issue.iid, "1h 30m")).totalTimeSpent == 5400)
        #expect(try await gitlab.get(Calls.estimate(project, issue: issue.iid, "2h")).humanTimeEstimate == "2h")
        #expect(try await gitlab.get(Calls.estimate(project, issue: issue.iid, nil)).timeEstimate == 0)
        #expect(try await gitlab.get(Calls.spend(project, issue: issue.iid, nil)).totalTimeSpent == 0)
        try await gitlab.run(Calls.subscribe(project, issue: issue.iid, false))
        #expect(try await gitlab.get(Calls.issue(project, issue.iid)).count == 1)
        try await gitlab.run(Calls.todo(project, issue: issue.iid))
        _ = try await gitlab.get(Calls.mergeRequests(project, issue: issue.iid))

        var family = try await gitlab.family(path, issue.iid)
        #expect(family.children.isEmpty && family.taskType != nil)
        try await gitlab.addTask(to: family, in: path, title: "A part")
        family = try await gitlab.family(path, issue.iid)
        let task = try #require(family.children.first)
        try await gitlab.set(task, open: false)
        family = try await gitlab.family(path, issue.iid)
        #expect(family.children.first?.open == false)
        #expect(try await gitlab.family(path, task.iid).parent?.iid == issue.iid)
        try await gitlab.part(task)
        #expect(try await gitlab.family(path, issue.iid).children.isEmpty)

        // the milestone counts what it has
        let stones = try await gitlab.milestones(in: here, path: path, state: "active", search: mark).items
        #expect(stones.first?.all == 1 && stones.first?.closed == 0 && stones.first?.id == stone.id)
        #expect(try await gitlab.get(Calls.milestone(in: here, #require(stone.iid))).first?.title == mark)
        #expect(try await gitlab.get(Calls.issueCounts(in: here, milestone: mark)).statistics.counts.opened == 1)
        _ = try await gitlab.get(Calls.mergeRequests(in: here, milestone: mark))
        #expect(try await gitlab.get(Calls.update(in: here, milestone: stone.id, ["state_event": "close"])).state == "closed")
        try await gitlab.run(Calls.delete(in: here, milestone: stone.id))
        for iid in [issue.iid, other.iid, task.iid] { try await gitlab.run(Calls.delete(project, issue: iid)) }
    }

    @Test func takesDaysAway() async throws {
        let here = Space.project(project), mark = "d\(Int(Date.now.timeIntervalSince1970))"
        let stone = try await gitlab.get(Calls.createMilestone(in: here, ["title": .string(mark), "start_date": "", "due_date": "2027-02-01"]))
        let issue = try await gitlab.get(Calls.createIssue(project, title: mark, description: "", ["due_date": "2027-01-20", "milestone_id": .int(stone.id)]))
        // an empty text for a day, a zero for a milestone
        try await gitlab.run(Calls.update(project, issue: issue.iid, ["due_date": "", "milestone_id": 0]))
        let now = try #require(try await gitlab.get(Calls.issue(project, issue.iid)).first)
        #expect(now.dueDate == nil && now.milestone == nil)
        #expect(try await gitlab.get(Calls.update(in: here, milestone: stone.id, ["due_date": "", "title": .string(mark)])).dueDate == nil)
        #expect(try await gitlab.page(Calls.mergeRequests(in: here, state: "opened", search: "nothing like this"), 1).items.isEmpty)
        try await gitlab.run(Calls.delete(project, issue: issue.iid))
        try await gitlab.run(Calls.delete(in: here, milestone: stone.id))
    }

    /// Only reads. What the plan doesn't have has to come back as nothing, not as an error.
    @Test func numbersAndWhatThePlanHas() async throws {
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace
        for period in Insight.Period.allCases {
            let all = try await gitlab.insight(in: .project(project), path: path, period)
            #expect(all.merged.now > 0 && all.pipelines != nil)
        }
        // a project of nothing but text has no languages
        _ = try await gitlab.get(Calls.languages(project))
        #expect(try await !gitlab.get(Calls.contributors(project)).isEmpty)
        // the free edition doesn't know the word, and the app asks for the counts first
        if try await gitlab.get(Calls.metadata).enterprise == true {
            _ = try await gitlab.severities(in: .project(project), path: path)
            #expect(try await gitlab.vulnerabilities(in: .project(project), path: path, VulnerabilityFilter()).items.isEmpty)
        }
        _ = await gitlab.powers()
    }

    @Test func aBoard() async throws {
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace, mark = "b\(Int(Date.now.timeIntervalSince1970))", here = Space.project(project)
        var issues: [GitLabAPI.Issue] = []
        for n in 1...3 { issues.append(try await gitlab.get(Calls.createIssue(project, title: "\(mark) \(n)", description: "", n < 3 ? ["labels": .string(mark)] : ["labels": .string(mark + "-2")]))) }
        let id = try await gitlab.createBoard(in: here, path: path, name: mark), labels = try await gitlab.all(Calls.labels(project))
        #expect(try await gitlab.boards(in: here, path: path).contains { $0.id == id && $0.name == mark })
        for name in [mark, mark + "-2"] { try await gitlab.addColumn(to: id, label: #require(labels.first { $0.name == name }), in: here) }
        var board = try await gitlab.board(in: here, path: path, id)
        #expect(board.columns.map(\.type) == ["backlog", "label", "label", "closed"])
        func cards(_ i: Int) async throws -> [Int] { try await gitlab.cards(in: here, path: path, id, column: board.columns[i].id, IssueFilter()).cards.items.map(\.iid) }
        #expect(try await Set(cards(1)) == [issues[0].iid, issues[1].iid])
        // between two others of the next column, then the first of the column
        try await gitlab.move(issues[0], project: path, on: id, from: board.columns[1], to: board.columns[2], over: issues[2])
        #expect(try await cards(2) == [issues[2].iid, issues[0].iid])
        try await gitlab.move(issues[1], project: path, on: id, from: board.columns[1], to: board.columns[2], over: issues[2], under: issues[0])
        #expect(try await cards(2) == [issues[2].iid, issues[1].iid, issues[0].iid])
        try await gitlab.move(issues[0], project: path, on: id, from: board.columns[2], to: board.columns[2], under: issues[2])
        #expect(try await cards(2) == [issues[0].iid, issues[2].iid, issues[1].iid])
        try await gitlab.move(issues[0], project: path, on: id, from: board.columns[2], to: board.columns[3])
        #expect(try await gitlab.get(Calls.issue(project, issues[0].iid)).first?.state == "closed")
        var filter = IssueFilter()
        filter.search = "\(mark) 2"
        #expect(try await gitlab.cards(in: here, path: path, id, column: board.columns[2].id, filter).cards.items.map(\.iid) == [issues[1].iid])
        try await gitlab.move(column: board.columns[2].id, to: 0)
        board = try await gitlab.board(in: here, path: path, id)
        #expect(board.columns[1].title == mark + "-2" && board.columns[1].count == 2)
        try await gitlab.delete(column: board.columns[1].id)
        try await gitlab.rename(board: id, mark + "!")
        #expect(try await gitlab.board(in: here, path: path, id).name == mark + "!")
        try await gitlab.delete(board: id)
        for i in issues { try await gitlab.run(Calls.delete(project, issue: i.iid)) }
    }

    @Test func aWikiAndASnippet() async throws {
        let here = Space.project(project), mark = "w\(Int(Date.now.timeIntervalSince1970))"
        let page = try await gitlab.get(Calls.createWiki(here, title: "\(mark)/first page", "# One"))
        #expect(page.folder == mark)
        #expect(try await gitlab.get(Calls.wiki(here)).contains { $0.slug == page.slug })
        #expect(try await gitlab.get(Calls.wiki(here, page.slug)).content == "# One")
        #expect(try await gitlab.get(Calls.wiki(here, page.slug, drawn: true)).content?.contains("<h1") == true)
        let moved = try await gitlab.get(Calls.update(here, wiki: page.slug, title: "\(mark)/second", "# Two", format: page.format))
        #expect(moved.slug == "\(mark)/second")
        try await gitlab.run(Calls.delete(here, wiki: moved.slug))

        for home in [project, nil] {
            let made = try await gitlab.get(Calls.createSnippet(home, title: mark, description: "", visibility: "private", [("a b.txt", "one\n"), ("c.py", "print(1)\n")]))
            #expect(try await gitlab.page(Calls.snippets(home)).items.contains { $0.id == made.id })
            let whole = try await gitlab.get(Calls.snippet(home, made.id))
            #expect(whole.parts.map(\.path) == ["a b.txt", "c.py"])
            #expect(try await gitlab.text(Calls.text(home, snippet: made.id, whole.parts[0])).0 == "one\n")
            let changed = try await gitlab.get(Calls.update(home, snippet: made.id, title: mark + "!", description: "d", visibility: "private", [.move(from: "a b.txt", to: "a.txt", "two\n"), .delete("c.py"), .create("d.txt", "3\n")]))
            #expect(changed.title == mark + "!" && changed.parts.map(\.path) == ["a.txt", "d.txt"])
            try await gitlab.run(Calls.delete(home, snippet: made.id))
        }
    }
}

extension Sandbox {
    @Test func aDesignOfAnIssue() async throws {
        let issue = try await gitlab.get(Calls.createIssue(project, title: "A sky for the night", description: "", [:])), iid = issue.iid
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace
        #expect(try await gitlab.designs(path, issue: iid) == DesignShelf(designs: [], mayAdd: true, mayRemove: true))
        let dot = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")!
        try await gitlab.add(design: dot, name: "sky.png", type: "image/png", project: path, issue: iid)
        let design = try #require(try await gitlab.designs(path, issue: iid)?.designs.first)
        #expect(design.filename == "sky.png" && design.notesCount == 0)
        // the token opens the picture itself, wherever the server keeps it
        if try await Server.ask(gitlab).has(.designs) { #expect(try await gitlab.bytes(#require(URL(string: design.image))) == dot) }
        try await gitlab.remark("Is it **dark** enough?", on: design, at: .init(x: 0.25, y: 0.5), of: CGSize(width: 400, height: 800))
        var remark = try #require(try await gitlab.remarks(on: design, project: path, issue: iid).first)
        #expect(remark.spot == .init(x: 0.25, y: 0.5) && !remark.resolved && remark.words.first?.mine == true)
        try await gitlab.answer("It is", to: remark, on: design)
        try await gitlab.resolve(remark, true)
        remark = try #require(try await gitlab.remarks(on: design, project: path, issue: iid).first)
        #expect(remark.resolved && remark.words.map(\.body) == ["Is it **dark** enough?", "It is"])
        for word in remark.words.reversed() { try await gitlab.delete(word) }
        #expect(try await gitlab.remarks(on: design, project: path, issue: iid).isEmpty)
        try await gitlab.delete(design, project: path, issue: iid)
        #expect(try await gitlab.designs(path, issue: iid)?.designs.isEmpty == true)
        try await gitlab.run(Calls.delete(project, issue: iid))
    }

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

        if try await Server.ask(gitlab).has(.livePipelines) {
            actor Count { var n = 0; func add() { n += 1 } }
            let live = Live(gitlab), heard = Count()
            let ear = Task { for await _ in await live.changes(.pipeline(pipeline.id)) { await heard.add() } }
            for _ in 0..<20 where await !live.connected { try await Task.sleep(for: .seconds(1)) }
            #expect(await live.connected)
            try await Task.sleep(for: .seconds(3))
            let before = await heard.n
            try await gitlab.run(Calls.cancel(project, pipeline: pipeline.id))
            for _ in 0..<20 where await heard.n == before { try await Task.sleep(for: .seconds(1)) }
            #expect(await heard.n > before)
            ear.cancel()
        } else { try await gitlab.run(Calls.cancel(project, pipeline: pipeline.id)) }

        try await gitlab.run(Calls.retry(project, pipeline: pipeline.id))
        let job = try #require(try await gitlab.get(Calls.jobs(project, pipeline: pipeline.id)).first)
        _ = try await gitlab.get(Calls.act(project, job: job.id, .cancel))
        #expect(try await ["canceled", "canceling"].contains(gitlab.get(Calls.job(project, job.id)).status))
        try await gitlab.run(Endpoint(.delete, ["projects", project.raw, "repository", "branches", branch]))
    }

    /// Two people change one line: the server refuses to write over it, and the merge request's conflict is settled here.
    @Test func aConflictIsSettled() async throws {
        let branch = "clash-\(Int(Date.now.timeIntervalSince1970))", file = "\(branch).txt"
        _ = try await gitlab.get(Calls.commit(project, on: "main", "add \(branch)", [.create(file, text: "one\ntwo\nthree\n")]))
        let read = try await gitlab.get(Calls.file(project, file, ref: "main"))
        _ = try await gitlab.get(Calls.commit(project, on: branch, from: "main", "mine", [.update(file, text: "one\nmine\nthree\n", seen: read.lastCommitId)]))
        _ = try await gitlab.get(Calls.commit(project, on: "main", "theirs", [.update(file, text: "one\ntheirs\nthree\n", seen: read.lastCommitId)]))
        await #expect { _ = try await gitlab.get(Calls.commit(project, on: "main", "over it", [.update(file, text: "x\n", seen: read.lastCommitId)])) } throws: {
            if case let Failure.invalid(message) = $0 { message.contains("has changed since") } else { false }
        }
        let mr = try await gitlab.get(Calls.createMergeRequest(project, from: branch, to: "main", title: "Clash"))
        _ = try await ready(mr.iid) { $0.hasConflicts == true && $0.detailedMergeStatus == "conflict" }
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace
        let server = try await Server.ask(gitlab)
        if server.has(.readConflicts) {
            let conflicts = try await gitlab.conflicts(path, mr.iid)
            #expect(conflicts.status == "has_conflicts")
            let found = try #require(conflicts.files.first)
            #expect(found.ours == file && found.places?.first?.ours == ["mine"] && found.places?.first?.theirs == ["theirs"])
            if server.has(.resolveConflicts) {
                try await gitlab.resolve(path, mr.iid, [(found, .text("one\nmine and theirs\nthree\n"))], message: nil)
                #expect(try await gitlab.get(Calls.file(project, file, ref: branch)).data == Data("one\nmine and theirs\nthree\n".utf8))
            }
        }
        _ = try await gitlab.get(Calls.update(project, mr: mr.iid, ["state_event": "close"]))
        try await gitlab.run(Calls.deleteBranch(project, branch))
    }

    @Test func branchesTagsAndTheRest() async throws {
        let name = "try-\(Int(Date.now.timeIntervalSince1970))"
        _ = try await gitlab.get(Calls.createBranch(project, name, from: "main"))
        let commit = try await gitlab.get(Calls.commit(project, on: name, "move about", [.create("\(name)/a.txt", text: "a\nb\n")]))
        _ = try await gitlab.get(Calls.commit(project, on: name, "and again", [.move(from: "\(name)/a.txt", to: "\(name)/b.txt", text: "a\nc\n")]))
        #expect(try await gitlab.get(Calls.compare(project, from: "main", to: name)).commits.count == 2)
        #expect(try await gitlab.get(Calls.blame(project, "\(name)/b.txt", ref: name)).flatMap(\.lines) == ["a", "c"])
        try await gitlab.run(Calls.createTag(project, "v-\(name)", at: name, message: "a tag"))
        #expect(try await gitlab.page(Calls.tags(project, search: "v-\(name)")).items.first?.message == "a tag")
        // the file was moved since, so taking the commit back can't work, and the server says why
        await #expect(throws: Failure.self) { _ = try await gitlab.get(Calls.carry(project, commit.id, to: "main", back: true)) }
        #expect(try await gitlab.get(Calls.lint(project, "job:\n  script: echo hi\n")).valid)
        #expect(try await gitlab.get(Calls.lint(project, "job: 1")).valid == false)
        let tar = try await gitlab.file(Calls.archive(project, ref: name))
        #expect(try Data(contentsOf: tar).count > 1024)
        try await gitlab.run(Calls.deleteTag(project, "v-\(name)"))
        try await gitlab.run(Calls.deleteBranch(project, name))
    }
}

/// Comments that do something, and what a free GitLab says of the things only a paid one has.
extension Sandbox {
    @Test func aCommentOfCommands() async throws {
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace, me = try await gitlab.get(Calls.me).username
        let issue = try await gitlab.get(Calls.createIssue(project, title: "Said and done", description: "", [:])), on = Calls.Subject.issue(project, issue.iid)
        let actions = await gitlab.quickActions(on, path: path)
        #expect(actions.first { $0.name == "assign" }?.takes == .person && actions.contains { $0.name == "close" } && !actions.contains { $0.name == "reopen" })
        // nothing but commands: the server answers with what they did, and there is no comment
        #expect(try await gitlab.get(Calls.comment(on, "/assign @\(me)\n/estimate 1h")).words?.isEmpty == false)
        #expect(try await gitlab.get(Calls.discuss(on, "/spend 10m", at: nil)).words?.isEmpty == false)
        #expect(try await gitlab.get(Calls.comment(on, "done\n/close")).thing?.body == "done")
        let now = try #require(await gitlab.get(Calls.issue(project, issue.iid)).first)
        #expect(now.assignees?.map(\.username) == [me] && now.timeStats?.timeEstimate == 3600 && now.timeStats?.totalTimeSpent == 600 && now.state == "closed")
        #expect(await gitlab.quickActions(on, path: path).contains { $0.name == "reopen" })
        let standing = try await gitlab.standing(path, issue.iid)
        #expect(standing.isEmpty || !standing.statuses.isEmpty || standing.iterates)
        try await gitlab.run(Calls.delete(project, issue: issue.iid))
    }

    @Test func theOnlyValueStream() async throws {
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace, space = Space.project(project)
        let stream = try #require(await gitlab.valueStreams(in: space, path: path).first)
        #expect(stream.stages.compactMap(\.known).count == stream.stages.count && stream.stages.count > 4)
        #expect(try await gitlab.pace(of: stream, in: space, path: path, .year).count == stream.stages.count)
    }
}

/// One deed on many: issues and merge requests side by side, each deed there and back.
extension Sandbox {
    @Test func manyAtOnce() async throws {
        let mark = "many-\(Int(Date.now.timeIntervalSince1970))", here = Space.project(project), me = try await gitlab.get(Calls.me)
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace
        let stone = try await gitlab.get(Calls.createMilestone(in: here, ["title": .string(mark)]))
        var things: [Thing] = []
        for n in 1...5 { things.append(Thing(.issue, path, try await gitlab.get(Calls.createIssue(project, title: "\(mark) \(n)", description: "", [:])).iid)) }
        _ = try await gitlab.get(Calls.commit(project, on: mark, from: "main", mark, [.create("\(mark).txt", text: "one\n")]))
        things.append(Thing(.mergeRequest, path, try await gitlab.get(Calls.createMergeRequest(project, from: mark, to: "main", title: mark)).iid))
        // labels are picked from those there are: several changes at once would race to make a new one
        for l in ["a", "b"] { try await gitlab.run(Endpoint(.post, ["projects", project.raw, "labels"], body: ["name": .string("\(mark)-\(l)"), "color": "#6699cc"])) }
        // one that has the first label already is left as it is
        try await gitlab.run(Calls.update(project, issue: things[0].iid, ["add_labels": .string("\(mark)-a")]))

        /// Does it and says how many were asked of the server; none may fail.
        func act(_ deed: Deed) async throws -> Int {
            let asked = Tally(), all = try await gitlab.held(things)
            #expect(all.map(\.thing) == things)
            await gitlab.do(deed, to: all) { id, failure in
                #expect(failure == nil, "\(id): \(String(describing: failure))")
                await asked.one()
                return true
            }
            return await asked.n
        }
        func now() async throws -> [Held] { try await gitlab.held(things) }

        #expect(try await act(.label(add: ["\(mark)-a"], remove: [])) == 5)
        #expect(try await now().having("\(mark)-a") == 6)
        #expect(try await act(.label(add: ["\(mark)-b"], remove: ["\(mark)-a"])) == 6)
        #expect(try await now().map { $0.labels.map(\.name) } == Array(repeating: ["\(mark)-b"], count: 6))
        #expect(try await act(.assign(me)) == 6)
        #expect(try await act(.assign(me)) == 0)
        #expect(try await now().allSatisfy { $0.assignees.map(\.id) == [me.id] })
        #expect(try await act(.assign(nil)) == 6)
        #expect(try await now().allSatisfy(\.assignees.isEmpty))
        #expect(try await act(.milestone(stone)) == 6)
        #expect(try await now().allSatisfy { $0.milestone?.id == stone.id })
        #expect(try await act(.milestone(nil)) == 6)
        #expect(try await now().allSatisfy { $0.milestone == nil })
        #expect(try await act(.close) == 6)
        #expect(try await now().allSatisfy { $0.state == "closed" })
        #expect(try await act(.reopen) == 6)
        #expect(try await now().allSatisfy { $0.state == "opened" })
        #expect(try await gitlab.labels(sharedBy: [path]).contains { $0.name == "\(mark)-b" })

        for t in things where t.kind == .issue { try await gitlab.run(Calls.delete(project, issue: t.iid)) }
        _ = try await gitlab.get(Calls.update(project, mr: things[5].iid, ["state_event": "close"]))
        try await gitlab.run(Calls.deleteBranch(project, mark))
        try await gitlab.run(Calls.delete(in: here, milestone: stone.id))
        for l in ["a", "b"] { try await gitlab.run(Endpoint(.delete, ["projects", project.raw, "labels", "\(mark)-\(l)"])) }
    }
}

private actor Tally { var n = 0; func one() { n += 1 } }
