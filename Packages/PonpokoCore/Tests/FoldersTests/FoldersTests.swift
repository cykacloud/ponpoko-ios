import Demo
import FileProvider
@testable import Folders
import Foundation
import GitLabAPI
import Rounds
import Testing

private final class Seen: NSObject, NSFileProviderEnumerationObserver, NSFileProviderChangeObserver, @unchecked Sendable {
    var items: [NSFileProviderItem] = [], gone: [String] = [], anchor: String?
    private let end: (Result<Void, Error>) -> Void
    init(_ end: @escaping (Result<Void, Error>) -> Void) { self.end = end }
    func didEnumerate(_ new: [any NSFileProviderItem]) { items += new }
    func finishEnumerating(upTo page: NSFileProviderPage?) { end(.success(())) }
    func finishEnumeratingWithError(_ error: any Error) { end(.failure(error)) }
    func didUpdate(_ new: [any NSFileProviderItem]) { items += new }
    func didDeleteItems(withIdentifiers all: [NSFileProviderItemIdentifier]) { gone += all.map(\.rawValue) }
    func finishEnumeratingChanges(upTo anchor: NSFileProviderSyncAnchor, moreComing: Bool) { self.anchor = String(decoding: anchor.rawValue, as: UTF8.self); end(.success(())) }
}

/// The extension asked as the system asks it. The simulator can't make the folders on its disk, so this is where it is seen.
@Suite struct FoldersTests {
    private let account = UUID()
    private func provider(_ drawers: [Int] = [101]) -> FolderProvider {
        let all = drawers.map { Drawer(account: account, project: $0, path: "hoshi/planetarium", name: "Planetarium", branch: "main") }
        return FolderProvider(domain: NSFileProviderDomain(identifier: .init(account.uuidString), displayName: "sora")) { Cabinet(GitLab(Demo.instance, credential: nil, transport: Demo(delay: .zero)), all) }
    }
    private func seen(_ ask: (Seen) -> Void) async throws -> Seen {
        var mine: Seen?
        let _: Void = try await withCheckedThrowingContinuation { go in let it = Seen { go.resume(with: $0) }; mine = it; ask(it) }
        return mine!
    }
    private func inside(_ p: FolderProvider, _ id: NSFileProviderItemIdentifier) async throws -> [String: NSFileProviderItem] {
        let list = try p.enumerator(for: id, request: NSFileProviderRequest())
        let all = try await seen { list.enumerateItems(for: $0, startingAt: NSFileProviderPage(NSFileProviderPage.initialPageSortedByName as Data)) }.items
        return Dictionary(uniqueKeysWithValues: all.map { ($0.filename, $0) })
    }

    @Test func leadsFromTheTopToAFile() async throws {
        let p = provider(), top = try await inside(p, .rootContainer)
        let project = try #require(top["Planetarium"])
        #expect(top.count == 1 && project.parentItemIdentifier == .rootContainer && project.contentType == .folder && project.capabilities?.contains(.allowsContentEnumerating) == true)
        let files = try await inside(p, project.itemIdentifier), readme = try #require(files["README.md"])
        #expect(files["Sources"]?.contentType == .folder && readme.parentItemIdentifier == project.itemIdentifier)
        #expect(readme.capabilities?.isDisjoint(with: [.allowsWriting, .allowsDeleting, .allowsRenaming]) == true)

        struct Brought: @unchecked Sendable { var url: URL; var item: NSFileProviderItem }
        let brought: Brought = try await withCheckedThrowingContinuation { go in
            _ = p.fetchContents(for: readme.itemIdentifier, version: nil, request: NSFileProviderRequest()) { url, item, error in if let url, let item { go.resume(returning: Brought(url: url, item: item)) } else { go.resume(throwing: error!) } }
        }
        let (url, item) = (brought.url, brought.item)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(try String(contentsOf: url, encoding: .utf8).contains("Planetarium"))
        // the same version as in the list, or the system would fetch it for ever
        #expect(item.itemVersion?.contentVersion == readme.itemVersion?.contentVersion && item.itemVersion?.metadataVersion == readme.itemVersion?.metadataVersion)
    }

    @Test func remembersWhereItWas() async throws {
        let list = try provider().enumerator(for: .workingSet, request: NSFileProviderRequest())
        let anchor = try #require(await withCheckedContinuation { go in list.currentSyncAnchor? { go.resume(returning: $0) } })
        #expect(anchor.rawValue.count < 500)
        let same = try await seen { list.enumerateChanges?(for: $0, from: anchor) }
        #expect(same.items.isEmpty && same.gone.isEmpty && same.anchor == String(decoding: anchor.rawValue, as: UTF8.self))
        // one more project was put there, and another was taken out
        let more = try await seen { list.enumerateChanges?(for: $0, from: NSFileProviderSyncAnchor(Data("7:abc".utf8))) }
        #expect(more.items.map(\.filename) == ["Planetarium"] && more.gone == ["7"])
    }

    @Test func changesNothing() async throws {
        let p = provider(), readme = try #require(try await inside(p, .init("101"))["README.md"])
        let refused: Error? = await withCheckedContinuation { go in _ = p.deleteItem(identifier: readme.itemIdentifier, baseVersion: NSFileProviderItemVersion(), options: [], request: NSFileProviderRequest()) { go.resume(returning: $0) } }
        #expect((refused as? NSFileProviderError)?.code == .deletionRejected)
        let written: Error? = await withCheckedContinuation { go in _ = p.modifyItem(readme, baseVersion: NSFileProviderItemVersion(), changedFields: .contents, contents: nil, options: [], request: NSFileProviderRequest()) { go.resume(returning: $3) } }
        #expect((written as? CocoaError)?.code == .fileWriteNoPermission)
        #expect(throws: CocoaError.self) { try p.enumerator(for: .trashContainer, request: NSFileProviderRequest()) }
    }

    @Test func saysWhatIsWrong() async throws {
        let p = provider([])
        do { _ = try await inside(p, .init("101/Sources")); Issue.record("a folder of nobody's") } catch { #expect((error as? NSFileProviderError)?.code == .noSuchItem) }
        let out = FolderProvider(domain: NSFileProviderDomain(identifier: .init("x"), displayName: "x")) { throw Failure.signedOut }
        do { _ = try await inside(out, .rootContainer); Issue.record("nobody is signed in") } catch { #expect((error as? NSFileProviderError)?.code == .notAuthenticated) }
    }
}
