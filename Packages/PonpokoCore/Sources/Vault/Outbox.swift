import Foundation
import GitLabAPI

/// What was done without a connection and goes out when there is one.
public struct Letter: Codable, Sendable, Hashable, Identifiable {
    public enum What: Codable, Sendable, Hashable {
        /// A comment under a merge request or an issue; `thread` when it answers one.
        case comment(on: Calls.Subject, thread: String?, text: String)
        /// One that only the people of the project read.
        case aside(on: Calls.Subject, text: String)
        case todoDone(Int)
        /// A comment of a review nobody sees until the review is sent. The version of the changes is in its position.
        case draft(ProjectID, Int, at: Position?, thread: String?, text: String)
        /// The end of a review goes out as separate letters: what has gone isn't sent twice when the next one can't.
        case drafts(ProjectID, Int)
        /// Of this version and no other: if something was pushed meanwhile, the server refuses.
        case approve(ProjectID, Int, sha: String?)
    }
    public var id: UUID
    public var what: What
    public var at: Date
    /// Why the server wouldn't take it; such a letter waits for the person and not for a connection.
    public var refused: String?

    /// What was written, if it is a comment.
    public var words: String? { switch what { case let .comment(_, _, text), let .aside(_, text): text; default: nil } }

    public init(_ what: What) { id = UUID(); self.what = what; at = Date() }

    public func send(_ gitlab: GitLab) async throws {
        switch what {
        case let .comment(on, thread?, text): _ = try await gitlab.get(Calls.reply(on, thread, text))
        case let .comment(on, nil, text): _ = try await gitlab.get(Calls.comment(on, text))
        case let .aside(on, text): _ = try await gitlab.get(Calls.comment(on, text, inside: true))
        case let .todoDone(id): try await gitlab.run(Calls.done(todo: id))
        case let .draft(project, iid, position, thread, text): _ = try await gitlab.get(Calls.draft(project, iid, text, at: position, replyTo: thread))
        case let .drafts(project, iid): try await gitlab.run(Calls.sendDrafts(project, iid))
        case let .approve(project, iid, sha): try await gitlab.run(Calls.approve(project, iid, sha: sha))
        }
    }
}
