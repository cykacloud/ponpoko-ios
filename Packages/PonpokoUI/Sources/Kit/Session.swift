import Demo
import Design
import Foundation
import GitLabAPI
import Observation
import Rounds
import SwiftUI
import UIKit
import Texts
import Vault

/// Which groups stand open in the tree of projects, which are kept at the top, and which list was looked at last.
public nonisolated struct Grounds: Codable, Sendable, Equatable {
    /// nil until the person has opened or closed something.
    public var open: Set<String>?
    public var pinned: [String] = []
    public var list: String?
    /// Pages opened last.
    public var visits: [Visit]?
    public init() {}
}

/// One open account: who it is, how to ask its server, what is kept from it.
@Observable
public final class Session: Identifiable {
    public internal(set) var account: Account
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
    @ObservationIgnored let authors = Authors()
    public let emoji: OwnEmoji
    /// Questions in GLQL the person keeps: cards of the home screen and widgets.
    public var questions: [Question] { didSet { if questions != oldValue { keepQuestions(); carry?(self) } } }
    @ObservationIgnored private let questionShelves: [Shelf<[Question]>]
    /// Filters the person has saved: cards of the home screen, tabs and widgets.
    public var sieves: [Sieve] { didSet { if sieves != oldValue { sieveShelves.forEach { try? $0.write(sieves) }; carry?(self) } } }
    @ObservationIgnored private let sieveShelves: [Shelf<[Sieve]>]
    /// Takes questions and filters to the person's other devices.
    @ObservationIgnored var carry: ((Session) -> Void)?
    /// How the person has left the tree of groups.
    public var grounds: Grounds { didSet { if grounds != oldValue { try? groundsShelf?.write(grounds) } } }
    @ObservationIgnored private let groundsShelf: Shelf<Grounds>?
    @ObservationIgnored private let cache: Cache?
    @ObservationIgnored private var paths: [Int: String] = [:]
    @ObservationIgnored private var turns: [String: Bool] = [:]
    /// When projects are frozen, by the time it was asked, and what had been changed by then.
    @ObservationIgnored var frost: [String: (Date, [Freeze])] = [:]
    @ObservationIgnored var frostAt = 0

    public nonisolated let id: UUID
    public var me: User { account.user }
    public var instance: Instance { account.instance }
    public var server: Server { account.server }
    public var canWrite: Bool { account.server.canWrite }

    /// What an account keeps on the device besides answers of its server.
    static func desk(_ id: UUID, in folder: URL) -> Shelf<[ChangeSet]> { Shelf("changes-" + id.uuidString, in: folder) }
    static func post(_ id: UUID, in folder: URL) -> Shelf<[Letter]> { Shelf("post-" + id.uuidString, in: folder) }
    static func grounds(_ id: UUID, in folder: URL) -> Shelf<Grounds> { Shelf("grounds-" + id.uuidString, in: folder) }

    init(_ account: Account, gitlab: GitLab, cache: Cache?, folder: URL, common: Common?) {
        self.account = account
        id = account.id
        self.gitlab = gitlab
        self.cache = account.demo ? nil : cache
        live = Live(gitlab)
        emoji = OwnEmoji(gitlab)
        // the demo forgets everything when the app is closed
        desk = Desk(account.demo ? nil : Self.desk(account.id, in: folder))
        post = Post(account.demo ? nil : Self.post(account.id, in: folder), gitlab)
        offline = Offline(Library(account: account.id, in: folder), gitlab, account)
        groundsShelf = account.demo ? nil : Self.grounds(account.id, in: folder)
        grounds = groundsShelf?.read() ?? Grounds()
        // the first is the one that is read, the second is for widgets
        questionShelves = [folder, common?.folder].compactMap(\.self).map { Question.shelf(account.id, in: $0) }
        questions = questionShelves[0].read() ?? (account.demo ? Self.samples : [])
        sieveShelves = [folder, common?.folder].compactMap(\.self).map { Sieve.shelf(account.id, in: $0) }
        sieves = sieveShelves[0].read() ?? (account.demo ? Self.filters : [])
    }

    private func keepQuestions() { questionShelves.forEach { try? $0.write(questions) } }

    /// What the demo starts with.
    private static let samples = [
        Question(id: UUID(uuidString: "0F0F0F0F-0000-4000-8000-000000000001")!, name: "Hoshi bugs", glql: GLQL("type = Issue AND state = opened AND label = ~\"type::bug\"", in: .group("hoshi"))),
    ]

    private static let filters: [Sieve] = {
        var next = Sieve(id: UUID(uuidString: "0F0F0F0F-0000-4000-8000-000000000002")!, name: "Up next", kind: .issue, realm: .space(.group("hoshi")))
        next.filter.labels = ["next"]
        return [next]
    }()

    /// The newest there is: what a screen saw last, or what was taken along with the project.
    func kept<A: Codable & Sendable>(_ key: String, as type: A.Type) async -> (A, Date)? {
        let seen = await Self.find(cache, key, id, type)
        guard let (answers, name) = offline.answers(to: key), let taken = await Self.find(answers, name, id, type), taken.1 > seen?.1 ?? .distantPast else { return seen }
        return taken
    }
    /// The issues and merge requests that came along with a project.
    public func taken(_ copy: Library.Copy) async -> ([Issue], [Brief]) {
        let space = Space.project(ProjectID(path: copy.project)), answers = offline.answers(to: Asked.issues(space, "opened"))?.0
        let issues = await Self.find(answers, Asked.issues(space, "opened"), id, Slice<Issue>.self), reviews = await Self.find(answers, Asked.reviews(space, "opened"), id, Slice<Brief>.self)
        return (issues?.0.items ?? [], reviews?.0.items ?? [])
    }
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
        if let known = paths[number] ?? offline.copies.first(where: { $0.number == number })?.project { return known }
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace
        paths[number] = path
        return path
    }

    /// The path of whatever a question is about; a group is known by its path already.
    public func way(to space: Space) async throws -> String { if let project = space.project { try await path(of: project) } else { space.raw } }

    /// Whether work here is planned in iterations: a paid tier has them, and not every team uses them. Asked once.
    public func iterates(in space: Space) async -> Bool? {
        guard server.enterprise, space != .instance else { return false }
        if let known = turns[space.key] { return known }
        do { turns[space.key] = try await !gitlab.iterations(in: space, path: way(to: space), state: "all").items.isEmpty } catch Failure.offline { return nil } catch is CancellationError { return nil } catch { turns[space.key] = false }
        return turns[space.key]
    }

    /// Whether merge requests go into the branches of a project one after another: a paid tier has it, and it is switched on by hand. Asked once.
    public func rides(in project: ProjectID) async -> Bool {
        guard server.enterprise else { return false }
        if let known = turns["train " + project.raw] { return known }
        guard let one = try? await gitlab.get(Calls.project(project)) else { return false }
        turns["train " + project.raw] = one.mergeTrainsEnabled == true
        return one.mergeTrainsEnabled == true
    }

    /// Whether a project counts what breaks in it. Only asking for one of them tells. Asked once.
    public func tracks(_ project: ProjectID) async -> Bool {
        if let known = turns["faults " + project.raw] { return known }
        do { turns["faults " + project.raw] = try await !gitlab.faults(path(of: project), first: 1).items.isEmpty } catch Failure.offline { return false } catch is CancellationError { return false } catch { turns["faults " + project.raw] = false }
        return turns["faults " + project.raw] ?? false
    }

    /// Asks how many to-dos wait: the header of a page of one says it.
    public func count() async {
        guard let page = try? await gitlab.page(Calls.todos(), 1, size: 1), let total = page.total else { return }
        waiting = total
        Workspace.shared.courier.counted(total, of: id)
    }
}

/// The app's whole state: the accounts, the open one, and everything the person has set.
@Observable
public final class Workspace {
    public private(set) var book: AccountBook
    public private(set) var session: Session?
    public var preferences: Preferences { didSet { if preferences != oldValue { apply(); try? preferencesShelf.write(preferences); mirror(); cloud.give(preferences) } } }
    /// A word at the foot of the screen that goes by itself.
    public var notice: Notice?
    /// Where a link, a widget, a notification or Siri wants to go. The open screen takes it from here.
    public var door: Door?
    /// The section the next account is to be opened on.
    public var lands: Preferences.Place?
    /// Somebody asked to add an account from a place that has no sheet for it.
    public var addsAccount = false

    @ObservationIgnored private var sides: [UUID: Session] = [:]
    /// The account a Focus of the system wants open, until the app is left.
    @ObservationIgnored private var focusing: UUID?
    @ObservationIgnored public let cache: Cache?
    @ObservationIgnored private let folder: URL
    @ObservationIgnored private let bookShelf: Shelf<AccountBook>
    @ObservationIgnored private let preferencesShelf: Shelf<Preferences>
    @ObservationIgnored private let keychain = Keychain.shared
    /// What widgets see of the app; nil without a group in the signature.
    @ObservationIgnored public let common = Common.shared
    /// What is asked for while nobody looks: news and pipelines that are followed.
    public let courier: Courier
    /// Between this device and the person's others.
    public let cloud = Cloud()
    /// What stands in the system's Files.
    public let drawers: Drawers
    /// To the app on the watch.
    public let wrist = WatchLink()

    /// One for the whole app: a widget's button or a shortcut can wake it without any window.
    public static let shared = Workspace()

    init(folder: URL = .applicationSupportDirectory.appending(path: "Ponpoko"), caches: URL = .cachesDirectory.appending(path: "Ponpoko")) {
        self.folder = folder
        bookShelf = Shelf("accounts", in: folder)
        preferencesShelf = Shelf("preferences", in: folder)
        keychain.gather()
        courier = Courier(Shelf("memory", in: folder))
        drawers = Drawers(common)
        cache = Cache(file: caches.appending(path: "answers.sqlite"))
        var kept = bookShelf.read() ?? AccountBook()
        // the demo's server is this app itself, so what it can do comes with the version
        for i in kept.accounts.indices where kept.accounts[i].demo { kept.accounts[i].server = Demo.server }
        book = kept
        preferences = preferencesShelf.read() ?? Preferences()
        apply()
        open(book.open)
        mirror()
        cloud.serve(self)
        wrist.serve(self)
        if let cache { Task { await cache.trim() } }
    }

    private func apply() {
        let look = Look.shared
        look.accent = .named(preferences.accent)
        look.glow = preferences.glow
        look.compact = preferences.density == .compact
        look.code = .named(preferences.codeTheme, own: preferences.ownThemes)
        look.code.distinct = preferences.distinct
        look.splits = preferences.splits
        look.indent = preferences.indent
        look.invisibles = preferences.invisibles
        look.numbers = preferences.numbers
        look.exactDates = preferences.exactDates
        Pictures.shared.when = preferences.pictures
        look.codeFace = CodeFace(rawValue: preferences.codeFace) ?? .jetbrains
        look.codeSize = preferences.codeSize
        look.codeWraps = preferences.codeWraps
        look.ligatures = preferences.ligatures
        Haptics.enabled = preferences.haptics
    }

    // MARK: accounts

    #if DEBUG
    /// The demo as it is in a tunnel: `-cut` at launch, for scripts/taps.sh.
    private struct Tunnel: Transport {
        func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) { throw Failure.offline }
        func download(_ request: URLRequest) async throws -> (URL, HTTPURLResponse) { throw Failure.offline }
    }
    #endif

    public func gitlab(for account: Account) -> GitLab? {
        #if DEBUG
        if account.demo, ProcessInfo.processInfo.arguments.contains("-cut") { return GitLab(account.instance, credential: nil, transport: Tunnel()) }
        #endif
        if account.demo { return GitLab(account.instance, credential: nil, transport: account.instance == Demo.instance ? Demo.shared : Demo.neighbour) }
        guard let credential = keychain.credential(for: account.id) else { return nil }
        return GitLab(account.instance, credential: credential, kept: Kept(keychain, account.id, folder: common?.folder))
    }

    public func open(_ account: Account?) {
        session?.desk.save()
        guard let account else { session = nil; return }
        sides[account.id] = nil
        let new = made(account)
        cloud.open(new)
        new.carry = { [cloud] in cloud.give($0) }
        session = new
        if book.current != account.id { book.current = account.id; save() }
    }

    /// A Focus of the system has begun with this account, or ended. Nobody's work is taken from under their fingers: with
    /// the app on the screen the accounts change once it is left.
    public func focused(on account: UUID?) {
        focusing = courier.focused(on: account, open: session?.id)
        if UIApplication.shared.applicationState != .active { settleFocus() }
    }
    public func settleFocus() {
        guard let next = focusing.flatMap({ id in book.accounts.first { $0.id == id } }) else { return }
        focusing = nil
        open(next)
    }

    private func made(_ account: Account) -> Session {
        let gitlab = gitlab(for: account)
        let session = Session(account, gitlab: gitlab ?? GitLab(account.instance, credential: nil), cache: cache, folder: folder, common: common)
        // the Keychain was wiped, or the app came from a backup: the account stays, and its token is asked for again
        session.signedOut = gitlab == nil
        return session
    }

    /// The open account and all the others, each ready to be asked: for what shows them together.
    public var everybody: [Session] {
        guard let session else { return [] }
        return [session] + book.accounts.filter { $0.id != session.id }.map { a in
            if let known = sides[a.id], known.account == a { return known }
            let new = made(a)
            sides[a.id] = new
            return new
        }
    }

    /// How many to-dos wait where the inbox looks.
    public var waiting: Int { preferences.allInboxes ? everybody.reduce(0) { $0 + $1.waiting } : session?.waiting ?? 0 }
    public func count() async {
        await withTaskGroup { group in for one in (preferences.allInboxes ? everybody : [session].compactMap(\.self)) { group.addTask { await one.count() } } }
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

    #if DEBUG
    /// A second made-up account, for what shows several of them.
    public func enterNeighbour() {
        let open = session?.account
        _ = book.add(Account(instance: Demo.neighbouring, user: Demo.me, server: Demo.server, demo: true))
        save()
        self.open(open)
    }
    public func leaveNeighbour() {
        guard let other = book.accounts.first(where: { $0.instance == Demo.neighbouring }) else { return }
        preferences.allInboxes = false
        leave(other)
    }
    #endif

    public func enterDemo() {
        let account = book.add(Account(instance: Demo.instance, user: Demo.me, server: Demo.server, demo: true))
        save()
        open(account)
    }

    public func leave(_ account: Account) {
        // with the token that is about to be thrown away
        if let gitlab = gitlab(for: account) { Push.shared.forget(account, gitlab) }
        if case let .oauth(tokens)? = keychain.credential(for: account.id) {
            Task { await OAuth.revoke(tokens, at: account.instance) }
        }
        keychain.remove(account.id)
        if let cache { Task { await cache.forget(account.id) } }
        sides[account.id] = nil
        Session.desk(account.id, in: folder).remove()
        Session.post(account.id, in: folder).remove()
        Session.grounds(account.id, in: folder).remove()
        Library(account: account.id, in: folder).removeAll()
        for place in [folder, common?.folder].compactMap(\.self) { Question.shelf(account.id, in: place).remove(); Sieve.shelf(account.id, in: place).remove() }
        if let common { Glimpses(in: common.folder).forget(account.id) }
        courier.forget(account.id)
        drawers.forget(account.id)
        Finder.forget(account.id)
        Pictures.shared.empty()
        let wasOpen = session?.id == account.id
        book.remove(account.id)
        save()
        if wasOpen { open(book.open) }
    }

    /// The person has changed something of themselves here.
    public func renew(_ me: User, in session: Session) {
        session.account.user = me
        guard let i = book.accounts.firstIndex(where: { $0.id == session.id }) else { return }
        book.accounts[i].user = me
        save()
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
            if self.session === session, account.server != session.server { open(account) } else { session.account = account }
        } catch Failure.signedOut { session.signedOut = true } catch {}
    }

    /// Signed in through the browser: such an access renews itself.
    public func signsInByBrowser(_ account: Account) -> Bool { if case .oauth? = keychain.credential(for: account.id) { true } else { false } }

    /// A new token in place of the open account's, good until `day`. The old one is gone the moment the server answers, so
    /// the new one is kept before anything else is done.
    public func lengthen(until day: String) async throws {
        guard let session else { return }
        let new = try await session.gitlab.get(Calls.renewToken(until: day))
        guard let secret = new.token, !secret.isEmpty else { throw Failure.unreadable("a renewed token without its secret") }
        var account = session.account
        account.server.expires = new.expiresAt
        if !account.demo { try keychain.save(.token(secret), for: account.id) }
        if let i = book.accounts.firstIndex(where: { $0.id == account.id }) { book.accounts[i] = account; save() }
        open(account)
    }

    private func save() { try? bookShelf.write(book); mirror() }

    /// The parts of the app that run apart from it read copies: the app's own files stay with it, whatever happens to the group.
    private func mirror() {
        wrist.tell()
        guard let common else { return }
        try? Shelf<AccountBook>("accounts", in: common.folder).write(book)
        try? Shelf<Preferences>("preferences", in: common.folder).write(preferences)
    }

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
