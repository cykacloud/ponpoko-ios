import Foundation
import GitLabAPI
import Vault

/// The app as its other parts find it, widgets and the share sheet: who is signed in, how things look, and a client for
/// each account. They only read; the app writes.
public struct Outpost: Sendable {
    public let common: Common
    public let book: AccountBook
    public let preferences: Preferences
    public let glimpses: Glimpses

    /// nil without an App Group in the signature: then the parts of the app can't see each other at all.
    public init?(_ common: Common? = .shared) {
        guard let common else { return nil }
        self.common = common
        book = Shelf("accounts", in: common.folder).read() ?? AccountBook()
        preferences = Shelf("preferences", in: common.folder).read() ?? Preferences()
        glimpses = Glimpses(in: common.folder)
    }

    /// The one asked for, or the one open in the app.
    public func account(_ id: UUID?) -> Account? { id.flatMap { id in book.accounts.first { $0.id == id } } ?? book.open }

    /// nil when there is no credential, and for the demo, which lives inside the app only.
    public func gitlab(_ account: Account) -> GitLab? {
        guard !account.demo, let credential = Keychain.shared.credential(for: account.id) else { return nil }
        return GitLab(account.instance, credential: credential, kept: Kept(.shared, account.id, folder: common.folder))
    }

    public func questions(of account: UUID) -> [Question] { Question.shelf(account, in: common.folder).read() ?? [] }
    public func sieves(of account: UUID) -> [Sieve] { Sieve.shelf(account, in: common.folder).read() ?? [] }

    /// Asks, and falls back on what was kept. The demo has only what the app has left for it.
    public func look<V: Codable & Sendable>(_ part: Glimpses.Part, _ account: Account, _ ask: @Sendable (GitLab) async throws -> V) async -> (value: V?, at: Date?, failure: Failure?) {
        if account.demo { let old: Glimpses.Old<V>? = glimpses.kept(part, of: account.id); return (old?.value, .now, nil) }
        guard let gitlab = gitlab(account) else { return (nil, nil, .signedOut) }
        return await glimpses.fresh(part, of: account.id) { try await ask(gitlab) }
    }
}

/// Addresses the app opens itself with: from widgets, controls, notifications and shortcuts.
public enum Door: Hashable, Sendable {
    /// A page of GitLab, on one of the accounts.
    case page(URL, account: UUID?)
    case section(Preferences.Place, account: UUID?)
    case search
    case newIssue
    case question(UUID, account: UUID?)
    case filter(UUID, account: UUID?)

    /// The name of the app's windows; one of them may be opened at a door.
    public static let window = "main"
    /// A page of GitLab going from one device or window to another.
    public static let activity = "cloud.cyka.ponpoko.page"

    public var url: URL {
        var c = URLComponents()
        c.scheme = "ponpoko"
        func with(_ host: String, _ items: [String: String?]) -> URL {
            c.host = host
            let known = items.compactMap { k, v in v.map { URLQueryItem(name: k, value: $0) } }.sorted { $0.name < $1.name }
            if !known.isEmpty { c.queryItems = known }
            return c.url!
        }
        return switch self {
        case let .page(url, account): with("open", ["url": url.absoluteString, "account": account?.uuidString])
        case let .section(place, account): with("section", ["name": place.rawValue, "account": account?.uuidString])
        case .search: with("search", [:])
        case .newIssue: with("new-issue", [:])
        case let .question(id, account): with("question", ["id": id.uuidString, "account": account?.uuidString])
        case let .filter(id, account): with("filter", ["id": id.uuidString, "account": account?.uuidString])
        }
    }

    public init?(_ url: URL) {
        guard url.scheme == "ponpoko", let c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        func value(_ name: String) -> String? { c.queryItems?.first { $0.name == name }?.value }
        let account = value("account").flatMap(UUID.init)
        switch c.host {
        case "open": guard let page = value("url").flatMap(URL.init) else { return nil }; self = .page(page, account: account)
        case "section": guard let place = value("name").flatMap(Preferences.Place.init) else { return nil }; self = .section(place, account: account)
        case "search": self = .search
        case "new-issue": self = .newIssue
        case "question": guard let id = value("id").flatMap(UUID.init) else { return nil }; self = .question(id, account: account)
        case "filter": guard let id = value("id").flatMap(UUID.init) else { return nil }; self = .filter(id, account: account)
        default: return nil
        }
    }
}
