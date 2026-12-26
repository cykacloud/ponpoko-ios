import GitLabAPI
import Kit
import Markup
import Observation
import Vault

/// The way from changes on this device to a commit. Somebody may have committed the same files since they were read:
/// their text is taken in first, and where both touched one place a person chooses.
@Observable
final class Committing {
    struct Clash: Identifiable {
        var file: FileChange
        /// Their text; nil when they deleted the file.
        var theirs: String?
        var seen: String?
        var merge: Merge?
        var choices: [Merge.Choice?] = []
        /// Written by hand instead of chosen.
        var written: String?
        /// For a file one side deleted and the other changed: whether it stays.
        var stays: Bool?
        var id: String { file.id }

        var text: String? { written ?? merge?.text(choices) }
        var settled: Bool { merge == nil ? stays != nil : text != nil }
        var left: Int { merge == nil ? (stays == nil ? 1 : 0) : written != nil ? 0 : choices.count { $0 == nil } }
    }

    let session: Session
    private(set) var busy = false
    var clashes: [Clash] = []

    init(_ session: Session) { self.session = session }

    /// The commit, or nil when somebody has to choose first: then `clashes` says between what.
    func commit(_ set: ChangeSet, message: String, to branch: String) async throws -> Commit? {
        busy = true
        defer { busy = false }
        var set = set
        for _ in 0..<3 {
            clashes = try await meet(&set)
            session.desk.put(set)
            guard clashes.isEmpty else { return nil }
            // theirs and mine are the same now
            guard !set.isEmpty else { return Commit.empty }
            do {
                let commit = try await session.gitlab.get(Calls.commit(ProjectID(path: set.project), on: branch, from: branch == set.branch ? nil : set.branch, message, set.actions))
                session.desk.drop(set)
                session.changes += 1
                return commit
            } catch let Failure.invalid(message) where message.contains("has changed since") { continue }
        }
        throw Failure.conflict(message: nil)
    }

    /// Puts what was chosen into the changes.
    func settle(_ set: ChangeSet) -> ChangeSet {
        var set = set
        for clash in clashes {
            if let text = clash.text, let theirs = clash.theirs { set.rebase(clash.file, onto: theirs, seen: clash.seen, merged: text) } else if clash.stays == false {
                set.drop(clash.file)
                // they changed what I deleted, and it is to go all the same
                if clash.theirs != nil { set.delete(clash.file.was ?? clash.file.path, before: clash.theirs, seen: clash.seen) }
            } else if clash.stays == true {
                set.drop(clash.file)
                // they deleted what I changed: it comes back as a new file
                if clash.theirs == nil { set.create(clash.file.path, text: clash.file.after ?? clash.file.before ?? "") }
            }
        }
        clashes = []
        session.desk.put(set)
        return set
    }

    private func meet(_ set: inout ChangeSet) async throws -> [Clash] {
        var out: [Clash] = []
        let project = ProjectID(path: set.project)
        for file in set.files {
            guard let was = file.was else { continue }
            let now: RepositoryFile
            do { now = try await session.gitlab.get(Calls.file(project, was, ref: set.branch)) } catch Failure.notFound {
                if file.gone { set.drop(file) } else { out.append(Clash(file: file, theirs: nil)) }
                continue
            }
            guard now.lastCommitId != file.seen else { continue }
            let theirs = now.data.flatMap { String(data: $0, encoding: .utf8) }
            // touched, and the same all the same; or it was never read, so there is nothing to compare
            if theirs == file.before || file.before == nil || theirs == nil {
                set.rebase(file, onto: theirs ?? file.before ?? "", seen: now.lastCommitId, merged: file.after ?? theirs ?? "")
                continue
            }
            if file.gone { out.append(Clash(file: file, theirs: theirs, seen: now.lastCommitId)); continue }
            guard let base = file.before, let mine = file.after, let theirs else { continue }
            let merge = Merge(base: base, mine: mine, theirs: theirs)
            if let clean = merge.clean { set.rebase(file, onto: theirs, seen: now.lastCommitId, merged: clean) } else {
                out.append(Clash(file: file, theirs: theirs, seen: now.lastCommitId, merge: merge, choices: Array(repeating: nil, count: merge.conflicts)))
            }
        }
        return out
    }
}
