import Foundation
import GitLabAPI

/// A question in GLQL that a person keeps: its answer lives on the home screen and in a widget.
public struct Question: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var name: String
    public var glql: GLQL

    public init(id: UUID = UUID(), name: String, glql: GLQL) { self.id = id; self.name = name; self.glql = glql }

    /// Every account has its own: a question names a project of one server.
    public static func shelf(_ account: UUID, in folder: URL) -> Shelf<[Question]> { Shelf("questions-" + account.uuidString, in: folder) }
}

public extension Sieve {
    /// The same with filters: labels and people are of one server.
    static func shelf(_ account: UUID, in folder: URL) -> Shelf<[Sieve]> { Shelf("filters-" + account.uuidString, in: folder) }
}
