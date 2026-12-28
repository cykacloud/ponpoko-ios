import Design
import Foundation
import GitLabAPI
import Observation
import SwiftUI
import Texts

/// One answer of the server: first the one kept from last time, then the fresh one.
@Observable
public final class Loaded<Value: Codable & Sendable> {
    public var value: Value?
    public private(set) var failure: Failure?
    public private(set) var busy = false
    /// When the shown answer is an old one, its time.
    public private(set) var from: Date?
    @ObservationIgnored private var turn = 0

    public init() {}

    /// `key` nil: not kept.
    public func load(_ key: String?, _ session: Session, _ ask: (GitLab) async throws -> Value) async {
        turn += 1
        let mine = turn
        busy = true
        defer { if mine == turn { busy = false } }
        if value == nil, let key, let (old, at) = await session.kept(key, as: Value.self), mine == turn, value == nil { (value, from) = (old, at) }
        do {
            let new = try await ask(session.gitlab)
            guard mine == turn else { return }
            (value, from, failure) = (new, nil, nil)
            if let key { session.keep(new, as: key) }
        } catch is CancellationError {} catch {
            guard mine == turn else { return }
            failure = error as? Failure ?? .unreadable("\(error)")
            if failure == .signedOut { session.signedOut = true }
        }
    }
}

/// A list that grows as it is scrolled.
@Observable
public final class Pages<Item: Codable & Sendable & Identifiable> where Item.ID: Sendable {
    public var items: [Item] = []
    public private(set) var next: String?
    public private(set) var failure: Failure?
    public private(set) var busy = false
    public private(set) var asked = false
    public private(set) var from: Date?
    @ObservationIgnored private var turn = 0
    @ObservationIgnored private var fetch: ((String?) async throws -> Slice<Item>)?

    public init() {}

    /// `key` nil: not kept, as with search.
    public func load(_ key: String?, _ session: Session, _ ask: @escaping (GitLab, String?) async throws -> Slice<Item>) async {
        turn += 1
        let mine = turn
        fetch = { [gitlab = session.gitlab] in try await ask(gitlab, $0) }
        busy = true
        defer { if mine == turn { busy = false } }
        if !asked, let key, let (old, at) = await session.kept(key, as: Slice<Item>.self), mine == turn { (items, from) = (old.items, at) }
        do {
            let page = try await ask(session.gitlab, nil)
            guard mine == turn else { return }
            (items, next, from, failure, asked) = (page.items, page.next, nil, nil, true)
            if let key { session.keep(page, as: key) }
        } catch is CancellationError {} catch {
            guard mine == turn else { return }
            failure = error as? Failure ?? .unreadable("\(error)")
            asked = true
            if failure == .signedOut { session.signedOut = true }
        }
    }

    public func more() async {
        guard let next, let fetch, !busy else { return }
        let mine = turn
        busy = true
        defer { if mine == turn { busy = false } }
        guard let page = try? await fetch(next), mine == turn else { return }
        // something new at the top moves everything down, and the same item comes again on the next page
        let known = Set(items.map(\.id))
        items += page.items.filter { !known.contains($0.id) }
        self.next = page.next
    }

    /// Another question altogether: what is shown answers the old one.
    public func clear() { (items, next, failure, asked, from) = ([], nil, nil, false, nil) }
}

/// What a screen shows while there is no value, when there is none, and over an old one.
public struct Showing<Value: Codable & Sendable, Content: View>: View {
    var loaded: Loaded<Value>
    var retry: () async -> Void
    var content: Content?

    /// The content is made right here, in the body of the screen that asks: made later it would be drawn without the
    /// screen's own state being watched, and stay as it was when that changes.
    public init(_ loaded: Loaded<Value>, retry: @escaping () async -> Void, @ViewBuilder content: (Value) -> Content) {
        self.loaded = loaded
        self.retry = retry
        self.content = loaded.value.map(content)
    }

    public var body: some View {
        if let content {
            content
        } else if let failure = loaded.failure, !loaded.busy {
            ScrollView { Trouble(failure, retry: retry).padding(.top, 80) }.background { Backdrop() }
        } else {
            ProgressView().controlSize(.large).frame(maxWidth: .infinity, maxHeight: .infinity).background { Backdrop() }
        }
    }
}

public struct Trouble: View {
    var failure: Failure
    var retry: () async -> Void
    @State private var trying = false
    public init(_ failure: Failure, retry: @escaping () async -> Void) { self.failure = failure; self.retry = retry }

    public var body: some View {
        Blank(failure.icon, failure.title, failure.words) {
            Button { trying = true; Task { await retry(); trying = false } } label: {
                if trying { ProgressView() } else { Label(T.commonRetry, .refresh) }
            }
            .softButton()
            .disabled(trying)
        }
    }
}

/// The foot of a growing list, and what stands in an empty one.
public struct ListEnd<Item: Codable & Sendable & Identifiable, Empty: View>: View where Item.ID: Sendable {
    var pages: Pages<Item>
    var retry: () async -> Void
    var empty: Empty
    public init(_ pages: Pages<Item>, retry: @escaping () async -> Void, @ViewBuilder empty: () -> Empty) { self.pages = pages; self.retry = retry; self.empty = empty() }

    public var body: some View {
        if pages.items.isEmpty {
            if let failure = pages.failure, !pages.busy { Trouble(failure, retry: retry) } else if pages.asked, !pages.busy { empty } else { Skeleton() }
        } else if pages.next != nil {
            ProgressView().frame(maxWidth: .infinity).listRowBackground(Color.clear).listRowSeparator(.hidden)
                .id(pages.items.count)
                .task { await pages.more() }
        }
    }
}

/// Rows that are on their way.
public struct Skeleton: View {
    var rows: Int
    public init(rows: Int = 6) { self.rows = rows }
    public var body: some View {
        ForEach(0..<rows, id: \.self) { i in
            VStack(alignment: .leading, spacing: 8) {
                Text(String(repeating: "m", count: 14 + i * 7 % 12)).font(.body)
                Text(String(repeating: "m", count: 20 + i * 5 % 9)).font(.caption)
            }
            .redacted(reason: .placeholder)
            .opacity(0.6)
            .accessibilityHidden(true)
        }
    }
}

/// Said over what was kept from last time when the server didn't answer.
public struct OldNote: View {
    var from: Date?
    var failure: Failure?
    public init(from: Date?, failure: Failure?) { self.from = from; self.failure = failure }
    public var body: some View {
        if let from, let failure {
            HStack(spacing: 8) {
                IconView(failure.icon, size: 16, relativeTo: .footnote)
                Text(T.commonOld(time: Ago.words(from)))
            }
            .font(.footnote)
            .foregroundStyle(Theme.warn)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}

public extension View {
    /// Loads at once, then again whenever the server says that something changed, or on a timer when it says nothing.
    func keeping(_ topics: [Live.Topic] = [], every seconds: Double? = nil, id: some Hashable & Sendable = 0, _ load: @escaping () async -> Void) -> some View {
        modifier(Keeping(topics: topics, seconds: seconds, id: AnyHashableSendable(id), load: load))
    }
}

struct AnyHashableSendable: Hashable, @unchecked Sendable {
    // only ever made from a Sendable value
    private let value: AnyHashable
    init(_ value: some Hashable & Sendable) { self.value = AnyHashable(value) }
}

private struct Keeping: ViewModifier {
    @Environment(Session.self) private var session
    @Environment(\.scenePhase) private var phase
    var topics: [Live.Topic]
    var seconds: Double?
    var id: AnyHashableSendable
    var load: () async -> Void

    private struct Key: Hashable { var id: AnyHashableSendable; var active: Bool }
    private struct Watch: Hashable { var topics: [Live.Topic]; var seconds: Double?; var active: Bool }

    func body(content: Content) -> some View {
        content
            // one that comes back to the app wants to see how things are now
            .task(id: Key(id: id, active: phase != .background)) { if phase != .background { await load() } }
            .task(id: Watch(topics: topics, seconds: seconds, active: phase == .active)) {
                guard phase == .active else { return }
                var watchers: [Task<Void, Never>] = []
                if session.server.has(.live), !session.account.demo {
                    watchers = topics.map { topic in Task { for await _ in await session.live.changes(topic) { await load() } } }
                }
                if let seconds { watchers.append(Task { while (try? await Task.sleep(for: .seconds(seconds))) != nil { await load() } }) }
                await withTaskCancellationHandler { [watchers] in for w in watchers { await w.value } } onCancel: { [watchers] in watchers.forEach { $0.cancel() } }
            }
    }
}
