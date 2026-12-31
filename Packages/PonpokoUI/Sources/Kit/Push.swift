import Foundation
import GitLabAPI
import Observation
import Rounds
import Texts
import UIKit
import Vault

/// Pushes of GitLab itself. They reach this app only when three people agree: whoever signed it gave it the right to
/// receive them, that person's key lies on the server, and the server's administrator has switched them on. Everywhere
/// else the app goes on asking by itself, as it always did.
@Observable
public final class Push {
    public static let shared = Push()
    /// Servers that have taken this device. That they send anything is up to them.
    public private(set) var servers: Set<String> = []
    @ObservationIgnored private var token: String?
    @ObservationIgnored private var asked = false

    /// Apple is asked for the device's name once a launch, and says no when the signature has no right to it.
    public func settle(_ work: Workspace) async {
        guard work.preferences.notifies, work.courier.allowed == true, !candidates(work).isEmpty else { return }
        if token != nil { await register(work) } else if !asked { asked = true; UIApplication.shared.registerForRemoteNotifications() }
    }

    public func came(_ token: Data, _ work: Workspace) async {
        self.token = token.map { String(format: "%02x", $0) }.joined()
        await register(work)
    }

    /// One account of a server: a device belongs there to one person. The open one comes first.
    private func candidates(_ work: Workspace) -> [Account] {
        let all = [work.session?.account].compactMap(\.self) + work.book.accounts
        var seen: Set<String> = []
        return all.filter { !$0.demo && $0.server.has(.pushes) && $0.server.canWrite && seen.insert($0.instance.origin).inserted }
    }

    private func register(_ work: Workspace) async {
        guard let token else { return }
        let bundle = Bundle.main, version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        for account in candidates(work) {
            guard let gitlab = work.gitlab(for: account) else { continue }
            do {
                try await gitlab.run(Calls.push(to: token, sandbox: Self.sandbox, app: bundle.bundleIdentifier ?? "", version: version, language: T.locale.identifier))
                servers.insert(account.instance.origin)
            } catch Failure.offline { continue } catch { servers.remove(account.instance.origin) }
        }
    }

    /// The person has switched notifications off.
    public func stop(_ work: Workspace) async {
        for account in candidates(work) { if let gitlab = work.gitlab(for: account) { forget(account, gitlab) } }
    }

    /// The account is being left, or wants silence.
    func forget(_ account: Account, _ gitlab: GitLab) {
        guard let token, servers.remove(account.instance.origin) != nil else { return }
        Task { _ = try? await gitlab.run(Calls.noPush(to: token)) }
    }

    /// Which of Apple's two services the signature belongs to. A build from Apple itself carries no profile, and it is the real one.
    private static let sandbox: Bool = {
        guard let profile = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision").flatMap({ try? Data(contentsOf: $0) }) else {
            #if targetEnvironment(simulator)
            return true
            #else
            return false
            #endif
        }
        return Common.entitlements(profile)?["aps-environment"] as? String == "development"
    }()
}
