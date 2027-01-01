import Design
import Foundation
import GitLabAPI
import Network
import Observation
import Texts
import Vault

/// What is changed here and not committed yet, for every project of an account. Written down a moment after each change,
/// so nothing is lost when the app goes.
@Observable
public final class Desk {
    public private(set) var sets: [ChangeSet]
    @ObservationIgnored private let shelf: Shelf<[ChangeSet]>?
    @ObservationIgnored private var saving: Task<Void, Never>?

    init(_ shelf: Shelf<[ChangeSet]>?) { self.shelf = shelf; sets = shelf?.read() ?? [] }

    public var count: Int { sets.reduce(0) { $0 + $1.files.count } }
    public func set(_ project: String, _ branch: String) -> ChangeSet { sets.first { $0.project == project && $0.branch == branch } ?? ChangeSet(project: project, branch: branch) }

    @discardableResult
    public func change<A>(_ project: String, _ branch: String, _ edit: (inout ChangeSet) -> A) -> A {
        var set = set(project, branch)
        let out = edit(&set)
        put(set)
        return out
    }

    /// An empty one is no longer kept.
    public func put(_ set: ChangeSet) {
        var all = sets.filter { $0.id != set.id }
        if !set.isEmpty { all.insert(set, at: 0) }
        if all != sets { sets = all }
        saving?.cancel()
        saving = Task { guard (try? await Task.sleep(for: .milliseconds(400))) != nil else { return }; save() }
    }

    public func drop(_ set: ChangeSet) { sets.removeAll { $0.id == set.id }; save() }
    public func save() { saving?.cancel(); if sets.isEmpty { shelf?.remove() } else { try? shelf?.write(sets) } }
}

/// Comments and to-dos done without a connection. They go out by themselves when there is one.
@Observable
public final class Post {
    public private(set) var letters: [Letter]
    @ObservationIgnored private let shelf: Shelf<[Letter]>?
    @ObservationIgnored private let gitlab: GitLab
    @ObservationIgnored private var sending = false

    init(_ shelf: Shelf<[Letter]>?, _ gitlab: GitLab) { self.shelf = shelf; self.gitlab = gitlab; letters = shelf?.read() ?? [] }

    public func waiting(on subject: Calls.Subject, thread: String?) -> [Letter] {
        letters.filter { switch $0.what { case let .comment(on, t, _): on == subject && t == thread; case let .aside(on, _): on == subject && thread == nil; default: false } }
    }

    /// The end of a review: its comments going out, and its approval.
    public func ends(of subject: Calls.Subject) -> [Letter] {
        guard case let .mergeRequest(p, n) = subject else { return [] }
        return letters.filter { switch $0.what { case let .drafts(q, m), let .approve(q, m, _): p == q && n == m; default: false } }
    }

    public func leave(_ what: Letter.What) { letters.append(Letter(what)); save() }
    public func drop(_ letter: Letter) { letters.removeAll { $0.id == letter.id }; save() }

    /// In the order they were written. How many went out.
    @discardableResult
    public func send() async -> Int {
        guard !sending else { return 0 }
        sending = true
        defer { sending = false }
        var sent = 0
        for letter in letters where letter.refused == nil {
            do {
                try await letter.send(gitlab)
                letters.removeAll { $0.id == letter.id }
                sent += 1
            } catch Failure.offline { break } catch Failure.busy { break } catch Failure.signedOut { break } catch is CancellationError { break } catch {
                // no longer there, or not allowed any more: the person decides
                if let i = letters.firstIndex(where: { $0.id == letter.id }) { letters[i].refused = (error as? Failure)?.words ?? "\(error)" }
            }
            save()
        }
        return sent
    }

    private func save() { if letters.isEmpty { shelf?.remove() } else { try? shelf?.write(letters) } }
}

/// Whether there is a network at all, as the system sees it.
@Observable
public final class Reach {
    public static let shared = Reach()
    public private(set) var online = true
    /// The connection is paid for: a mobile network, or somebody's phone.
    public private(set) var dear = false
    @ObservationIgnored private let monitor = NWPathMonitor()
    private init() {
        #if DEBUG
        // the tests write without a connection this way
        if ProcessInfo.processInfo.arguments.contains("-offline") { online = false; return }
        #endif
        monitor.pathUpdateHandler = { path in
            let on = path.status == .satisfied, dear = path.isExpensive || path.isConstrained
            Task { @MainActor in if Reach.shared.online != on { Reach.shared.online = on }; if Reach.shared.dear != dear { Reach.shared.dear = dear } }
        }
        monitor.start(queue: .global(qos: .utility))
    }
}
