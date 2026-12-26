import CoreSpotlight
import Foundation
import GitLabAPI
import Rounds
import UniformTypeIdentifiers
import Vault

/// Names of what a person works with, in the system's own search. Only names, and only on this device.
public enum Finder {
    public struct Thing: Hashable, Sendable {
        var url: String
        var title: String
        var about: String
        var words: [String]
        public init(_ p: Project) { url = p.webUrl; title = p.name; about = p.pathWithNamespace; words = p.pathWithNamespace.split(separator: "/").map(String.init) }
        public init(_ i: Issue) { url = i.webUrl; title = i.title; about = i.references?.full ?? "#\(i.iid)"; words = ["#\(i.iid)", String(i.iid)] }
        public init(_ b: Brief) { url = b.webUrl; title = b.title; about = "\(b.project)!\(b.iid)"; words = ["!\(b.iid)", String(b.iid)] }
    }

    private static var kept: Set<String> = []

    /// The demo has nothing to be found outside of it.
    public static func keep(_ things: [Thing], _ session: Session) {
        let preferences = Workspace.shared.preferences, account = session.id
        guard preferences.searchable, !preferences.hides, !session.account.demo else { return }
        let new = things.filter { !kept.contains($0.url + $0.title) }
        guard !new.isEmpty else { return }
        kept.formUnion(new.map { $0.url + $0.title })
        let items = new.compactMap { t -> CSSearchableItem? in
            guard let url = URL(string: t.url) else { return nil }
            let about = CSSearchableItemAttributeSet(contentType: .content)
            about.title = t.title
            about.contentDescription = t.about
            about.keywords = t.words
            let item = CSSearchableItem(uniqueIdentifier: Door.page(url, account: account).url.absoluteString, domainIdentifier: account.uuidString, attributeSet: about)
            item.expirationDate = Date(timeIntervalSinceNow: 60 * 86400)
            return item
        }
        CSSearchableIndex.default().indexSearchableItems(items) { _ in }
    }

    public static func forget(_ account: UUID) { CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [account.uuidString]) { _ in }; kept = [] }
    public static func forgetAll() { CSSearchableIndex.default().deleteAllSearchableItems { _ in }; kept = [] }
}
