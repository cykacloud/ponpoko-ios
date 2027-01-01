import Foundation
import GitLabAPI

/// What the phone tells the watch of itself: who is signed in and how things look. No key is in it: the watch asks for one
/// by the account's number, over the link between the two, and keeps it in its own Keychain.
public struct Roster: Codable, Sendable, Hashable {
    public var accounts: [Account]
    public var open: UUID?
    public var accent: String
    /// A language chosen in the app; nil follows the watch.
    public var language: String?
    public init(accounts: [Account], open: UUID?, accent: String, language: String?) { self.accounts = accounts; self.open = open; self.accent = accent; self.language = language }

    /// The system carries dictionaries of plain things.
    public var parcel: [String: Any] { ["roster": (try? JSONEncoder().encode(self)) ?? Data()] }
    public init?(_ parcel: [String: Any]) {
        guard let data = parcel["roster"] as? Data, let it = try? JSONDecoder().decode(Roster.self, from: data) else { return nil }
        self = it
    }

    public static func ask(_ account: UUID) -> [String: Any] { ["key": account.uuidString] }
    public static func asked(_ message: [String: Any]) -> UUID? { (message["key"] as? String).flatMap(UUID.init) }
    public static func answer(_ key: Credential?) -> [String: Any] { key.flatMap { try? JSONEncoder().encode($0) }.map { ["key": $0] } ?? [:] }
    public static func key(in answer: [String: Any]) -> Credential? { (answer["key"] as? Data).flatMap { try? JSONDecoder().decode(Credential.self, from: $0) } }
}
