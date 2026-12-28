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
    func load(done: Bool) async {
        await withTaskGroup { group in
            for part in parts { group.addTask { await part.pages.load(done ? "todos done" : "todos", part.session) { try await Slice($0.page(Calls.todos(done: done), Int($1 ?? "1") ?? 1)) } } }
        }
    }
    func more() async { await edge?.pages.more() }
}

/// GitLab's to-dos: what waits for an answer.
public struct InboxScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var basket = Basket()
    @State private var done = false
    @State private var kind = Kind.all
    @State private var asking = false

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
        Feed {
            ForEach(basket.parts) { part in
                if !basket.isMany { OldNote(from: part.pages.from, failure: part.pages.failure) } else if let failure = part.pages.failure, basket.failure == nil {
                    Label("\(part.session.instance.name): \(failure.words)", failure.icon).font(.footnote).foregroundStyle(Theme.warn)
                }
            }
            ForEach(shown) { item in
                TodoRow(todo: item.todo, own: item.session.id == session.id, from: basket.isMany ? item.session : nil)
                    // pictures and links are the owner's
                    .environment(item.session)
                    .swipeActions(edge: .leading, allowsFullSwipe: true) { swipe(work.preferences.leading, item) }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) { swipe(work.preferences.trailing, item) }
            }
            if basket.hasMore { ProgressView().frame(maxWidth: .infinity).listRowBackground(Color.clear).listRowSeparator(.hidden).id(items.count).task { await basket.more() } } else if shown.isEmpty {
                if !basket.isEmpty { empty } else if let failure = basket.failure { Trouble(failure, retry: load) } else if basket.busy { Skeleton() } else { empty }
            }
        }
        .animation(.snappy, value: shown.map(\.id))
        .refreshable { await load() }
        .topBar { Categories($kind, Kind.allCases.map { k in .init(k, k.title, k.icon, k.color, count: done ? nil : k == .all ? work.waiting : items.count { k.holds($0.todo) }) }) }
        .screen(done ? T.inboxDone : T.inboxTitle, large: true)
        .toolbar {
            ToolbarItem {
                Menu {
                    Picker("", selection: $done) { Label(T.inboxShowWaiting, .inbox).tag(false); Label(T.inboxShowDone, .checks).tag(true) }.pickerStyle(.inline).labelsHidden()
                    if work.book.accounts.count > 1 {
                        Picker("", selection: Bindable(work).preferences.allInboxes) { Label(session.instance.name, .user).tag(false); Label(T.inboxEverybody, .users).tag(true) }.pickerStyle(.inline).labelsHidden()
                    }
                    if !done, session.canWrite, !basket.isEmpty { Button { asking = true } label: { Label(T.inboxAllDone, .checklist) } }
                } label: { Image(icon: .filter) }
                    .accessibilityLabel(T.commonMore)
            }
        }
        .confirmationDialog(T.inboxAllDoneAsk, isPresented: $asking, titleVisibility: .visible) { Button(T.inboxAllDone) { Task { await finishAll() } } } message: { if basket.isMany { Text(T.inboxAllDoneEverybody) } }
        .task(id: "\(done) \(many)") { basket.gather(many ? work.everybody : [session]); basket.clear(); await load() }
        .keeping(every: 90, id: session.changes) { if basket.asked { await load() } }
    }

    private var empty: some View { Blank(.checks, done ? T.inboxEmptyDone : T.inboxEmpty, done ? nil : T.inboxEmptyText) }

    private func load() async {
        let done = done
        await basket.load(done: done)
        if !done { for part in basket.parts { work.courier.saw(part.pages.items, of: part.id) }; await work.count() }
    }

    @ViewBuilder private func swipe(_ action: Preferences.Swipe, _ item: Basket.Item) -> some View {
        let todo = item.todo
        switch action {
        case .done: if todo.state == "pending", item.session.canWrite { Button { Task { await finish(item) } } label: { Label(T.inboxMarkDone, .check) }.tint(.blue) }
        case .copyLink: Button { UIPasteboard.general.string = todo.targetUrl; Haptics.tap(); work.notice = Notice(T.commonCopied, .copy) } label: { Label(T.commonCopyLink, .link) }.tint(.gray)
        case .browser: if let url = URL(string: todo.targetUrl) { Button { UIApplication.shared.open(url) } label: { Label(T.commonBrowser, .browser) }.tint(.indigo) }
        case .share: if let url = URL(string: todo.targetUrl) { ShareLink(item: url) { Label(T.commonShare, .share) }.tint(.indigo) }
        case .none: EmptyView()
        }
    }

    private func finish(_ item: Basket.Item) async {
        guard let pages = basket.parts.first(where: { $0.id == item.session.id })?.pages else { return }
        let old = pages.items, owner = item.session, id = item.todo.id
        pages.items.removeAll { $0.id == id }
        owner.waiting = max(0, owner.waiting - 1)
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
