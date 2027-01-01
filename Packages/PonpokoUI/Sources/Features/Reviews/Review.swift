import Design
import Foundation
import GitLabAPI
import Kit
import Observation
import Texts
import Vault

/// One merge request while it is open: what it is, what is said and what was looked at.
@Observable
final class Review {
    typealias Whole = Reviewed

    let project: ProjectID
    let iid: Int
    let talk: Talk
    let whole = Loaded<Whole>()
    let files = Loaded<[DiffFile]>()
    let commits = Loaded<[Commit]>()
    /// By the project's CODEOWNERS; nil inside when it has none.
    let owners = Loaded<[CodeOwners.Rule]?>()
    var painted: [PaintedFile]?
    /// Files as they changed after the person's last word here; nil inside when nothing did.
    private(set) var since = Loaded<[DiffFile]?>()
    private(set) var paintedSince: [PaintedFile]?
    /// Only that is shown.
    var showsSince = false
    private(set) var drafts: [DraftNote] = []
    @ObservationIgnored private let kept = Loaded<[DraftNote]>()
    /// Files the person has ticked off, by what was in them: a new push to a file takes its tick away.
    private(set) var seen: Set<String> = []
    var folded: [String: Bool] = [:]
    @ObservationIgnored private let session: Session
    @ObservationIgnored private let work: Workspace
    @ObservationIgnored private let began = Date.now

    init(_ project: ProjectID, _ iid: Int, _ session: Session, _ work: Workspace) {
        self.project = project
        self.iid = iid
        self.session = session
        self.work = work
        talk = Talk(.mergeRequest(project, iid), session, work)
        seen = Set(UserDefaults.standard.stringArray(forKey: seenKey) ?? [])
    }

    /// The page and the pages under it look at one and the same review, for as long as one of them is open.
    static func of(_ project: ProjectID, _ iid: Int, _ session: Session, _ work: Workspace) -> Review {
        let key = "\(session.id) \(project.raw)!\(iid)"
        if let review = open[key]?.value { return review }
        let review = Review(project, iid, session, work)
        open = open.filter { $0.value.value != nil }
        open[key] = Weak(value: review)
        return review
    }
    private struct Weak { weak var value: Review? }
    private static var open: [String: Weak] = [:]

    var mr: MergeRequest? { whole.value?.mr }
    var approvals: Approvals? { whole.value?.approvals }
    /// The path, once the server has said it: links inside texts need it.
    var path: String { mr?.references?.full?.split(separator: "!").first.map(String.init) ?? project.raw }
    var place: Whereabouts { Whereabouts(project: path, ref: mr?.sourceBranch) }
    var topics: [Live.Topic] { mr.map { [.mergeRequest($0.id)] } ?? [] }

    // MARK: loading

    func load() async {
        async let rest: Void = talk.load()
        let (project, iid) = (project, iid)
        await whole.load(Asked.review(project, iid), session) { [session] in try await $0.whole(project, iid, trains: session.rides(in: project)) }
        await rest
        await loadDrafts()
    }

    /// GitLab works out whether it can be merged after it is first asked.
    func settle() async {
        for _ in 0..<6 {
            guard let status = mr?.detailedMergeStatus, ["checking", "unchecked", "preparing", "approvals_syncing"].contains(status) || mr?.rebaseInProgress == true,
                  (try? await Task.sleep(for: .seconds(2))) != nil else { return }
            await load()
        }
    }

    func loadFiles() async {
        let (project, iid) = (project, iid)
        await files.load(Asked.changes(project, iid, mr?.sha), session) { try await $0.changes(project, iid) }
    }

    func loadOwners() async {
        guard let mr, let files = files.value else { return }
        let paths = files.map(\.newPath), approved = (approvals?.approvedBy ?? []).map(\.user), path = path
        await owners.load("owners \(path)!\(iid) \(mr.sha ?? "") \(approved.map(\.id))", session) { try await $0.owners(path, mr, files: paths, approved: approved) }
    }

    func paint(_ theme: CodeTheme) async {
        guard let list = files.value else { return }
        let done = await PaintedFile.paint(list, theme: theme)
        if !Task.isCancelled { painted = done }
    }

    /// When the person last said something here before they opened it now: a comment on the first of the new lines must not
    /// take the rest of them away. Nil on what they made themselves.
    var lastWord: Date? { mr?.author?.username == session.me.username ? nil : talk.discussions.lastWord(of: session.me.username, before: began) }

    /// What was pushed after that. Two versions are put one against the other; what a rebase brought from the target branch
    /// is in the difference too, and only files of this merge request are taken out of it.
    func loadSince() async {
        guard let word = lastWord, let head = mr?.sha else { return since = Loaded() }
        let (project, iid, base) = (project, iid, mr?.diffRefs?.baseSha)
        await since.load("since \(project.raw)!\(iid) \(head) \(Int(word.timeIntervalSince1970))", session) { gitlab in
            guard let then = try await gitlab.all(Calls.versions(project, iid)).standing(at: word), then.headCommitSha != head else { return nil }
            let new = try await gitlab.get(Calls.compare(project, from: then.headCommitSha, to: head, straight: true)).diffs
            guard then.baseCommitSha != base else { return new }
            let mine = Set(try await gitlab.changes(project, iid).flatMap { [$0.oldPath, $0.newPath] })
            return new.filter { mine.contains($0.newPath) || mine.contains($0.oldPath) }
        }
    }

    func paintSince(_ theme: CodeTheme) async {
        guard let list = since.value ?? nil else { return paintedSince = nil }
        let done = await PaintedFile.paint(list, theme: theme)
        if !Task.isCancelled { paintedSince = done }
    }

    /// Comments hang on lines of the whole change, and a line has another "before" there. One that isn't in the whole change
    /// can't be spoken of.
    func spot(_ file: DiffFile, _ new: Int?) -> LineKey? {
        guard let new, let line = painted?.first(where: { $0.file.newPath == file.newPath })?.diff.hunks.lazy.flatMap(\.lines).first(where: { $0.new == new }) else { return nil }
        return LineKey(path: file.newPath, old: line.old, new: line.new)
    }

    func loadCommits() async {
        let (project, iid) = (project, iid)
        await commits.load(Asked.commits(project, iid), session) { try await $0.all(Calls.commits(project, mr: iid)) }
    }

    private func loadDrafts() async {
        guard session.server.has(.draftReviews), mr?.state == "opened" else { drafts = []; return }
        await kept.load("drafts \(project.raw)!\(iid)", session) { [project, iid] in try await $0.all(Calls.drafts(project, iid)) }
        if let found = kept.value { drafts = found }
    }

    /// Comments of this review written without a connection: they join the others when there is one.
    var unsent: [Letter] { session.post.letters.filter { if case let .draft(p, n, _, _, _) = $0.what { p == project && n == iid } else { false } } }
    /// Everything that goes out when the review is sent.
    var written: Int { drafts.count + unsent.count }

    // MARK: what was looked at

    private var seenKey: String { "seen \(session.id) \(project.raw)!\(iid)" }
    private func mark(_ file: DiffFile) -> String { "\(file.newPath)#\(file.diff.utf8.reduce(UInt64(5381)) { $0 &* 33 &+ UInt64($1) })" }
    func isSeen(_ file: DiffFile) -> Bool { seen.contains(mark(file)) }
    func toggleSeen(_ file: DiffFile) {
        let m = mark(file)
        if seen.remove(m) == nil { seen.insert(m); folded[file.id] = true } else { folded[file.id] = false }
        UserDefaults.standard.set(Array(seen), forKey: seenKey)
    }
    var seenCount: Int { (files.value ?? []).count { isSeen($0) } }

    // MARK: threads on lines

    func key(_ p: Position) -> LineKey? { (p.newPath ?? p.oldPath).map { LineKey(path: $0, old: p.oldLine, new: p.newLine) } }

    /// Threads and drafts by the line they hang on, only those made on the version that is shown.
    var hanging: [LineKey: [Discussion]] {
        var out: [LineKey: [Discussion]] = [:]
        for d in talk.discussions { if let p = d.notes.first?.position, p.headSha == mr?.diffRefs?.headSha, let k = key(p) { out[k, default: []].append(d) } }
        return out
    }
    var hangingDrafts: [LineKey: [DraftNote]] {
        var out: [LineKey: [DraftNote]] = [:]
        for d in drafts { if let p = d.position, let k = key(p) { out[k, default: []].append(d) } }
        return out
    }

    var hangingUnsent: [LineKey: [Letter]] {
        var out: [LineKey: [Letter]] = [:]
        for l in unsent { if case let .draft(_, _, p?, _, _) = l.what, let k = key(p) { out[k, default: []].append(l) } }
        return out
    }

    func position(_ file: DiffFile, old: Int?, new: Int?) -> Position? {
        mr?.diffRefs.map { Position(refs: $0, oldPath: file.oldPath, newPath: file.newPath, oldLine: old, newLine: new) }
    }

    /// The words of a line as the merge request has them now.
    func line(_ file: DiffFile, _ new: Int?) -> String? {
        guard let new else { return nil }
        return painted?.first { $0.file.id == file.id }?.diff.hunks.lazy.flatMap(\.lines).first { $0.new == new }?.text
    }

    /// Writes other words in place of a line, or takes it away. Commits at once, or leaves it with the rest of what is
    /// being changed on the device.
    func fix(_ file: DiffFile, line n: Int, was: String, now: String, _ message: String, commits: Bool) async -> Bool {
        guard let branch = mr?.sourceBranch else { return false }
        let (project, path, desk) = (project, path, session.desk)
        func fixed(_ text: String) throws -> String {
            var lines = text.components(separatedBy: "\n")
            let ending = lines.indices.contains(n - 1) && lines[n - 1].hasSuffix("\r") ? "\r" : ""
            guard lines.indices.contains(n - 1), lines[n - 1] == was + ending || lines[n - 1] == was else { throw Failure.invalid(message: T.mrFixMoved) }
            if now.isEmpty, !was.isEmpty { lines.remove(at: n - 1) } else { lines[n - 1] = now.replacingOccurrences(of: "\n", with: ending + "\n") + (lines[n - 1].hasSuffix("\r") ? ending : "") }
            return lines.joined(separator: "\n")
        }
        let done = await work.act(commits ? T.commitDone : T.mrFixKept) { [gitlab = session.gitlab] in
            let there = try await gitlab.get(Calls.file(project, file.newPath, ref: branch))
            guard let data = there.data, let text = String(data: data, encoding: .utf8) else { throw Failure.invalid(message: T.mrFixMoved) }
            if commits {
                _ = try await gitlab.get(Calls.commit(project, on: branch, message, [.update(file.newPath, text: fixed(text), seen: there.lastCommitId)]))
            } else {
                let mine = desk.set(path, branch)[file.newPath]?.after ?? text, new = try fixed(mine)
                desk.change(path, branch) { $0.write(new, to: file.newPath, before: text, seen: there.lastCommitId) }
            }
        }
        if done, commits { await load(); await loadFiles(); session.changes += 1 }
        return done
    }

    // MARK: changing

    @discardableResult private func change(_ done: String?, _ call: @escaping (GitLab) async throws -> Void) async -> Bool {
        guard await work.act(done, { [gitlab = session.gitlab] in try await call(gitlab) }) else { await load(); return false }
        await load()
        session.changes += 1
        return true
    }

    func approve(_ yes: Bool) async {
        let (project, iid, sha) = (project, iid, mr?.sha)
        await change(yes ? T.mrApprovedByMe : T.mrApprovalTaken) { _ = try await $0.run(yes ? Calls.approve(project, iid, sha: sha) : Calls.unapprove(project, iid)) }
    }

    func merge(squash: Bool, removeBranch: Bool, later: Bool) async -> Bool {
        guard let sha = mr?.sha else { return false }
        let (project, iid) = (project, iid)
        return await change(later ? T.mrWillMerge : T.mrMergedDone) { _ = try await $0.run(Calls.merge(project, iid, sha: sha, squash: squash, removeBranch: removeBranch, whenPipelineSucceeds: later)) }
    }

    /// Into the queue instead of into the branch.
    func board(squash: Bool, later: Bool) async -> Bool {
        guard let sha = mr?.sha else { return false }
        let (project, iid) = (project, iid)
        return await change(later ? T.trainLater : T.trainBoarded) { _ = try await $0.run(Calls.board(project, iid, sha: sha, squash: squash, later: later)) }
    }
    func leaveTrain() async { let (project, iid) = (project, iid); await change(T.trainLeft) { _ = try await $0.run(Calls.cancelAutoMerge(project, iid)) } }
    func cancelAutoMerge() async { let (project, iid) = (project, iid); await change(nil) { _ = try await $0.run(Calls.cancelAutoMerge(project, iid)) } }
    func rebase() async { let (project, iid) = (project, iid); if await change(T.mrRebasing, { _ = try await $0.run(Calls.rebase(project, iid)) }) { await settle() } }

    func set(_ fields: [String: JSON], done: String? = nil) async -> Bool {
        let (project, iid) = (project, iid)
        return await change(done) { _ = try await $0.get(Calls.update(project, mr: iid, fields)) }
    }
    func setDraft(_ yes: Bool) async {
        guard let mr else { return }
        let bare = mr.title.replacing(/^(?i)(\[draft\]|\(draft\)|draft:|draft -)\s*/, with: "")
        _ = await set(["title": .string(yes ? "Draft: " + bare : bare)])
    }

    func draft(_ text: String, at position: Position?, replyTo thread: String? = nil) async -> Bool {
        let (project, iid) = (project, iid)
        if !Reach.shared.online {
            session.post.leave(.draft(project, iid, at: position, thread: thread, text: text))
            work.notice = Notice(T.mrDraftLater, .wifiOff)
            return true
        }
        guard await work.act(nil, { [gitlab = session.gitlab] in _ = try await gitlab.get(Calls.draft(project, iid, text, at: position, replyTo: thread)) }) else { return false }
        await loadDrafts()
        return true
    }
    func drop(_ draft: DraftNote) async {
        let (project, iid) = (project, iid)
        await work.act(nil) { [gitlab = session.gitlab] in _ = try await gitlab.run(Calls.dropDraft(project, iid, draft.id)) }
        await loadDrafts()
    }

    /// Sends every draft at once, with a last word and an approval when asked for.
    func send(_ words: String, approve: Bool) async -> Bool {
        let (project, iid, sha, subject, has) = (project, iid, mr?.sha, talk.subject, written > 0)
        let says = !words.allSatisfy(\.isWhitespace)
        if !Reach.shared.online {
            // the comments of the review lie in the post before these, and letters go out in their order
            if has { session.post.leave(.drafts(project, iid)) }
            if says { session.post.leave(.comment(on: subject, thread: nil, text: words)) }
            if approve { session.post.leave(.approve(project, iid, sha: sha)) }
            work.notice = Notice(T.mrReviewLater, .wifiOff)
            return true
        }
        // some may be on their way still: a review is sent whole
        if !unsent.isEmpty { await session.post.send() }
        return await change(T.mrReviewSent) { gitlab in
            if has { _ = try await gitlab.run(Calls.sendDrafts(project, iid)) }
            if says { _ = try await gitlab.get(Calls.comment(subject, words)) }
            if approve { _ = try await gitlab.run(Calls.approve(project, iid, sha: sha)) }
        }
    }
}
