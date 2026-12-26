import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts
import Vault

/// What matters now, as cards the person arranges.
public struct HomeScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(\.sections) private var sections
    @State private var reviews = Loaded<Reviews>()
    @State private var pulses = Loaded<[Pulse]>()
    @State private var projects = Loaded<[Project]>()
    @State private var issues = Loaded<[Issue]>()
    @State private var events = Loaded<[Event]>()
    @State private var arranging = false

    public init() {}

    public var body: some View {
        GeometryReader { g in
            ScrollView {
                VStack(spacing: 14) {
                    if session.signedOut { SignedOutCard() }
                    OldNote(from: reviews.from, failure: reviews.failure)
                    let cards = work.preferences.cards
                    if g.size.width > 800 {
                        // two columns of their own heights, dealt in turn
                        HStack(alignment: .top, spacing: 14) {
                            ForEach(0..<2, id: \.self) { side in VStack(spacing: 14) { ForEach(cards.enumerated().filter { $0.offset % 2 == side }.map(\.element), id: \.self, content: card) } }
                        }
                    } else { ForEach(cards, id: \.self, content: card) }
                    Button { arranging = true } label: { Label(T.homeArrange, .adjustments, size: 17) }.glassButton().padding(.top, 6)
                }
                .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 30)
                .page(1180)
            }
            .refreshable { await load() }
        }
        .background { Backdrop() }
        .screen(T.homeTitle, large: true)
        .toolbar { ToolbarItem { AccountMenu() } }
        .sheet(isPresented: $arranging) { ArrangeCards() }
        .keeping(every: 60, id: session.changes, load)
    }

    private func load() async {
        let cards = Set(work.preferences.cards), me = session.me.id
        async let a: Void = reviews.load("reviews", session) { try await $0.reviews() }
        async let b: Void = pulses.load("pulses", session) { try await $0.pulses(30) }
        async let c: Void = session.count()
        async let d: Void = cards.contains(.projects) ? projects.load("home projects", session) { try await $0.page(Calls.projects(.mine), 1, size: 6).items } : ()
        async let e: Void = cards.contains(.issues) || cards.contains(.attention) ? issues.load("home issues", session) { try await $0.page(Calls.issues(.assigned), 1, size: 20).items } : ()
        async let f: Void = cards.contains(.activity) ? events.load("home events", session) { try await $0.page(Calls.events(of: me), 1, size: 6).items } : ()
        _ = await (a, b, c, d, e, f)
    }

    @ViewBuilder private func card(_ card: Preferences.Card) -> some View {
        switch card {
        case .attention: attention
        case .reviews: list(T.reviewsToReview, .reviews, reviews.value?.toReview, empty: T.reviewsEmptyReview) { BriefRow($0) }
        case .mine: list(T.homeMine, .reviews, reviews.value?.created, empty: T.reviewsEmptyCreated) { BriefRow($0) }
        case .issues: list(T.issuesTitle, .issues, issues.value, empty: T.issuesEmptyAssigned) { IssueRow($0) }
        case .pipelines: list(T.pipelinesTitle, .pipelines, pulses.value, empty: T.pipelinesEmpty) { PipelineRow($0.pipeline, project: $0.project, name: $0.name) }
        case .projects: list(T.projectsTitle, .projects, projects.value, empty: T.projectsEmpty, most: 5) { ProjectRow($0) }
        case .activity: list(T.homeActivity, .activity, events.value, empty: T.activityEmpty, most: 5) { EventRow($0) }
        }
    }

    private var attention: some View {
        let failed = pulses.value?.count { $0.pipeline.status == "failed" }
        return GlassEffectContainer(spacing: 10) {
            Grid(horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow {
                    Tile(T.reviewsToReview, .eye, reviews.value?.toReview.count, Theme.accent) { sections?(.reviews) }
                    Tile(T.inboxTitle, .inbox, session.waiting, Theme.run) { sections?(.inbox) }
                }
                GridRow {
                    Tile(T.homeFailed, .alertTriangle, failed, (failed ?? 0) > 0 ? Theme.bad : Theme.text3) { sections?(.pipelines) }
                    Tile(T.issuesTitle, .circleDot, issues.value?.count, Theme.ok) { sections?(.issues) }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func list<Item: Identifiable, Row: View>(_ title: String, _ place: Preferences.Place, _ items: [Item]?, empty: String, most: Int = 3, @ViewBuilder row: @escaping (Item) -> Row) -> some View {
        Card(title) {
            Button { sections?(place) } label: { HStack(spacing: 3) { Text(T.commonAll); IconView(.chevronRight, size: 14, relativeTo: .footnote) }.font(Onest.footnote.weight(.medium)).foregroundStyle(Theme.accent).frame(minHeight: 34).contentShape(.rect) }
                .buttonStyle(.plain).accessibilityLabel(T.homeOpen(name: title))
        } content: {
            if let items {
                if items.isEmpty { Text(empty).font(Onest.subheadline).foregroundStyle(Theme.text2) }
                VStack(spacing: 10) {
                    ForEach(Array(items.prefix(most).enumerated()), id: \.element.id) { i, item in
                        if i > 0 { Theme.border.frame(height: 0.5) }
                        row(item).buttonStyle(.plain)
                    }
                }
            } else { Skeleton(rows: 2) }
        }
    }
}

private struct Tile: View {
    var title: String
    var icon: Icon
    var count: Int?
    var color: Color
    var action: () -> Void
    init(_ title: String, _ icon: Icon, _ count: Int?, _ color: Color, action: @escaping () -> Void) { self.title = title; self.icon = icon; self.count = count; self.color = color; self.action = action }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    IconView(icon, size: 22).foregroundStyle(color)
                    Spacer()
                    Text(count.map(String.init) ?? "–").font(Onest.title.weight(.bold)).foregroundStyle(Theme.text).contentTransition(.numericText()).monospacedDigit()
                }
                Text(title).font(Onest.footnote.weight(.medium)).foregroundStyle(Theme.text2).lineLimit(2).multilineTextAlignment(.leading)
            }
            .padding(15)
            .frame(maxWidth: .infinity, minHeight: 88, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
        .animation(.snappy, value: count)
        .accessibilityElement(children: .ignore).accessibilityLabel(title).accessibilityValue(count.map(String.init) ?? "").accessibilityAddTraits(.isButton)
    }
}

private struct SignedOutCard: View {
    @Environment(\.sections) private var sections
    var body: some View {
        Card {
            HStack(spacing: 12) {
                IconView(.key, size: 24).foregroundStyle(Theme.warn)
                VStack(alignment: .leading, spacing: 3) { Text(T.errorSignedOut).font(Onest.headline); Text(T.errorSignedOutText).font(Onest.footnote).foregroundStyle(Theme.text2) }
            }
            Button { sections?(.settings) } label: { Text(T.homeSignInAgain).frame(maxWidth: .infinity) }.mainButton(.regular)
        }
    }
}

/// The open account's picture; a press shows the others.
struct AccountMenu: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(\.sections) private var sections
    var body: some View {
        Menu {
            Section(session.instance.name) {
                ForEach(work.book.accounts) { a in
                    Button { if a.id != session.id { work.open(a) } } label: {
                        if a.id == session.id { MenuLabel(a.user.name, .check) } else { Text(a.user.name) }
                        Text("@\(a.user.username) · \(a.instance.name)")
                    }
                }
            }
            Button { sections?(.settings) } label: { MenuLabel(T.settingsTitle, .settings) }
        } label: { Avatar(session.me, size: 30) }
            .accessibilityLabel(T.settingsAccounts).accessibilityValue(session.me.name)
    }
}

/// Which cards stand on the home screen and in what order.
struct ArrangeCards: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Workspace.self) private var work

    var body: some View {
        @Bindable var work = work
        NavigationStack {
            GlassList {
                Part(T.homeShown) {
                    ForEach(work.preferences.cards, id: \.self) { c in Label(c.title, c.icon) }
                        .onMove { work.preferences.cards.move(fromOffsets: $0, toOffset: $1) }
                        .onDelete { work.preferences.cards.remove(atOffsets: $0) }
                }
                let hidden = Preferences.Card.allCases.filter { !work.preferences.cards.contains($0) }
                if !hidden.isEmpty {
                    Part(T.homeHidden) {
                        ForEach(hidden, id: \.self) { c in
                            Button { withAnimation { work.preferences.cards.append(c) } } label: { HStack { Label(c.title, c.icon).foregroundStyle(Theme.text); Spacer(); IconView(.plus, size: 18).foregroundStyle(Theme.accent) } }
                        }
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .screen(T.homeArrange)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
    }
}

extension Preferences.Card {
    var title: String { switch self { case .attention: T.homeAttention; case .reviews: T.reviewsToReview; case .mine: T.homeMine; case .issues: T.issuesTitle; case .pipelines: T.pipelinesTitle; case .projects: T.projectsTitle; case .activity: T.homeActivity } }
    var icon: Icon { switch self { case .attention: .bell; case .reviews: .eye; case .mine: .gitPullRequest; case .issues: .circleDot; case .pipelines: .rocket; case .projects: .folders; case .activity: .activity } }
}

/// Everything the person has done, newest first.
public struct ActivityScreen: View {
    @Environment(Session.self) private var session
    @State private var pages = Pages<Event>()
    @State private var all = false
    public init() {}
    public var body: some View {
        GlassList {
            ForEach(pages.items) { EventRow($0, showsAuthor: all) }
            ListEnd(pages, retry: load) { Blank(.activity, T.activityEmpty) }
        }
        .refreshable { await load() }
        .topBar { Chips($all, [.init(false, T.activityMine), .init(true, T.activityAll)]) }
        .screen(T.homeActivity, large: true)
        .task(id: all) { pages.clear(); await load() }
    }
    private func load() async {
        let (all, me) = (all, session.me.id)
        await pages.load(all ? "events all" : "events mine", session) { try await Slice($0.page(all ? Calls.events : Calls.events(of: me), Int($1 ?? "1") ?? 1)) }
    }
}
