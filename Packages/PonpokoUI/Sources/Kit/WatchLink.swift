import Foundation
import GitLabAPI
import Texts
import Vault
import WatchConnectivity

/// The link to the watch. It is told who is signed in and how things look, and is lent a key when it asks for one. Keys go
/// only over the link between the two devices, as an answer: nothing of them waits in a queue or lies in a file.
public final class WatchLink: NSObject {
    private weak var work: Workspace?
    private var last: Roster?

    func serve(_ work: Workspace) {
        self.work = work
        guard WCSession.isSupported(), Bundle.main.url(forResource: "Watch", withExtension: nil) != nil else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// After every change of accounts, of the tint and of the language. The system keeps the last word for a watch that is away.
    func tell() {
        guard let work, WCSession.isSupported() else { return }
        let session = WCSession.default, tongues = Tongues.here
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        let new = Roster(accounts: work.book.accounts, open: work.book.current, accent: work.preferences.accent, language: tongues.chosen)
        guard new != last else { return }
        do { try session.updateApplicationContext(new.parcel); last = new } catch { return }
        if let lang = new.language, tongues.pack(lang) != nil, !session.outstandingFileTransfers.contains(where: { $0.file.metadata?["language"] as? String == lang }) {
            session.transferFile(tongues.file(lang), metadata: ["language": lang])
        }
    }

    private func lend(_ id: UUID) async -> Credential? {
        // the client that is already there: two of them would renew the same token at once
        guard let one = work?.everybody.first(where: { $0.id == id }), !one.account.demo else { return nil }
        return try? await one.gitlab.lent()
    }
}

extension WatchLink: WCSessionDelegate {
    public nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: (any Error)?) { Task { @MainActor in self.tell() } }
    /// The app was put on the watch, or taken off it: then it knows nothing again.
    public nonisolated func sessionWatchStateDidChange(_ session: WCSession) { Task { @MainActor in self.last = nil; self.tell() } }
    public nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    /// The person has put on another watch.
    public nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    public nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        nonisolated(unsafe) let reply = replyHandler
        guard let id = Roster.asked(message) else { return reply([:]) }
        Task { @MainActor in reply(Roster.answer(await self.lend(id))) }
    }
}
