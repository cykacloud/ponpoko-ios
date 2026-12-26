import Foundation
import GitLabAPI

/// What was done without a connection and goes out when there is one.
public struct Letter: Codable, Sendable, Hashable, Identifiable {
    public enum What: Codable, Sendable, Hashable {
        /// A comment under a merge request or an issue; `thread` when it answers one.
        case comment(on: Calls.Subject, thread: String?, text: String)
        case todoDone(Int)
    }
    public var id: UUID
    public var what: What
    public var at: Date
    /// Why the server wouldn't take it; such a letter waits for the person and not for a connection.
    public var refused: String?

    public init(_ what: What) { id = UUID(); self.what = what; at = Date() }

    public func send(_ gitlab: GitLab) async throws {
        switch what {
        case let .comment(on, thread?, text): _ = try await gitlab.get(Calls.reply(on, thread, text))
        case let .comment(on, nil, text): _ = try await gitlab.get(Calls.comment(on, text))
        case let .todoDone(id): try await gitlab.run(Calls.done(todo: id))
        }
    }
}
