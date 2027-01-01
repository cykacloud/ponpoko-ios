import Demo
import Foundation
import GitLabAPI
import Observation
import Rounds
import Signs
import Texts
import Vault
import WatchConnectivity

/// The app on the watch: who is signed in, told by the phone, and a client for the one that is open. It asks the servers
/// itself; the phone is needed for a key, once, or every two hours when the sign-in was through a browser.
@Observable final class Band: NSObject {
    static let shared = Band()

    private(set) var roster: Roster
    /// Chosen on the watch; the phone's own choice otherwise.
    var chosen: UUID? { didSet { UserDefaults.standard.set(chosen?.uuidString, forKey: "account") } }
    /// Goes up with the language: what is on the screen is made anew.
    private(set) var turn = 0

    @ObservationIgnored private let shelf = Shelf<Roster>("roster", in: folder)
    @ObservationIgnored private var clients: [UUID: GitLab] = [:]
    @ObservationIgnored let glimpses = Glimpses(in: folder)
    private static let folder = URL.applicationSupportDirectory.appending(path: "Ponpoko")

    var account: Account? { roster.accounts.first { $0.id == chosen } ?? roster.accounts.first { $0.id == roster.open } ?? roster.accounts.first }

    override private init() {
        roster = shelf.read() ?? Roster(accounts: [], open: nil, accent: "indigo", language: nil)
        chosen = UserDefaults.standard.string(forKey: "account").flatMap(UUID.init)
        super.init()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demo") { roster = Roster(accounts: [Account(instance: Demo.instance, user: Demo.me, server: Demo.server, demo: true)], open: nil, accent: "indigo", language: nil) }
        #endif
        settle()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    private func settle() {
        Paint.shared.accent = .named(roster.accent)
        try? Tongues.here.choose(roster.language)
        Tongues.here.settle()
        turn += 1
    }

    fileprivate func take(_ new: Roster) {
        guard new != roster else { return }
        for gone in roster.accounts where !new.accounts.contains(where: { $0.id == gone.id }) { Keychain.shared.remove(gone.id); glimpses.forget(gone.id) }
        roster = new
        clients = [:]
        try? shelf.write(new)
        settle()
    }

    // MARK: keys

    /// The phone has to lend a key and isn't near.
    struct Away: Error {}

    func gitlab(_ account: Account) async throws -> GitLab {
        if let known = clients[account.id] { return known }
        let made: GitLab
        if account.demo { made = GitLab(account.instance, credential: nil, transport: Demo()) } else {
            if Keychain.shared.credential(for: account.id) == nil { try await Self.borrow(account.id) }
            let id = account.id
            made = GitLab(account.instance, credential: Keychain.shared.credential(for: id), kept: Kept(read: { Keychain.shared.credential(for: id) }, write: { _ in }, alone: { work in try await Self.borrow(id); try await work() }))
        }
        clients[account.id] = made
        return made
    }

    /// The server didn't take the key: it was changed on the phone.
    func drop(_ account: Account) { Keychain.shared.remove(account.id); clients[account.id] = nil }

    private nonisolated static func borrow(_ id: UUID) async throws {
        let session = WCSession.default
        // the link wakes up with the screen, and a little after it
        for _ in 0..<20 where session.activationState != .activated || !session.isReachable { try await Task.sleep(for: .milliseconds(150)) }
        guard session.isReachable else { throw Away() }
        let key = try await withCheckedThrowingContinuation { (go: CheckedContinuation<Credential?, any Error>) in
            session.sendMessage(Roster.ask(id)) { go.resume(returning: Roster.key(in: $0)) } errorHandler: { _ in go.resume(throwing: Away()) }
        }
        guard let key else { throw Failure.signedOut }
        try Keychain.shared.save(key, for: id)
    }

    /// Asks the server and keeps the answer. A key that is no longer good is asked for again, once.
    func fresh<V: Codable & Sendable>(_ part: Glimpses.Part, _ ask: @escaping @Sendable (GitLab) async throws -> V) async -> (value: V?, trouble: (any Error)?) {
        guard let account else { return (nil, nil) }
        do {
            let value = try await asking(account, ask)
            glimpses.keep(value, part, of: account.id)
            return (value, nil)
        } catch { return (glimpses.kept(part, of: account.id, as: V.self)?.value, error) }
    }
    func asking<V: Sendable>(_ account: Account, _ ask: @escaping @Sendable (GitLab) async throws -> V) async throws -> V {
        do { return try await ask(gitlab(account)) } catch Failure.signedOut { drop(account); return try await ask(gitlab(account)) }
    }
}

extension Band: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: (any Error)?) { heard(Roster(session.receivedApplicationContext)) }
    nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) { heard(Roster(context)) }
    /// A language that isn't built in comes as a file, signed by the site that made it.
    nonisolated func session(_ session: WCSession, didReceive file: WCSessionFile) {
        guard let lang = file.metadata?["language"] as? String, let data = try? Data(contentsOf: file.fileURL) else { return }
        _ = try? Tongues.here.keep(data, as: lang)
        Task { @MainActor in self.settle() }
    }
    private nonisolated func heard(_ roster: Roster?) { if let roster { Task { @MainActor in self.take(roster) } } }
}
