// a watch has no Files
#if !os(watchOS)
import Demo
import FileProvider
import GitLabAPI
import Rounds
import UniformTypeIdentifiers
import Vault

/// Repositories in the system's Files: a folder for every project chosen in the app, for reading. The system asks for a
/// folder when it is opened and for a file when it is needed, and keeps what it was given by itself.
/// It holds nothing that changes: the system may ask from any thread.
open class FolderProvider: NSObject, NSFileProviderReplicatedExtension, @unchecked Sendable {
    private let domain: NSFileProviderDomain
    private let own: (@Sendable () throws -> Cabinet)?
    public required init(domain: NSFileProviderDomain) { self.domain = domain; own = nil }
    /// With a cabinet of one's own, for the tests.
    init(domain: NSFileProviderDomain, cabinet: @escaping @Sendable () throws -> Cabinet) { self.domain = domain; own = cabinet }
    public func invalidate() {}

    /// Read anew every time: who is signed in and what is chosen are changed by the app.
    private var cabinet: Cabinet {
        get throws {
            if let own { return try own() }
            guard let id = UUID(uuidString: domain.identifier.rawValue), let outpost = Outpost(), let account = outpost.book.accounts.first(where: { $0.id == id }) else { throw Failure.signedOut }
            let drawers = (Drawer.shelf(in: outpost.common.folder).read() ?? []).filter { $0.account == id }
            #if DEBUG
            if account.demo { return Cabinet(GitLab(account.instance, credential: nil, transport: Demo()), drawers) }
            #endif
            guard let gitlab = outpost.gitlab(account) else { throw Failure.signedOut }
            return Cabinet(gitlab, drawers)
        }
    }

    public func item(for identifier: NSFileProviderItemIdentifier, request: NSFileProviderRequest, completionHandler: @escaping (NSFileProviderItem?, Error?) -> Void) -> Progress {
        if identifier == .rootContainer { completionHandler(Top(name: domain.displayName), nil); return Progress() }
        let done = Once(completionHandler)
        return run { [self] in done.value(Item(try await cabinet.thing(named(identifier))), nil) } failed: { done.value(nil, $0) }
    }

    public func fetchContents(for identifier: NSFileProviderItemIdentifier, version: NSFileProviderItemVersion?, request: NSFileProviderRequest, completionHandler: @escaping (URL?, NSFileProviderItem?, Error?) -> Void) -> Progress {
        let done = Once(completionHandler)
        return run { [self] in
            let (cabinet, name) = (try cabinet, try named(identifier))
            async let thing = cabinet.thing(name)
            let file = try await cabinet.contents(name)
            do { done.value(file, Item(try await thing), nil) } catch { try? FileManager.default.removeItem(at: file); throw error }
        } failed: { done.value(nil, nil, $0) }
    }

    public func enumerator(for container: NSFileProviderItemIdentifier, request: NSFileProviderRequest) throws -> NSFileProviderEnumerator {
        switch container {
        case .rootContainer, .workingSet: Lister(.top(container == .workingSet)) { [self] in try cabinet }
        // nothing is ever thrown away here
        case .trashContainer: throw CocoaError(.featureUnsupported)
        default: Lister(.folder(try named(container))) { [self] in try cabinet }
        }
    }

    // MARK: only for reading

    public func createItem(basedOn template: NSFileProviderItem, fields: NSFileProviderItemFields, contents: URL?, options: NSFileProviderCreateItemOptions, request: NSFileProviderRequest, completionHandler: @escaping (NSFileProviderItem?, NSFileProviderItemFields, Bool, Error?) -> Void) -> Progress {
        completionHandler(nil, [], false, CocoaError(.fileWriteNoPermission)); return Progress()
    }
    public func modifyItem(_ item: NSFileProviderItem, baseVersion: NSFileProviderItemVersion, changedFields: NSFileProviderItemFields, contents: URL?, options: NSFileProviderModifyItemOptions, request: NSFileProviderRequest, completionHandler: @escaping (NSFileProviderItem?, NSFileProviderItemFields, Bool, Error?) -> Void) -> Progress {
        // a mark or the date of the last opening is the device's own and goes nowhere
        if changedFields.isDisjoint(with: [.contents, .filename, .parentItemIdentifier]) { completionHandler(item, [], false, nil) } else { completionHandler(nil, [], false, CocoaError(.fileWriteNoPermission)) }
        return Progress()
    }
    public func deleteItem(identifier: NSFileProviderItemIdentifier, baseVersion: NSFileProviderItemVersion, options: NSFileProviderDeleteItemOptions, request: NSFileProviderRequest, completionHandler: @escaping (Error?) -> Void) -> Progress {
        completionHandler(NSError.fileProviderErrorForRejectedDeletion(of: Kept(identifier))); return Progress()
    }

    private func named(_ identifier: NSFileProviderItemIdentifier) throws -> Cabinet.Name { if let name = Cabinet.Name(identifier.rawValue) { name } else { throw NSFileProviderError(.noSuchItem) } }
}

/// What a folder holds, or everything that was looked at.
private final class Lister: NSObject, NSFileProviderEnumerator {
    enum Place { case top(_ all: Bool), folder(Cabinet.Name) }
    private let place: Place
    private let cabinet: @Sendable () throws -> Cabinet
    private let tasks = Tasks()
    init(_ place: Place, _ cabinet: @escaping @Sendable () throws -> Cabinet) { self.place = place; self.cabinet = cabinet }
    func invalidate() { tasks.stop() }

    /// A project stands for its own folders; the top and the working set are about all of them.
    private var project: Int? { if case let .folder(name) = place { name.project } else { nil } }

    func enumerateItems(for observer: NSFileProviderEnumerationObserver, startingAt page: NSFileProviderPage) {
        let observer = Once(observer), (place, cabinet) = (place, cabinet), number = Int(String(decoding: page.rawValue, as: UTF8.self)) ?? 1
        tasks.run {
            switch place {
            case .top: observer.value.didEnumerate(try cabinet().top.map(Item.init)); observer.value.finishEnumerating(upTo: nil)
            case let .folder(name):
                let (things, next) = try await cabinet().inside(name, page: number)
                observer.value.didEnumerate(things.map(Item.init)); observer.value.finishEnumerating(upTo: next.map { NSFileProviderPage(Data(String($0).utf8)) })
            }
        } failed: { observer.value.finishEnumeratingWithError($0) }
    }

    func currentSyncAnchor(completionHandler: @escaping (NSFileProviderSyncAnchor?) -> Void) {
        let done = Once(completionHandler), (project, cabinet) = (project, cabinet)
        tasks.run { done.value(NSFileProviderSyncAnchor(Data(try await cabinet().mark(only: project).utf8))) } failed: { _ in done.value(nil) }
    }

    func enumerateChanges(for observer: NSFileProviderChangeObserver, from anchor: NSFileProviderSyncAnchor) {
        let observer = Once(observer), (project, cabinet) = (project, cabinet), old = String(decoding: anchor.rawValue, as: UTF8.self)
        tasks.run {
            let cabinet = try cabinet(), new = try await cabinet.mark(old, only: project)
            if new != old {
                guard let (fresh, gone) = try await cabinet.changes(from: old, to: new) else { throw NSFileProviderError(.syncAnchorExpired) }
                observer.value.didUpdate(fresh.map(Item.init)); observer.value.didDeleteItems(withIdentifiers: gone.map { NSFileProviderItemIdentifier($0.raw) })
            }
            observer.value.finishEnumeratingChanges(upTo: NSFileProviderSyncAnchor(Data(new.utf8)), moreComing: false)
        } failed: { observer.value.finishEnumeratingWithError($0) }
    }
}

// MARK: what the system is told of a thing

private final class Item: NSObject, NSFileProviderItem {
    private let thing: Cabinet.Thing
    init(_ thing: Cabinet.Thing) { self.thing = thing }
    var itemIdentifier: NSFileProviderItemIdentifier { NSFileProviderItemIdentifier(thing.name.raw) }
    var parentItemIdentifier: NSFileProviderItemIdentifier { thing.name.parent.map { NSFileProviderItemIdentifier($0.raw) } ?? .rootContainer }
    var filename: String { thing.title }
    var contentType: UTType { thing.isFolder ? .folder : UTType(filenameExtension: (thing.title as NSString).pathExtension) ?? .data }
    var capabilities: NSFileProviderItemCapabilities {
        if thing.isFolder { return [.allowsReading, .allowsContentEnumerating] }
        #if os(iOS)
        // a file that was fetched may go again when there is no room
        return [.allowsReading, .allowsEvicting]
        #else
        return .allowsReading
        #endif
    }
    var itemVersion: NSFileProviderItemVersion { NSFileProviderItemVersion(contentVersion: Data(thing.version.utf8), metadataVersion: Data(thing.title.utf8)) }
}
private final class Top: NSObject, NSFileProviderItem {
    let filename: String
    init(name: String) { filename = name }
    var itemIdentifier: NSFileProviderItemIdentifier { .rootContainer }
    var parentItemIdentifier: NSFileProviderItemIdentifier { .rootContainer }
    var contentType: UTType { .folder }
    var capabilities: NSFileProviderItemCapabilities { [.allowsReading, .allowsContentEnumerating] }
    var itemVersion: NSFileProviderItemVersion { NSFileProviderItemVersion(contentVersion: Data("top".utf8), metadataVersion: Data(filename.utf8)) }
}
/// A thing somebody tried to delete: only its name is known, and the system puts it back.
private final class Kept: NSObject, NSFileProviderItem {
    let itemIdentifier: NSFileProviderItemIdentifier
    init(_ id: NSFileProviderItemIdentifier) { itemIdentifier = id }
    private var name: Cabinet.Name? { Cabinet.Name(itemIdentifier.rawValue) }
    var parentItemIdentifier: NSFileProviderItemIdentifier { name?.parent.map { NSFileProviderItemIdentifier($0.raw) } ?? .rootContainer }
    var filename: String { name?.path.split(separator: "/").last.map(String.init) ?? itemIdentifier.rawValue }
}

// MARK: between the system's calls and async

/// The system's handlers come from before Swift knew of threads; each is called once, from wherever the answer came.
private struct Once<Value>: @unchecked Sendable { let value: Value; init(_ value: Value) { self.value = value } }

private final class Tasks: @unchecked Sendable {
    private let lock = NSLock()
    private var all: [UUID: Task<Void, Never>] = [:]
    func run(_ work: @escaping @Sendable () async throws -> Void, failed: @escaping @Sendable (Error) -> Void) {
        let id = UUID()
        lock.withLock { all[id] = Task { do { try await work() } catch { failed(Self.told(error)) }; self.lock.withLock { self.all[id] = nil } } }
    }
    func stop() { lock.withLock { all.values.forEach { $0.cancel() }; all = [:] } }

    /// Files has its own words for what goes wrong, and knows when to try again.
    static func told(_ error: Error) -> Error {
        if error is NSFileProviderError || error is CocoaError { return error }
        return switch error {
        case Failure.signedOut, Failure.forbidden: NSFileProviderError(.notAuthenticated)
        case Failure.notFound: NSFileProviderError(.noSuchItem)
        case is CancellationError: CocoaError(.userCancelled)
        default: NSFileProviderError(.serverUnreachable)
        }
    }
}
private func run(_ work: @escaping @Sendable () async throws -> Void, failed: @escaping @Sendable (Error) -> Void) -> Progress {
    let progress = Progress(totalUnitCount: 1)
    let task = Task { do { try await work(); progress.completedUnitCount = 1 } catch { failed(Tasks.told(error)) } }
    progress.cancellationHandler = { task.cancel() }
    return progress
}
#endif
