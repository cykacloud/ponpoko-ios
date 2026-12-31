import Design
import GitLabAPI
import Kit
import Markup
import Rounds
import SwiftUI
import Texts
import Vault

/// The to-dos of one account or of several, as one list.
@Observable
final class Basket {
    struct Part: Identifiable { let session: Session; let pages = Pages<Todo>(); var id: UUID { session.id } }
    struct Item: Identifiable { let todo: Todo; let session: Session; var id: String { "\(session.id) \(todo.id)" } }
    private(set) var parts: [Part] = []
    var isMany: Bool { parts.count > 1 }

    /// The newest first. Where one account has more to give, the others wait for it: a list doesn't grow in its middle.
    var items: [Item] {
        guard isMany else { return parts.first.map { p in p.pages.items.map { Item(todo: $0, session: p.session) } } ?? [] }
        let edge = edge?.pages.items.last?.createdAt ?? .distantPast
        return parts.flatMap { p in p.pages.items.filter { $0.createdAt >= edge }.map { Item(todo: $0, session: p.session) } }.sorted { $0.todo.createdAt > $1.todo.createdAt }
    }
    /// The account whose known to-dos end first.
    private var edge: Part? { parts.filter { $0.pages.next != nil }.max { ($0.pages.items.last?.createdAt ?? .distantPast) < ($1.pages.items.last?.createdAt ?? .distantPast) } }
    var hasMore: Bool { parts.contains { $0.pages.next != nil } }
    var asked: Bool { parts.contains { $0.pages.asked } }
    var isEmpty: Bool { parts.allSatisfy(\.pages.items.isEmpty) }
    var busy: Bool { parts.contains { $0.pages.busy || !$0.pages.asked } }
    /// Set when nobody has answered.
    var failure: Failure? { parts.allSatisfy { $0.pages.failure != nil } ? parts.first?.pages.failure : nil }

    func gather(_ sessions: [Session]) {
        guard sessions.map(\.id) != parts.map(\.id) || !zip(sessions, parts).allSatisfy({ $0 === $1.session }) else { return }
        parts = sessions.map(Part.init)
    }
    func clear() { parts.forEach { $0.pages.clear() } }
    func load(_ pile: InboxScreen.Pile) async {
        await withTaskGroup { group in
            for part in parts {
                let puts = part.session.server.has(.snoozeTodos)
                group.addTask {
                    await part.pages.load(pile.key, part.session) { pile == .later ? puts ? try await $0.snoozed(after: $1) : Slice([]) : try await Slice($0.page(Calls.todos(done: pile == .done), Int($1 ?? "1") ?? 1)) }
                }
            }
        }
    }
    func more() async { await edge?.pages.more() }
}

/// GitLab's to-dos: what waits for an answer.
public struct InboxScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var basket = Basket()
    @State private var pile = Pile.waiting
    @State private var kind = Kind.all
    @State private var asking = false
    /// Which to-do is being put off, and which until a day of the person's own.
    @State private var putting: Basket.Item?
    @State private var choosing: Basket.Item?
    @State private var picks = Picks()
    /// A day of the person's own for all that are chosen.
    @State private var dating = false

    enum Pile: Hashable {
        case waiting, later, done
        var key: String { switch self { case .waiting: "todos"; case .later: "todos later"; case .done: "todos done" } }
        var title: String { switch self { case .waiting: T.inboxTitle; case .later: T.inboxLater; case .done: T.inboxDone } }
    }

    enum Kind: Hashable, CaseIterable {
        case all, mentions, reviews, assigned, builds
        func holds(_ todo: Todo) -> Bool { switch self { case .all: true; case .mentions: todo.kind == .mentions; case .reviews: todo.kind == .reviews; case .assigned: todo.kind == .assigned; case .builds: todo.kind == .builds } }
        var title: String { switch self { case .all: T.commonAll; case .mentions: T.inboxMentions; case .reviews: T.inboxReviews; case .assigned: T.inboxAssigned; case .builds: T.inboxBuilds } }
        var icon: Icon { switch self { case .all: .inboxFull; case .mentions: .at; case .reviews: .eye; case .assigned: .userFilled; case .builds: .bolt } }
        var color: Color { switch self { case .all: .blue; case .mentions: .orange; case .reviews: .indigo; case .assigned: .green; case .builds: .red } }
    }

    public init() {}

    private var many: Bool { work.preferences.allInboxes && work.book.accounts.count > 1 }

    public var body: some View {
        let items = basket.items, shown = items.filter { kind.holds($0.todo) }
        Feed(picks) {
            ForEach(basket.parts) { part in
                if !basket.isMany { OldNote(from: part.pages.from, failure: part.pages.failure) } else if let failure = part.pages.failure, basket.failure == nil {
                    Label("\(part.session.instance.name): \(failure.words)", failure.icon).font(.footnote).foregroundStyle(Theme.warn)
                }
            }
            ForEach(shown) { item in
                TodoRow(todo: item.todo, own: item.session.id == session.id, from: basket.isMany ? item.session : nil)
                    // pictures and links are the owner's
                    .environment(item.session)
                    .pick(item.id, picks)
                    .swipeActions(edge: .leading, allowsFullSwipe: true) { swipe(work.preferences.leading, item) }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        swipe(work.preferences.trailing, item)
                        if item.session.canWrite, item.session.server.has(.snoozeTodos) {
                            if pile == .waiting { Button { putting = item } label: { Label(T.inboxSnooze, .clock) }.tint(.orange) } else if pile == .later { Button { Task { await wake(item) } } label: { Label(T.inboxBack, .arrowBackUp) }.tint(.orange) }
                        }
                    }
            }
            if basket.hasMore { ProgressView().frame(maxWidth: .infinity).listRowBackground(Color.clear).listRowSeparator(.hidden).id(items.count).task { await basket.more() } } else if shown.isEmpty {
                if !basket.isEmpty { empty } else if let failure = basket.failure { Trouble(failure, retry: load) } else if basket.busy { Skeleton() } else { empty }
            }
        }
        .animation(.snappy, value: shown.map(\.id))
        .refreshable { await load() }
        .topBar { Categories($kind, Kind.allCases.map { k in .init(k, k.title, k.icon, k.color, count: pile != .waiting ? nil : k == .all ? work.waiting : items.count { k.holds($0.todo) }) }) }
        .screen(picks.title(pile.title), large: true)
        .toolbar {
            if !picks.on {
                if !shown.isEmpty, basket.parts.contains(where: \.session.canWrite) { ToolbarItem { SelectButton(picks) } }
                ToolbarItem { Menu {
                    Picker("", selection: $pile) {
                        Label(T.inboxShowWaiting, .inbox).tag(Pile.waiting)
                        if basket.parts.contains(where: { $0.session.server.has(.snoozeTodos) }) { Label(T.inboxShowLater, .clock).tag(Pile.later) }
                        Label(T.inboxShowDone, .checks).tag(Pile.done)
                    }
                    .pickerStyle(.inline).labelsHidden()
                    if work.book.accounts.count > 1 {
                        Picker("", selection: Bindable(work).preferences.allInboxes) { Label(session.instance.name, .user).tag(false); Label(T.inboxEverybody, .users).tag(true) }.pickerStyle(.inline).labelsHidden()
                    }
                    if pile == .waiting, session.canWrite, !basket.isEmpty { Button { asking = true } label: { Label(T.inboxAllDone, .checklist) } }
                } label: { Image(icon: .filter) }
                    .accessibilityLabel(T.commonMore) }
            }
        }
        .picks(picks, of: shown.map(\.id), things: things(of: chosen(shown)), in: chosen(shown).first?.session ?? session) { bar(chosen(shown)) }
        .sheet(isPresented: $dating) {
            DayPicker(T.inboxSnoozeAsk, chosen: nil) { day in
                guard let date = morning(of: day) else { return true }
                await putOff(chosen(shown), until: date)
                return true
            }
        }
        .confirmationDialog(T.inboxAllDoneAsk, isPresented: $asking, titleVisibility: .visible) { Button(T.inboxAllDone) { Task { await finishAll() } } } message: { if basket.isMany { Text(T.inboxAllDoneEverybody) } }
        .confirmationDialog(T.inboxSnoozeAsk, isPresented: Binding { putting != nil } set: { if !$0 { putting = nil } }, titleVisibility: .visible, presenting: putting) { item in
            ForEach(Later.allCases) { l in if let date = l.date() { Button(l.words) { Task { await put(item, off: date) } } } }
            Button(T.inboxPickDay) { choosing = item }
        }
        .sheet(item: $choosing) { item in
            DayPicker(T.inboxSnoozeAsk, chosen: nil) { day in
                guard let date = morning(of: day) else { return true }
                await put(item, off: date)
                return true
            }
        }
        .task(id: "\(pile) \(many)") { basket.gather(many ? work.everybody : [session]); basket.clear(); await load() }
        .keeping(every: 90, id: session.changes) { if basket.asked { await load() } }
    }

    @ViewBuilder private var empty: some View {
        switch pile {
        case .waiting: Blank(.checks, T.inboxEmpty, T.inboxEmptyText)
        case .later: Blank(.clock, T.inboxEmptyLater, T.inboxEmptyLaterText)
        case .done: Blank(.checks, T.inboxEmptyDone)
        }
    }

    private func load() async {
        let pile = pile
        await basket.load(pile)
        if pile == .waiting { for part in basket.parts { work.courier.saw(part.pages.items, of: part.id) }; await work.count() }
    }

    @ViewBuilder private func swipe(_ action: Preferences.Swipe, _ item: Basket.Item) -> some View {
        let todo = item.todo
        switch action {
        case .done:
            if item.session.canWrite {
                if todo.state == "pending" { Button { Task { await finish(item) } } label: { Label(T.inboxMarkDone, .check) }.tint(.blue) } else { Button { Task { await restore(item) } } label: { Label(T.inboxBack, .arrowBackUp) }.tint(.orange) }
            }
        case .copyLink: Button { UIPasteboard.general.string = todo.targetUrl; Haptics.tap(); work.notice = Notice(T.commonCopied, .copy) } label: { Label(T.commonCopyLink, .link) }.tint(.gray)
        case .browser: if let url = URL(string: todo.targetUrl) { Button { UIApplication.shared.open(url) } label: { Label(T.commonBrowser, .browser) }.tint(.indigo) }
        case .share: if let url = URL(string: todo.targetUrl) { ShareLink(item: url) { Label(T.commonShare, .share) }.tint(.indigo) }
        case .none: EmptyView()
        }
    }

    /// In the morning of that day; one that has begun already comes back in an hour.
    private func morning(of day: String?) -> Date? { day.flatMap(Day.local).map { max($0.addingTimeInterval(8 * 3600), Date.now.addingTimeInterval(3600)) } }

    // MARK: several at once

    private func chosen(_ shown: [Basket.Item]) -> [Basket.Item] { shown.filter { picks.chosen.contains($0.id) } }
    /// What the to-dos are about. Of one account only: labels and people of another server are other ones.
    private func things(of items: [Basket.Item]) -> [Thing] {
        guard let session = items.first?.session, session.canWrite, items.allSatisfy({ $0.session === session }) else { return [] }
        let all = items.compactMap { i in URL(string: i.todo.targetUrl).flatMap { Place(url: $0, on: session.instance) }.flatMap(Thing.init) }
        var seen: Set<Thing> = []
        return all.filter { seen.insert($0).inserted }
    }

    @ViewBuilder private func bar(_ items: [Basket.Item]) -> some View {
        Group {
            if pile != .done { Button { Task { await finish(items) } } label: { Label(T.inboxMarkDone, .check) } }
            if pile != .waiting { Button { Task { await bring(items) } } label: { Label(T.inboxBack, .arrowBackUp) } } else if items.allSatisfy({ $0.session.server.has(.snoozeTodos) }) {
                Menu {
                    ForEach(Later.allCases) { l in if let date = l.date() { Button(l.words) { Task { await putOff(items, until: date) } } } }
                    Button(T.inboxPickDay) { dating = true }
                } label: { Label(T.inboxSnooze, .clock) }
            }
        }
        .disabled(items.isEmpty || !items.allSatisfy(\.session.canWrite))
    }

    private func putOff(_ items: [Basket.Item], until date: Date) async { await move(items, T.inboxSnoozed) { try await $0.snooze($1.id, until: date) } }
    private func bring(_ items: [Basket.Item]) async {
        let done = pile == .done
        await move(items, T.inboxBackDone) { if done { try await $0.restore($1.id) } else { try await $0.snooze($1.id, until: nil) } }
    }
    private func finish(_ items: [Basket.Item]) async {
        guard Reach.shared.online else {
            for i in items { await finish(i) }
            return picks.on = false
        }
        await move(items, T.manyDone(count: items.count)) { _ = try await $0.run(Calls.done(todo: $1.id)) }
    }

    /// All of them leave the pile at once, and those the server doesn't take come back.
    private func move(_ items: [Basket.Item], _ said: String, _ call: @escaping @Sendable (GitLab, Todo) async throws -> Void) async {
        withAnimation { picks.on = false }
        var refused: [Basket.Item] = [], why: Failure?
        for part in basket.parts {
            let mine = items.filter { $0.session.id == part.id }.map(\.todo), gone = Set(mine.map(\.id)), old = part.pages.items, gitlab = part.session.gitlab
            guard !mine.isEmpty else { continue }
            part.pages.items.removeAll { gone.contains($0.id) }
            let failed = await withTaskGroup(of: (Int, Failure?).self) { group in
                var rest = mine[...], failed: [Int: Failure] = [:]
                func begin() { if let todo = rest.popFirst() { group.addTask { do { try await call(gitlab, todo); return (todo.id, nil) } catch { return (todo.id, error as? Failure ?? .unreadable("\(error)")) } } } }
                for _ in 0..<4 { begin() }
                for await (id, failure) in group { if let failure { failed[id] = failure }; begin() }
                return failed
            }
            if !failed.isEmpty {
                part.pages.items = old.filter { !gone.contains($0.id) || failed[$0.id] != nil }
                refused += items.filter { $0.session.id == part.id && failed[$0.todo.id] != nil }
                why = failed.values.first
            }
            await part.session.count()
        }
        work.notice = why.map { Notice("\(T.manyFailed(count: refused.count)). \($0.words)", .alertTriangle, .bad) } ?? Notice(said, .check, .good)
        if why == nil { Haptics.done() } else { Haptics.failed() }
    }

    private func put(_ item: Basket.Item, off date: Date) async { await move(item, T.inboxSnoozed) { try await $0.snooze(item.todo.id, until: date) } }
    private func wake(_ item: Basket.Item) async { await move(item, T.inboxBackDone) { try await $0.snooze(item.todo.id, until: nil) } }
    private func restore(_ item: Basket.Item) async { await move(item, T.inboxBackDone) { try await $0.restore(item.todo.id) } }

    /// Out of this pile and into another one: gone from here at once, and back if the server doesn't take it.
    private func move(_ item: Basket.Item, _ said: String, _ call: (GitLab) async throws -> Void) async {
        guard let pages = basket.parts.first(where: { $0.id == item.session.id })?.pages else { return }
        let old = pages.items, owner = item.session
        pages.items.removeAll { $0.id == item.todo.id }
        if await !work.act(said, { try await call(owner.gitlab) }) { pages.items = old }
        await owner.count()
    }

    private func finish(_ item: Basket.Item) async {
        guard let pages = basket.parts.first(where: { $0.id == item.session.id })?.pages else { return }
        let old = pages.items, owner = item.session, id = item.todo.id
        pages.items.removeAll { $0.id == id }
        // one that was put off isn't among those that wait
        if item.todo.snoozedUntil == nil { owner.waiting = max(0, owner.waiting - 1) }
        // without a connection it is done here, and there when there is one
        if !Reach.shared.online { owner.post.leave(.todoDone(id)); return }
        if await !work.act({ _ = try await owner.gitlab.run(Calls.done(todo: id)) }) { pages.items = old; await owner.count() }
    }
    private func finishAll() async {
        let all = basket.parts.filter { !$0.pages.items.isEmpty && $0.session.canWrite }
        if await work.act(T.inboxAllDoneDone, { for part in all { _ = try await part.session.gitlab.run(Calls.allTodosDone) } }) { basket.clear() }
        await load()
    }
}

private extension Later {
    var words: String { switch self { case .hour: T.inboxInHour; case .evening: T.inboxEvening; case .tomorrow: T.inboxTomorrow; case .monday: T.inboxMonday } }
}

private extension Workspace {
    func act(_ work: () async throws -> Void) async -> Bool { await act(nil, work) }
}

struct TodoRow: View {
    @Environment(Session.self) private var session
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.openURL) private var openURL
    @Environment(Workspace.self) private var work
    var todo: Todo
    /// Of the open account.
    var own = true
    /// Whose it is, where to-dos of several accounts stand together.
    var from: Session?

    var body: some View {
        let url = URL(string: todo.targetUrl)
        if let url, !own, Place(url: url, on: session.instance) != nil {
            // the other account opens, and its page with it, over the same list
            Button { work.lands = .inbox; work.door = .page(url, account: session.id) } label: { HStack { row; Image(icon: .chevronRight).font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) } }.contextMenu { WebActions(url) }.accessibilityElement(children: .combine).accessibilityHint(T.inboxOther)
        } else if let url, let place = Place(url: url, on: session.instance) {
            PlaceLink(place, web: url) { row }.accessibilityElement(children: .combine)
        } else {
            Button { if let url { openURL(url) } } label: { row }.contextMenu { if let url { WebActions(url) } }.accessibilityElement(children: .combine)
        }
    }

    private var row: some View {
        let mentioned = ["mentioned", "directly_addressed"].contains(todo.actionName)
        let body = Prose.summary(todo.body ?? "", most: 160), large = type.isAccessibilitySize
        let line = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        return HStack(alignment: .top, spacing: 12) {
            Avatar(todo.author, size: 44).badge(icon.0, icon.1)
            VStack(alignment: .leading, spacing: 2) {
                line {
                    Text(todo.author?.name ?? "").font(.headline).lineLimit(1)
                    if !large { Spacer(minLength: 0) }
                    Text(Ago.words(todo.createdAt)).font(.subheadline).foregroundStyle(.secondary).lineLimit(1).layoutPriority(1)
                }
                Text(todo.target?.title ?? body).font(.subheadline.weight(.medium)).foregroundStyle(.primary).lineLimit(large ? 4 : 2)
                Text(mentioned && body != todo.target?.title && !body.isEmpty ? body : todo.phrase).font(.subheadline).foregroundStyle(.secondary).lineLimit(large ? 4 : 2)
                if let until = todo.snoozedUntil { Mark(T.inboxUntil(when: until.formatted(.dateTime.weekday().day().month().hour().minute().locale(T.locale))), .clock, .orange) }
                let place = todo.target?.references?.full ?? todo.project?.pathWithNamespace
                if let from {
                    let both = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 8))
                    both {
                        HStack(spacing: 4) { Avatar(from.me, size: 16); Text(from.instance.name).foregroundStyle(.secondary).lineLimit(1) }.layoutPriority(1).accessibilityElement().accessibilityLabel(T.inboxOf(name: "@\(from.me.username), \(from.instance.name)"))
                        if let place { Text(place).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head) }
                    }
                    .font(.footnote)
                } else if let place { Text(place).font(.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head) }
            }
            .multilineTextAlignment(.leading)
        }
        .contentShape(.rect)
    }

    private var icon: (Icon, Color) {
        switch todo.actionName {
        case "mentioned", "directly_addressed": (.at, .orange)
        case "build_failed": (.x, .red)
        case "unmergeable", "merge_train_removed": (.alertTriangle, .yellow)
        case "review_requested", "approval_required", "added_approver", "review_submitted": (.eye, .indigo)
        case "assigned": (.userFilled, .green)
        default: (todo.targetType == "Issue" ? .circleDot : .bell, .gray)
        }
    }
}
