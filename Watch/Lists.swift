import GitLabAPI
import Rounds
import Signs
import SwiftUI
import Texts
import WatchKit

/// A list that shows what was there last time and asks again each time it is looked at.
struct Asked<Item: Codable & Sendable & Identifiable, Row: View>: View where Item.ID: Sendable {
    @Environment(Band.self) private var band
    @Environment(\.scenePhase) private var phase
    var part: Glimpses.Part
    var title: String
    var nothing: (Signs.Icon, String)
    /// Asked for again this often while it is looked at.
    var every: Duration?
    @Binding var items: [Item]?
    var ask: @Sendable (GitLab) async throws -> [Item]
    @ViewBuilder var row: (Item) -> Row
    @State private var trouble: (any Error)?

    var body: some View {
        SwiftUI.Group {
            if let items, !items.isEmpty {
                List {
                    if let trouble { TroubleRow(trouble) }
                    ForEach(items, content: row)
                }
            } else if let trouble { Word(trouble) { await load() } } else if items != nil { Word(nothing.0, nothing.1) } else { ProgressView() }
        }
        .navigationTitle(title)
        .task(id: phase) {
            guard phase == .active else { return }
            await load()
            while let every, !Task.isCancelled { try? await Task.sleep(for: every); if !Task.isCancelled { await load() } }
        }
    }

    private func load() async {
        if items == nil, let account = band.account { items = band.glimpses.kept(part, of: account.id, as: [Item].self)?.value }
        let (value, trouble) = await band.fresh(part, ask)
        if Task.isCancelled { return }
        withAnimation { if let value { items = value }; self.trouble = trouble }
    }
}

struct Inbox: View {
    @Environment(Band.self) private var band
    @State private var errands: [Wrist.Errand]?
    var body: some View {
        Asked(part: .inbox, title: T.inboxTitle, nothing: (.check, T.inboxEmpty), items: $errands) { try await $0.page(Calls.errands(), 1, size: 40).items } row: { e in
            NavigationLink(value: Page.errand(e)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text([e.author?.name, e.project?.name].compactMap(\.self).joined(separator: " · ")).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    Text(e.title).font(.body.weight(.medium)).lineLimit(3)
                    Text(Todo.phrase(e.actionName)).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            .swipeActions { Button { Task { await done(e) } } label: { Label(T.inboxDone, .check) }.tint(Theme.ok) }
        }
    }
    private func done(_ e: Wrist.Errand) async {
        guard let account = band.account else { return }
        do {
            try await band.asking(account) { _ = try await $0.run(Calls.done(errand: e.id)) }
            WKInterfaceDevice.current().play(.success)
            withAnimation { errands?.removeAll { $0.id == e.id } }
        } catch { WKInterfaceDevice.current().play(.failure) }
    }
}

struct Reviews: View {
    @State private var briefs: [Brief]?
    var body: some View {
        Asked(part: .reviews, title: T.reviewsToReview, nothing: (.check, T.reviewsEmptyReview), items: $briefs) { try await $0.reviews().toReview } row: { b in
            NavigationLink(value: Page.review(b.project, b.iid)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text((b.author?.name ?? b.project) + " · !\(b.iid)").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    Text(b.title).font(.body.weight(.medium)).lineLimit(3)
                    HStack(spacing: 6) {
                        if let status = b.pipeline { StatusMark(Status(status.lowercased()), size: 14) }
                        if let added = b.added, let removed = b.removed { Text("+\(added)").foregroundStyle(Theme.ok); Text("−\(removed)").foregroundStyle(Theme.bad) }
                        if b.approved { Image(icon: .approved).foregroundStyle(Theme.ok).accessibilityLabel(T.mrApproved) }
                    }
                    .font(.footnote)
                }
            }
        }
    }
}

struct Pipelines: View {
    @State private var beats: [Wrist.Beat]?
    var body: some View {
        Asked(part: .run(project: nil, ref: nil), title: T.pipelinesTitle, nothing: (.rocket, T.pipelinesEmpty), every: .seconds(20), items: $beats) { try await $0.beats() } row: { b in
            NavigationLink(value: Page.pipeline(b)) {
                HStack(spacing: 10) {
                    StatusMark(Status(b.status), size: 24)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(b.name).font(.body.weight(.medium)).lineLimit(1)
                        Text([b.ref.map(Ref.short), Ago.words(b.at)].compactMap(\.self).joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
        }
    }
}

// MARK: when there is nothing to show

/// A few words in the middle of an empty screen.
struct Word: View {
    var icon: Signs.Icon
    var title: String
    var text: String?
    var again: (() async -> Void)?
    init(_ icon: Signs.Icon, _ title: String, _ text: String? = nil) { (self.icon, self.title, self.text) = (icon, title, text) }
    init(_ trouble: any Error, again: @escaping () async -> Void) { let (icon, title, text) = told(trouble); (self.icon, self.title, self.text, self.again) = (icon, title, text, again) }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Image(icon: icon).font(.title).foregroundStyle(Theme.accent).accessibilityHidden(true)
                Text(title).font(.headline)
                if let text { Text(text).font(.footnote).foregroundStyle(.secondary) }
                if let again { Button(T.commonRetry) { Task { await again() } }.padding(.top, 6) }
            }
            .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.top, 8)
        }
    }
}
/// Over a list that is from before.
struct TroubleRow: View {
    private let words: (Signs.Icon, String, String)
    init(_ trouble: any Error) { words = told(trouble) }
    var body: some View { HStack { Image(icon: words.0); Text(words.1) }.font(.footnote).foregroundStyle(Theme.warn).listRowBackground(Color.clear) }
}
func told(_ trouble: any Error) -> (Signs.Icon, String, String) {
    if trouble is Band.Away { return (.devices, T.watchAway, T.watchAwayText) }
    let failure = trouble as? Failure ?? .offline
    return (failure.icon, failure.title, failure.words)
}
