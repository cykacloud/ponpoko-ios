import Foundation
import GitLabAPI
import SwiftUI

/// Pictures of those who write commits. A commit brings a name and an email, and whose they are is asked for apart: once for
/// a person, however many commits of theirs a list has.
final class Authors {
    private var known: [String: (portrait: Portrait?, until: Date)] = [:]
    private var asking: [String: Task<Portrait?, Never>] = [:]

    private func email(_ commit: Commit) -> String? { commit.authorEmail.flatMap { $0.isEmpty ? nil : $0.lowercased() } }

    func ready(_ commit: Commit) -> String? { email(commit).flatMap { known[$0]?.portrait?.avatarUrl } }

    func picture(of commit: Commit, in project: ProjectID, _ session: Session) async -> String? {
        guard let email = email(commit) else { return nil }
        if let found = known[email], found.until > .now { return found.portrait?.avatarUrl }
        if let task = asking[email] { return await task.value?.avatarUrl }
        let task = Task { await find(email, commit, project, session) }
        asking[email] = task
        let portrait = await task.value
        asking[email] = nil
        return portrait?.avatarUrl
    }

    private func find(_ email: String, _ commit: Commit, _ project: ProjectID, _ session: Session) async -> Portrait? {
        let key = "author " + email, kept = await session.kept(key, as: Portrait.self)
        if let kept, kept.1.timeIntervalSinceNow > -86400 { known[email] = (kept.0, .distantFuture); return kept.0 }
        do {
            let portrait = try await session.gitlab.portrait(of: commit, in: session.path(of: project))
            known[email] = (portrait, .distantFuture)
            session.keep(portrait, as: key)
            return portrait
        } catch {
            // the connection was lost, or the server was busy: it is asked again a little later
            known[email] = (kept?.0, .now + 60)
            return kept?.0
        }
    }
}

/// Who wrote a commit.
public struct AuthorPicture: View {
    @Environment(Session.self) private var session: Session?
    var commit: Commit
    var project: ProjectID
    var size: CGFloat
    @State private var address: String?
    public init(_ commit: Commit, in project: ProjectID, size: CGFloat) { self.commit = commit; self.project = project; self.size = size }

    public var body: some View {
        Avatar(commit.authorName ?? "?", address ?? session?.authors.ready(commit), size: size)
            .task(id: commit.authorEmail) { if let session { address = await session.authors.picture(of: commit, in: project, session) } }
    }
}
