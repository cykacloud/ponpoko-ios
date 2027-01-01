import FileProvider
import Foundation
import GitLabAPI
import Observation
import Rounds
import Vault

/// The projects that stand in the system's Files. The app only says which; the extension answers the system.
@Observable public final class Drawers {
    public private(set) var all: [Drawer]
    /// A build without the extension, or without a folder in common with it, has no such thing.
    public let isThere: Bool
    @ObservationIgnored private let shelf: Shelf<[Drawer]>?

    init(_ common: Common?) {
        shelf = common.map { Drawer.shelf(in: $0.folder) }
        all = shelf?.read() ?? []
        isThere = shelf != nil && Bundle.main.builtInPlugInsURL.map { FileManager.default.fileExists(atPath: $0.appending(path: "Files.appex").path(percentEncoded: false)) } == true
    }

    /// The made-up GitLab lives in the app alone.
    public func serves(_ account: Account) -> Bool {
        #if DEBUG
        isThere
        #else
        isThere && !account.demo
        #endif
    }

    public func holds(_ project: Int, of account: UUID) -> Bool { all.contains { $0.project == project && $0.account == account } }

    public func put(_ project: Project, of account: UUID) throws {
        guard let branch = project.defaultBranch, !holds(project.id, of: account) else { return }
        guard all.count(where: { $0.account == account }) < Drawer.most else { throw Full() }
        keep(all + [Drawer(account: account, project: project.id, path: project.pathWithNamespace, name: project.name, branch: branch)])
    }
    public struct Full: Error {}

    public func take(_ project: Int, of account: UUID) { keep(all.filter { $0.project != project || $0.account != account }) }
    func forget(_ account: UUID) { keep(all.filter { $0.account != account }) }

    private func keep(_ new: [Drawer]) {
        guard new != all else { return }
        all = new
        try? shelf?.write(new)
        Task { await settle(Workspace.shared.book.accounts) }
    }

    /// One place in Files for every account that has something there, and a word to the system that it may have changed.
    public func settle(_ accounts: [Account]) async {
        guard isThere else { return }
        let wanted = accounts.filter { a in all.contains { $0.account == a.id } }
        let there = (try? await NSFileProviderManager.domains()) ?? []
        for domain in there where !wanted.contains(where: { $0.id.uuidString == domain.identifier.rawValue }) { try? await NSFileProviderManager.remove(domain) }
        for account in wanted {
            let domain = NSFileProviderDomain(identifier: NSFileProviderDomainIdentifier(account.id.uuidString), displayName: "\(account.user.username) – \(account.instance.name)")
            if !there.contains(where: { $0.identifier == domain.identifier }) { try? await NSFileProviderManager.add(domain) }
            try? await NSFileProviderManager(for: domain)?.signalEnumerator(for: .workingSet)
        }
    }
}
