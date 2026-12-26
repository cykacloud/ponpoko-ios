import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts
import Vault

/// GitLab's to-dos: what waits for an answer.
public struct InboxScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var pages = Pages<Todo>()
    @State private var done = false
    @State private var kind = Kind.all
    @State private var asking = false

    enum Kind: Hashable, CaseIterable {
        case all, mentions, reviews, assigned, builds
        func holds(_ action: String) -> Bool {
            switch self {
            case .all: true
            case .mentions: ["mentioned", "directly_addressed"].contains(action)
            case .reviews: ["review_requested", "approval_required", "review_submitted", "added_approver"].contains(action)
            case .assigned: ["assigned", "marked"].contains(action)
            case .builds: ["build_failed", "unmergeable", "merge_train_removed"].contains(action)
            }
        }
        var title: String { switch self { case .all: T.commonAll; case .mentions: T.inboxMentions; case .reviews: T.inboxReviews; case .assigned: T.inboxAssigned; case .builds: T.inboxBuilds } }
        var icon: Icon { switch self { case .all: .inboxFull; case .mentions: .at; case .reviews: .eye; case .assigned: .userFilled; case .builds: .bolt } }
        var color: Color { switch self { case .all: .blue; case .mentions: .orange; case .reviews: .indigo; case .assigned: .green; case .builds: .red } }
    }

    public init() {}

    private var shown: [Todo] { pages.items.filter { kind.holds($0.actionName) } }

    public var body: some View {
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(shown) { todo in
                TodoRow(todo: todo)
                    .swipeActions(edge: .leading, allowsFullSwipe: true) { swipe(work.preferences.leading, todo) }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) { swipe(work.preferences.trailing, todo) }
            }
            if shown.isEmpty, !pages.items.isEmpty, pages.next == nil { empty } else { ListEnd(pages, retry: load) { empty } }
        }
        .animation(.snappy, value: shown.map(\.id))
        .refreshable { await load() }
        .topBar { Categories($kind, Kind.allCases.map { k in .init(k, k.title, k.icon, k.color, count: done ? nil : k == .all ? session.waiting : pages.items.count { k.holds($0.actionName) }) }) }
        .screen(done ? T.inboxDone : T.inboxTitle, large: true)
        .toolbar {
            ToolbarItem {
                Menu {
                    Picker("", selection: $done) { Label(T.inboxShowWaiting, .inbox).tag(false); Label(T.inboxShowDone, .checks).tag(true) }.pickerStyle(.inline).labelsHidden()
                    if !done, session.canWrite, !pages.items.isEmpty { Button { asking = true } label: { Label(T.inboxAllDone, .checklist) } }
                } label: { Image(icon: .filter) }
                    .accessibilityLabel(T.commonMore)
            }
        }
        .confirmationDialog(T.inboxAllDoneAsk, isPresented: $asking, titleVisibility: .visible) { Button(T.inboxAllDone) { Task { await finishAll() } } }
        .task(id: done) { pages.clear(); await load() }
        .keeping(every: 90, id: session.changes) { if pages.asked { await load() } }
    }

    private var empty: some View { Blank(.checks, done ? T.inboxEmptyDone : T.inboxEmpty, done ? nil : T.inboxEmptyText) }

    private func load() async {
        let done = done
        await pages.load(done ? "todos done" : "todos", session) { try await Slice($0.page(Calls.todos(done: done), Int($1 ?? "1") ?? 1)) }
        if !done { await session.count() }
    }

    @ViewBuilder private func swipe(_ action: Preferences.Swipe, _ todo: Todo) -> some View {
        switch action {
        case .done: if todo.state == "pending", session.canWrite { Button { Task { await finish(todo) } } label: { Label(T.inboxMarkDone, .check) }.tint(.blue) }
        case .copyLink: Button { UIPasteboard.general.string = todo.targetUrl; Haptics.tap(); work.notice = Notice(T.commonCopied, .copy) } label: { Label(T.commonCopyLink, .link) }.tint(.gray)
        case .browser: if let url = URL(string: todo.targetUrl) { Button { UIApplication.shared.open(url) } label: { Label(T.commonBrowser, .browser) }.tint(.indigo) }
        case .share: if let url = URL(string: todo.targetUrl) { ShareLink(item: url) { Label(T.commonShare, .share) }.tint(.indigo) }
        case .none: EmptyView()
        }
    }

    private func finish(_ todo: Todo) async {
        let old = pages.items
        pages.items.removeAll { $0.id == todo.id }
        session.waiting = max(0, session.waiting - 1)
        // without a connection it is done here, and there when there is one
        if !Reach.shared.online { session.post.leave(.todoDone(todo.id)); return }
        if await !work.act({ _ = try await session.gitlab.run(Calls.done(todo: todo.id)) }) { pages.items = old; await session.count() }
    }
    private func finishAll() async {
        if await work.act(T.inboxAllDoneDone, { _ = try await session.gitlab.run(Calls.allTodosDone) }) { pages.clear(); await load() }
    }
}

private extension Workspace {
    func act(_ work: () async throws -> Void) async -> Bool { await act(nil, work) }
}

struct TodoRow: View {
    @Environment(Session.self) private var session
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.openURL) private var openURL
    var todo: Todo

    var body: some View {
        let url = URL(string: todo.targetUrl)
        if let url, let place = Place(url: url, on: session.instance) {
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
                Text(mentioned && body != todo.target?.title && !body.isEmpty ? body : phrase).font(.subheadline).foregroundStyle(.secondary).lineLimit(large ? 4 : 2)
                if let place = todo.target?.references?.full ?? todo.project?.pathWithNamespace { Text(place).font(.footnote).foregroundStyle(.tertiary).lineLimit(1).truncationMode(.head) }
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

    private var phrase: String {
        switch todo.actionName {
        case "assigned": T.todoAssigned
        case "mentioned": T.todoMentioned
        case "directly_addressed": T.todoAddressed
        case "review_requested": T.todoReview
        case "review_submitted": T.todoReviewed
        case "approval_required", "added_approver": T.todoApproval
        case "build_failed": T.todoBuild
        case "unmergeable": T.todoUnmergeable
        case "merge_train_removed": T.todoTrain
        case "marked": T.todoMarked
        case "member_access_requested": T.todoAccess
        default: todo.actionName.replacing("_", with: " ")
        }
    }
}
