import Foundation
import GitLabAPI

/// Somebody on some instance. Holds nothing secret: the credential is in the Keychain under `id`.
public struct Account: Codable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var instance: Instance
    public var user: User
    public var server: Server
    /// The colour this account is marked with where several are shown together.
    public var tint: Int
    /// Made-up data: no network and nothing to sign in to.
    public var demo: Bool

    public init(id: UUID = UUID(), instance: Instance, user: User, server: Server, tint: Int = 0, demo: Bool = false) {
        self.id = id
        self.instance = instance
        self.user = user
        self.server = server
        self.tint = tint
        self.demo = demo
    }
}

/// The accounts and which of them is open, in a file.
public struct AccountBook: Codable, Sendable, Hashable {
    public var accounts: [Account] = []
    public var current: UUID?

    public init() {}

    public var open: Account? { accounts.first { $0.id == current } ?? accounts.first }

    /// The same person on the same instance is one account: signing in again only renews it.
    public mutating func add(_ account: Account) -> Account {
        var new = account
        if let i = accounts.firstIndex(where: { $0.instance == account.instance && $0.user.id == account.user.id && $0.demo == account.demo }) {
            new.id = accounts[i].id
            new.tint = accounts[i].tint
            accounts[i] = new
        } else {
            let used = Set(accounts.map(\.tint))
            new.tint = (0...).first { !used.contains($0) } ?? 0
            accounts.append(new)
        }
        current = new.id
        return new
    }

    public mutating func remove(_ id: UUID) {
        accounts.removeAll { $0.id == id }
        if current == id { current = accounts.first?.id }
    }
}
