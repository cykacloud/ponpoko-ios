import Demo
import Design
import Foundation
import GitLabAPI
import Observation
import SwiftUI
import UIKit
import Texts
import Vault

/// One open account: who it is, how to ask its server, what is kept from it.
@Observable
public final class Session: Identifiable {
    public let account: Account
    public let gitlab: GitLab
    public let live: Live
    /// To-dos waiting, for the tab's badge.
    public var waiting = 0
    /// The server no longer takes the token.
    public var signedOut = false
    /// Something changed here that lists elsewhere show: they load again when this moves.
    public var changes = 0
    public let desk: Desk
    public let post: Post
    public let offline: Offline
    @ObservationIgnored private let cache: Cache?
    @ObservationIgnored private var paths: [Int: String] = [:]

    public nonisolated var id: UUID { account.id }
    public var me: User { account.user }
    public var instance: Instance { account.instance }
    public var server: Server { account.server }
    public var canWrite: Bool { account.server.canWrite }

    /// What an account keeps on the device besides answers of its server.
    static func desk(_ id: UUID, in folder: URL) -> Shelf<[ChangeSet]> { Shelf("changes-" + id.uuidString, in: folder) }
    static func post(_ id: UUID, in folder: URL) -> Shelf<[Letter]> { Shelf("post-" + id.uuidString, in: folder) }

    init(_ account: Account, gitlab: GitLab, cache: Cache?, folder: URL) {
        self.account = account
        self.gitlab = gitlab
        self.cache = account.demo ? nil : cache
        live = Live(gitlab)
        // the demo forgets everything when the app is closed
        desk = Desk(account.demo ? nil : Self.desk(account.id, in: folder))
        post = Post(account.demo ? nil : Self.post(account.id, in: folder), gitlab)
        offline = Offline(Library(account: account.id, in: folder), gitlab)
    }

    func kept<A: Codable & Sendable>(_ key: String, as type: A.Type) async -> (A, Date)? { await Self.find(cache, key, id, type) }
    func keep(_ value: some Codable & Sendable, as key: String) { if let cache { Task { [id] in await Self.put(cache, value, key, id) } } }

    @concurrent private static func find<A: Codable & Sendable>(_ cache: Cache?, _ key: String, _ id: UUID, _ type: A.Type) async -> (A, Date)? {
        guard let found = await cache?.find(key, of: id), let value = try? JSONDecoder().decode(A.self, from: found.data) else { return nil }
        return (value, found.at)
    }
    @concurrent private static func put(_ cache: Cache, _ value: some Codable & Sendable, _ key: String, _ id: UUID) async {
        if let data = try? JSONEncoder().encode(value) { await cache.keep(data, as: key, of: id) }
    }

    /// GraphQL wants a project's path, and some answers bring only its number.
    public func path(of project: ProjectID) async throws -> String {
        guard let number = Int(project.raw) else { return project.raw }
        if let known = paths[number] { return known }
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace
        paths[number] = path
        return path
    }

    /// Asks how many to-dos wait: the header of a page of one says it.
    public func count() async {
        if let page = try? await gitlab.page(Calls.todos(), 1, size: 1), let total = page.total { waiting = total }
    }
}

/// The app's whole state: the accounts, the open one, and everything the person has set.
@Observable
public final class Workspace {
    public private(set) var book: AccountBook
    public private(set) var session: Session?
    public var preferences: Preferences { didSet { if preferences != oldValue { apply(); try? preferencesShelf.write(preferences) } } }
    /// Moves when the language changes: every screen is built again.
    public private(set) var words = 0
    /// A word at the foot of the screen that goes by itself.
    public var notice: Notice?

    @ObservationIgnored public let cache: Cache?
    @ObservationIgnored private let folder: URL
    @ObservationIgnored private let bookShelf: Shelf<AccountBook>
    @ObservationIgnored private let preferencesShelf: Shelf<Preferences>
    @ObservationIgnored private let keychain: Keychain

    public init(folder: URL = .applicationSupportDirectory.appending(path: "Ponpoko"), caches: URL = .cachesDirectory.appending(path: "Ponpoko")) {
        self.folder = folder
        bookShelf = Shelf("accounts", in: folder)
        preferencesShelf = Shelf("preferences", in: folder)
        keychain = Keychain()
        cache = Cache(file: caches.appending(path: "answers.sqlite"))
        book = bookShelf.read() ?? AccountBook()
        preferences = preferencesShelf.read() ?? Preferences()
        apply()
        open(book.open)
        if let cache { Task { await cache.trim() } }
    }

    private func apply() {
        let look = Look.shared
        look.accent = .named(preferences.accent)
        look.glow = preferences.glow
        look.compact = preferences.density == .compact
        look.code = .named(preferences.codeTheme)
        look.codeFace = CodeFace(rawValue: preferences.codeFace) ?? .jetbrains
        look.codeSize = preferences.codeSize
        look.codeWraps = preferences.codeWraps
        look.ligatures = preferences.ligatures
        Haptics.enabled = preferences.haptics
        if spoken != preferences.language || words == 0 {
            spoken = preferences.language
            T.use(preferences.language)
            words += 1
        }
    }
    @ObservationIgnored private var spoken: String?

    // MARK: accounts

    public func gitlab(for account: Account) -> GitLab? {
        if account.demo { return GitLab(account.instance, credential: nil, transport: Demo.shared) }
        guard let credential = keychain.credential(for: account.id) else { return nil }
        return GitLab(account.instance, credential: credential) { [keychain, id = account.id] new in try? keychain.save(new, for: id) }
    }

    public func open(_ account: Account?) {
        session?.desk.save()
        guard let account else { session = nil; return }
        let gitlab = gitlab(for: account)
        session = Session(account, gitlab: gitlab ?? GitLab(account.instance, credential: nil), cache: cache, folder: folder)
        // the Keychain was wiped, or the app came from a backup: the account stays, and its token is asked for again
        session?.signedOut = gitlab == nil
        if book.current != account.id { book.current = account.id; save() }
    }

    /// Checks the credential on its server, then keeps it.
    public func enter(_ instance: Instance, _ credential: Credential) async throws {
        let gitlab = GitLab(instance, credential: credential)
        async let me = gitlab.get(Calls.me)
        async let server = Server.ask(gitlab)
        let who = try await Account(instance: instance, user: me, server: server)
        // the account is kept only if its credential is
        var next = book
        let account = next.add(who)
        try keychain.save(credential, for: account.id)
        book = next
        save()
        open(account)
    }

    public func enterDemo() {
        let account = book.add(Account(instance: Demo.instance, user: Demo.me, server: Demo.server, demo: true))
        save()
        open(account)
    }

    public func leave(_ account: Account) {
        if case let .oauth(tokens)? = keychain.credential(for: account.id) {
            Task { await OAuth.revoke(tokens, at: account.instance) }
        }
        keychain.remove(account.id)
        if let cache { Task { await cache.forget(account.id) } }
        Session.desk(account.id, in: folder).remove()
        Session.post(account.id, in: folder).remove()
        Library(account: account.id, in: folder).removeAll()
        let wasOpen = session?.id == account.id
        book.remove(account.id)
        save()
        if wasOpen { open(book.open) }
    }

    /// The person's name and picture, and what the server can do, may have changed since sign-in.
    public func refresh() async {
        guard let session, !session.account.demo else { return }
        do {
            async let me = session.gitlab.get(Calls.me)
            async let server = Server.ask(session.gitlab)
            var account = session.account
            (account.user, account.server) = try await (me, server)
            session.signedOut = false
            guard account != session.account, let i = book.accounts.firstIndex(where: { $0.id == account.id }) else { return }
            book.accounts[i] = account
            save()
            if self.session === session, account.server != session.server { open(account) }
        } catch Failure.signedOut { session.signedOut = true } catch {}
    }

    private func save() { try? bookShelf.write(book) }

    // MARK: doing things

    /// Runs a change and says how it went. True when it worked.
    @discardableResult
    public func act(_ done: String? = nil, _ work: () async throws -> Void) async -> Bool {
        do {
            try await work()
            if let done { notice = Notice(done, .check, .good) }
            Haptics.done()
            return true
        } catch is CancellationError { return false } catch {
            notice = Notice((error as? Failure ?? .unreadable("\(error)")).words, .alertTriangle, .bad)
            Haptics.failed()
            return false
        }
    }
}

public struct Notice: Equatable, Identifiable {
    public enum Tone { case good, bad, plain }
    public let id = UUID()
    public var text: String
    public var icon: Icon
    public var tone: Tone
    public init(_ text: String, _ icon: Icon, _ tone: Tone = .plain) { self.text = text; self.icon = icon; self.tone = tone }
}

/// What has just happened, in a capsule at the top as the system does it. Stands over sheets and is never under the keyboard.
public struct Notices: View {
    public init() {}
    public var body: some View { Above(UIWindow.Level.normal.rawValue + 1) { NoticeView() } }
}

private struct NoticeView: View {
    @Environment(Workspace.self) private var work
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        VStack {
            if let notice = work.notice {
                HStack(spacing: 8) {
                    Image(icon: notice.icon).fontWeight(.semibold).foregroundStyle(notice.tone == .bad ? Theme.bad : notice.tone == .good ? Theme.ok : Theme.accent)
                    Text(notice.text).fontWeight(.medium).foregroundStyle(.primary).lineLimit(4)
                }
                .font(.subheadline)
                .padding(.horizontal, 20).padding(.vertical, 12)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                .padding(.horizontal, 20).padding(.top, 4)
                .accessibilityElement(children: .combine)
                .transition(still ? .opacity : .move(edge: .top).combined(with: .opacity))
                .task(id: notice.id) {
                    AccessibilityNotification.Announcement(notice.text).post()
                    try? await Task.sleep(for: .seconds(notice.tone == .bad ? 5 : 2.2))
                    if work.notice?.id == notice.id { work.notice = nil }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .animation(still ? .default : .bouncy(duration: 0.4), value: work.notice)
    }
}
