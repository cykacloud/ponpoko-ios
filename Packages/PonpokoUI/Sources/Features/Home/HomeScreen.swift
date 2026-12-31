import Charts
import Design
import GitLabAPI
import Kit
import Rounds
import SwiftUI
import Texts
import Vault

/// What matters now, as cards the person arranges.
public struct HomeScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(\.sections) private var sections
    @Environment(\.horizontalSizeClass) private var width
    @State private var reviews = Loaded<Reviews>()
    @State private var pulses = Loaded<[Pulse]>()
    @State private var projects = Loaded<[Project]>()
    @State private var issues = Loaded<[Issue]>()
    @State private var events = Loaded<[Event]>()
    @State private var days = Loaded<Days>()
    @State private var arranging = false

    public init() {}

    public var body: some View {
        GeometryReader { g in
            ScrollView {
                VStack(spacing: 28) {
                    if session.signedOut { SignedOutCard().padding(.horizontal, 16) } else if let days = session.server.expires.flatMap(Day.left), days < 8, !session.account.demo { TokenCard(days: max(0, days)).padding(.horizontal, 16) }
                    OldNote(from: reviews.from, failure: reviews.failure).padding(.horizontal, 20)
                    let cards = work.preferences.cards
                    if g.size.width > 800 {
                        // what is wide goes first and whole, the rest in two columns of their own heights
                        ForEach(cards.filter(\.isWide), id: \.self, content: card)
                        let rest = cards.filter { !$0.isWide }
                        HStack(alignment: .top, spacing: 8) {
                            ForEach(0..<2, id: \.self) { side in VStack(spacing: 28) { ForEach(rest.enumerated().filter { $0.offset % 2 == side }.map(\.element), id: \.self, content: card) } }
                        }
                    } else { ForEach(cards, id: \.self, content: card) }
                    Button { arranging = true } label: { Text(T.homeArrange) }.softButton()
                }
                .padding(.top, 8).padding(.bottom, 32)
                .page(1180)
            }
            .refreshable { await load() }
        }
        .background { Backdrop() }
        .screen(T.homeTitle, large: true, under: Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(T.locale)))
        .toolbar { ToolbarItem { AccountButton() }.sharedBackgroundVisibility(.hidden) }
        .sheet(isPresented: $arranging) { NavigationStack { ArrangeCards().toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } } } }
        .keeping(every: 60, id: session.changes, load)
    }

    private func load() async {
        // a widget of what is hidden isn't asked for
        let cards = Set(work.preferences.cards), me = session.me.id
        async let a: Void = reviews.load("reviews", session) { try await $0.reviews() }
        async let b: Void = pulses.load("pulses", session) { try await $0.pulses(30) }
        async let c: Void = work.count()
        async let d: Void = cards.contains(.projects) ? projects.load("home projects", session) { try await $0.page(Calls.projects(.mine), 1, size: 12).items } : ()
        async let e: Void = cards.contains(.issues) || cards.contains(.attention) ? issues.load("home issues", session) { try await $0.page(Calls.issues(.assigned, IssueFilter()), 1, size: 20).items } : ()
        async let f: Void = cards.contains(.activity) ? events.load("home week", session) { try await $0.page(Calls.events(of: me), 1, size: 3).items } : ()
        async let g: Void = cards.contains(.activity) ? days.load("home days", session) { try await $0.days(of: me, 7, known: days.value) } : ()
        _ = await (a, b, c, d, e, f, g)
        Finder.keep((projects.value ?? []).map(Finder.Thing.init) + (issues.value ?? []).map(Finder.Thing.init) + ((reviews.value?.toReview ?? []) + (reviews.value?.created ?? [])).map(Finder.Thing.init), session)
    }

    @ViewBuilder private func card(_ card: Preferences.Card) -> some View {
        switch card {
        case .attention: attention
        case .reviews: shelf(T.reviewsToReview, reviews.value?.toReview, reviews.failure, empty: T.reviewsEmptyReview)
        case .mine: list(T.homeMine, .reviews, reviews.value?.created, reviews.failure, empty: T.reviewsEmptyCreated) { BriefRow($0) }
        case .issues: list(T.issuesTitle, .issues, issues.value, issues.failure, empty: T.issuesEmptyAssigned) { IssueRow($0) }
        case .pipelines: list(T.pipelinesTitle, .pipelines, pulses.value, pulses.failure, empty: T.pipelinesEmpty, most: 4) { PipelineRow($0.pipeline, project: $0.project, name: $0.name) }
        case .projects: icons
        case .activity: week
        // the sidebar of an iPad has them all
        case .places: if width == .compact { places }
        case .questions: if session.server.has(.glql) { ForEach(session.questions) { QuestionCard(question: $0) } }
        case .filters: ForEach(session.sieves) { SieveCard(sieve: $0) }
        }
    }

    // MARK: cards

    private var attention: some View {
        let failed = pulses.value?.count { $0.pipeline.status == "failed" }
        return Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                Tile(T.reviewsToReview, .eye, reviews.value?.toReview.count, .indigo) { sections?(.reviews) }
                Tile(T.inboxTitle, .inboxFull, work.waiting, .blue) { sections?(.inbox) }
            }
            GridRow {
                Tile(T.homeFailed, .x, failed, (failed ?? 0) > 0 ? .red : .gray) { sections?(.pipelines) }
                Tile(T.issuesTitle, .circleDot, issues.value?.count, .green) { sections?(.issues) }
            }
        }
        .padding(.horizontal, 16)
    }

    /// In place of what neither came nor was kept.
    private func missing(_ failure: Failure) -> some View { Label(failure.words, failure.icon).foregroundStyle(.secondary) }

    /// Cards that go sideways one by one and open out of their place.
    private func shelf(_ title: String, _ items: [Brief]?, _ failure: Failure?, empty: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Heading(title) { sections?(.reviews) }
            if let items, items.isEmpty { Card { Label(empty, .checks).foregroundStyle(.secondary) }.padding(.horizontal, 16) } else if items == nil, let failure { Card { missing(failure) }.padding(.horizontal, 16) } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        if let items {
                            ForEach(items.prefix(10)) { item in
                                ZoomLink(item.place, web: URL(string: item.webUrl)) { ReviewCard(item: item) }
                                    .containerRelativeFrame(.horizontal) { w, _ in w > 700 ? 360 : w - 56 }
                            }
                        } else { ForEach(0..<2, id: \.self) { _ in RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.surface).containerRelativeFrame(.horizontal) { w, _ in w > 700 ? 360 : w - 56 }.frame(height: 172) } }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, 16, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollClipDisabled()
            }
        }
    }

    private var icons: some View {
        VStack(alignment: .leading, spacing: 12) {
            Heading(T.projectsTitle) { sections?(.projects) }
            if let all = projects.value, all.isEmpty { Text(T.projectsEmpty).foregroundStyle(.secondary).padding(.horizontal, 20) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(projects.value ?? []) { p in
                        ZoomLink(.project(ProjectID(path: p.pathWithNamespace)), web: URL(string: p.webUrl)) {
                            VStack(spacing: 8) {
                                Avatar(p.name, p.avatarUrl, size: 68, square: true)
                                Text(p.name).font(.caption).foregroundStyle(.primary).lineLimit(1).frame(width: 76)
                            }
                        }
                    }
                }
            }
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .scrollClipDisabled()
        }
    }

    /// Sections that have no tab of their own.
    @ViewBuilder private var places: some View {
        let rest = session.offers.filter { !work.preferences.tabs.contains(.place($0)) && $0 != .settings && $0 != .profile && $0 != .home }
        if !rest.isEmpty {
            VStack(spacing: 0) {
                ForEach(rest, id: \.self) { place in
                    Button { sections?(place) } label: {
                        HStack(spacing: 8) { TileLabel(place.title, place.icon, place.color); Image(icon: .chevronRight).font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) }
                            .padding(.horizontal, 16).frame(minHeight: 52).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    if place != rest.last { Divider().padding(.leading, 62) }
                }
            }
            .background(Theme.surface, in: .rect(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 16)
        }
    }

    /// The last seven days as Screen Time draws them.
    private var week: some View {
        VStack(alignment: .leading, spacing: 12) {
            Heading(T.homeActivity) { sections?(.activity) }
            Card {
                if let events = events.value, let known = days.value {
                    let days = Week(known)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(T.homeWeek(count: days.total)).font(.title2.weight(.semibold)).contentTransition(.numericText())
                        Text(T.homeWeekText).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Chart(days.days) { day in
                        BarMark(x: .value("", day.name), y: .value("", day.count), width: .ratio(0.58))
                            .foregroundStyle(day.today ? AnyShapeStyle(Theme.accent.gradient) : AnyShapeStyle(Theme.accent.opacity(0.35))).cornerRadius(5)
                            .accessibilityLabel(day.name).accessibilityValue(String(day.count))
                    }
                    .chartYAxis(.hidden)
                    .chartYScale(domain: 0...max(4, days.most))
                    .frame(height: 104)
                    ForEach(events.prefix(3)) { event in Divider().padding(.leading, 44); EventRow(event).buttonStyle(.plain) }
                } else if let failure = events.failure ?? days.failure { missing(failure) } else { Skeleton(rows: 3) }
            }
            .padding(.horizontal, 16)
        }
    }

    private func list<Item: Identifiable, Row: View>(_ title: String, _ place: Preferences.Place, _ items: [Item]?, _ failure: Failure?, empty: String, most: Int = 3, @ViewBuilder row: @escaping (Item) -> Row) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Heading(title) { sections?(place) }
            Card {
                if let items {
                    if items.isEmpty { Text(empty).foregroundStyle(.secondary) }
                    ForEach(Array(items.prefix(most).enumerated()), id: \.element.id) { i, item in
                        if i > 0 { Divider().padding(.leading, 52) }
                        row(item).buttonStyle(.plain)
                    }
                } else if let failure { missing(failure) } else { Skeleton(rows: 2) }
            }
            .padding(.horizontal, 16)
        }
    }
}

private extension Preferences.Card { var isWide: Bool { [.attention, .reviews, .projects].contains(self) } }

private struct Week {
    struct Day: Identifiable { var id: Int; var name: String; var count: Int; var today: Bool }
    var days: [Day]
    var total: Int { days.reduce(0) { $0 + $1.count } }
    var most: Int { days.map(\.count).max() ?? 0 }

    /// The days are the server's: near midnight they may begin a little earlier or later than here.
    init(_ known: Days, now: Date = .now) {
        let last = Days.last(7, now: now)
        days = last.enumerated().map { i, day in
            Day(id: i, name: Day.name(day), count: known.counts[day] ?? 0, today: i == 6)
        }
    }
}

private extension Week.Day {
    static func name(_ day: String) -> String {
        guard let date = try? Date(day, strategy: .iso8601.year().month().day()) else { return day }
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).locale(T.locale)
        style.timeZone = .gmt
        return date.formatted(style)
    }
}

/// What a saved question finds now. Its own state, so that cards come and go without the screen's.
private struct QuestionCard: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    @State private var found = Loaded<Found>()
    var question: Question

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Heading(question.name, count: found.value?.count) { router.open(question) }
            Card {
                if let items = found.value?.items {
                    if items.isEmpty { Text(T.widgetsQuestionNone).foregroundStyle(.secondary) }
                    ForEach(Array(items.prefix(3).enumerated()), id: \.offset) { i, item in
                        if i > 0 { Divider().padding(.leading, 40) }
                        AnswerRow(item).buttonStyle(.plain)
                    }
                } else if let failure = found.failure { Label(failure.words, failure.icon).foregroundStyle(.secondary) } else { Skeleton(rows: 2) }
            }
            .padding(.horizontal, 16)
        }
        .keeping(every: 120, id: session.changes) { await load() }
        .onChange(of: question.glql) { Task { await load() } }
    }

    private func load() async {
        let block = question.glql.block
        await found.load("glql card \(question.id)", session) { try await $0.get(Calls.glql(block)) }
    }
}

/// What a saved filter lets through now, the first of it.
private struct SieveCard: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    @State private var caught = Loaded<Caught>()
    var sieve: Sieve

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Heading(sieve.name, count: caught.value?.count) { router.open(sieve) }
            Card {
                if let c = caught.value {
                    if c.count == 0 { Text(T.filtersEmpty).foregroundStyle(.secondary) }
                    rows(c.issues) { IssueRow($0) }
                    rows(c.requests) { BriefRow($0) }
                } else if let failure = caught.failure { Label(failure.words, failure.icon).foregroundStyle(.secondary) } else { Skeleton(rows: 2) }
            }
            .padding(.horizontal, 16)
        }
        .keeping(every: 120, id: session.changes) { await load() }
        .onChange(of: sieve) { Task { await load() } }
    }

    private func rows<Item: Identifiable>(_ items: [Item], @ViewBuilder row: @escaping (Item) -> some View) -> some View {
        ForEach(Array(items.prefix(3).enumerated()), id: \.element.id) { i, item in
            if i > 0 { Divider().padding(.leading, 52) }
            row(item).buttonStyle(.plain)
        }
    }

    private func load() async {
        let (sieve, me) = (sieve, session.me.username)
        await caught.load("card \(sieve.key)", session) { try await $0.caught(by: sieve, me: me, most: 3) }
    }
}

/// A card's name with a way to all of it, as in the App Store.
private struct Heading: View {
    var title: String
    var count: Int?
    var open: () -> Void
    init(_ title: String, count: Int? = nil, open: @escaping () -> Void) { self.title = title; self.count = count; self.open = open }
    var body: some View {
        Button(action: open) {
            HStack(spacing: 4) {
                Text(title).font(.title2.weight(.bold)).foregroundStyle(.primary).multilineTextAlignment(.leading)
                Image(icon: .chevronRight).font(.subheadline.weight(.bold)).foregroundStyle(.secondary)
                if let count { Spacer(minLength: 8); Text(String(count)).font(.title3.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary).contentTransition(.numericText()) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
        .accessibilityLabel(T.homeOpen(name: title)).accessibilityAddTraits(.isHeader)
    }
}

/// A merge request that waits, large enough to be decided on without opening.
private struct ReviewCard: View {
    var item: Brief
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Avatar(item.author, size: 28)
                Text(item.author?.name ?? "").font(.subheadline.weight(.medium)).lineLimit(1)
                Spacer(minLength: 0)
                Text(Ago.words(item.updatedAt ?? item.createdAt)).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            Text(item.title).font(.title3.weight(.semibold)).lineLimit(3).multilineTextAlignment(.leading).padding(.top, 12)
            Text("\(item.project.split(separator: "/").last ?? "") !\(item.iid)").font(.subheadline).foregroundStyle(.secondary).lineLimit(1).padding(.top, 4)
            Spacer(minLength: 12)
            BriefMarks(item)
        }
        .foregroundStyle(.primary)
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 172, alignment: .topLeading)
        .background(Theme.surface, in: .rect(cornerRadius: 24, style: .continuous))
        .contentShape(.rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }
}

/// One of the four counters, as the lists of Reminders.
private struct Tile: View {
    var title: String
    var icon: Icon
    var count: Int?
    var color: Color
    var action: () -> Void
    init(_ title: String, _ icon: Icon, _ count: Int?, _ color: Color, action: @escaping () -> Void) { self.title = title; self.icon = icon; self.count = count; self.color = color; self.action = action }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    IconDisc(icon, color, size: 34)
                    Spacer()
                    Text(count.map(String.init) ?? "–").font(.title.weight(.bold)).foregroundStyle(.primary).contentTransition(.numericText()).monospacedDigit()
                }
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Theme.surface, in: .rect(cornerRadius: 20, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(Pressed())
        .animation(.snappy, value: count)
        .accessibilityElement(children: .ignore).accessibilityLabel(title).accessibilityValue(count.map(String.init) ?? "").accessibilityAddTraits(.isButton)
    }
}

private struct SignedOutCard: View {
    @Environment(\.sections) private var sections
    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 12) {
                IconDisc(.key, .orange)
                VStack(alignment: .leading, spacing: 4) { Text(T.errorSignedOut).font(.headline); Text(T.errorSignedOutText).font(.subheadline).foregroundStyle(.secondary) }
            }
            Button { sections?(.profile) } label: { Text(T.homeSignInAgain).frame(maxWidth: .infinity) }.mainButton()
        }
    }
}

/// A week before the token ends, while it can still be given a longer life from here.
private struct TokenCard: View {
    @Environment(\.sections) private var sections
    var days: Int
    var body: some View {
        Button { sections?(.profile) } label: {
            Card { HStack(spacing: 12) { IconDisc(.key, .orange); Text(T.accessSoon(count: days)).font(.headline).frame(maxWidth: .infinity, alignment: .leading); Image(icon: .chevronRight).font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) } }
        }
        .buttonStyle(.plain)
    }
}

/// The open account's picture: a tap opens the person's own page, a long press the other accounts.
struct AccountButton: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(\.sections) private var sections
    var body: some View {
        Menu {
            ForEach(work.book.accounts) { a in
                Button { if a.id != session.id { work.open(a) } } label: {
                    if a.id == session.id { Label(a.user.name, .check) } else { Text(a.user.name) }
                    Text("@\(a.user.username) · \(a.instance.name)")
                }
            }
            Divider()
            Button { work.addsAccount = true } label: { Label(T.settingsAdd, .plus) }
            Button { sections?(.settings) } label: { Label(T.settingsTitle, .settings) }
        } label: { Avatar(session.me, size: 36) } primaryAction: { sections?(.profile) }
            .accessibilityLabel(T.profileTitle).accessibilityValue(session.me.name)
    }
}

/// Everything the person has done, newest first.
public struct ActivityScreen: View {
    @Environment(Session.self) private var session
    @State private var pages = Pages<Event>()
    @State private var all = false
    public init() {}
    public var body: some View {
        Feed {
            ForEach(pages.items) { EventRow($0, showsAuthor: all) }
            ListEnd(pages, retry: load) { Blank(.activity, T.activityEmpty) }
        }
        .refreshable { await load() }
        .topBar { Segments($all, [(false, T.activityMine), (true, T.activityAll)]) }
        .screen(T.homeActivity, large: true)
        .toolbar { ToolbarItem { NavigationLink(value: Place.digest) { Image(icon: .stand) }.accessibilityLabel(T.digestTitle) } }
        .task(id: all) { pages.clear(); await load() }
    }
    private func load() async {
        let (all, me) = (all, session.me.id)
        await pages.load(all ? "events all" : "events mine", session) { try await Slice($0.page(all ? Calls.events : Calls.events(of: me), Int($1 ?? "1") ?? 1)) }
    }
}
