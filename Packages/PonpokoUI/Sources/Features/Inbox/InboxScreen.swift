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
    }

    public init() {}

    private var shown: [Todo] { pages.items.filter { kind.holds($0.actionName) } }

    public var body: some View {
        GlassList {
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
        .topBar { Chips($kind, Kind.allCases.map { k in .init(k, k.title, count: k == .all || done ? nil : pages.items.count { k.holds($0.actionName) }) }) }
        .screen(done ? T.inboxDone : T.inboxTitle, large: true)
        .toolbar {
            ToolbarItem {
                Menu {
                    Button { done.toggle() } label: { MenuLabel(done ? T.inboxShowWaiting : T.inboxShowDone, done ? .inbox : .checks) }
                    if !done, session.canWrite, !pages.items.isEmpty { Button { asking = true } label: { MenuLabel(T.inboxAllDone, .checklist) } }
                } label: { Image(icon: .dots) }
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
        case .done: if todo.state == "pending", session.canWrite { Button { Task { await finish(todo) } } label: { Image(icon: .check) }.tint(Theme.ok).accessibilityLabel(T.inboxMarkDone) }
        case .copyLink: Button { UIPasteboard.general.string = todo.targetUrl; Haptics.tap(); work.notice = Notice(T.commonCopied, .copy) } label: { Image(icon: .link) }.tint(Theme.fill).accessibilityLabel(T.commonCopyLink)
        case .browser: if let url = URL(string: todo.targetUrl) { Button { UIApplication.shared.open(url) } label: { Image(icon: .externalLink) }.tint(Theme.run).accessibilityLabel(T.commonBrowser) }
        case .share: if let url = URL(string: todo.targetUrl) { ShareLink(item: url) { Image(icon: .share) }.tint(Theme.run).accessibilityLabel(T.commonShare) }
        case .none: EmptyView()
        }
    }

    private func finish(_ todo: Todo) async {
        let old = pages.items
        pages.items.removeAll { $0.id == todo.id }
        session.waiting = max(0, session.waiting - 1)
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
        HStack(alignment: .top, spacing: 12) {
            Avatar(todo.author, size: 38)
                .overlay(alignment: .bottomTrailing) {
                    IconView(icon.0, size: 12, relativeTo: .caption).foregroundStyle(.white).padding(4).background(icon.1, in: .circle).overlay { Circle().strokeBorder(Theme.surface, lineWidth: 1.5) }.offset(x: 5, y: 5)
                }
            VStack(alignment: .leading, spacing: 4) {
                Text(phrase).font(Onest.footnote).foregroundStyle(Theme.text2).lineLimit(2)
                Text(todo.target?.title ?? Prose.summary(todo.body ?? "", most: 120)).font(Onest.body.weight(.medium)).foregroundStyle(Theme.text).lineLimit(2)
                if ["mentioned", "directly_addressed"].contains(todo.actionName), let body = todo.body, body != todo.target?.title {
                    Text(Prose.summary(body, most: 160)).font(Onest.subheadline).foregroundStyle(Theme.text2).lineLimit(2)
                }
                HStack(spacing: 5) {
                    if let where_ = todo.target?.references?.full ?? todo.project?.pathWithNamespace { Text(where_).truncationMode(.head); Text(verbatim: "·") }
                    Text(Ago.words(todo.createdAt)).layoutPriority(1)
                }
                .font(Onest.caption).foregroundStyle(Theme.text3).lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }

    private var icon: (Icon, Color) {
        switch todo.actionName {
        case "mentioned", "directly_addressed": (.at, Theme.run)
        case "build_failed": (.x, Color(hex: 0xC53030))
        case "unmergeable", "merge_train_removed": (.alertTriangle, Color(hex: 0xB45309))
        case "review_requested", "approval_required", "added_approver", "review_submitted": (.eye, Theme.fill)
        case "assigned": (.user, Color(hex: 0x15803D))
        default: (todo.targetType == "Issue" ? .circleDot : .bell, Color(hex: 0x6E6A79))
        }
    }

    private var phrase: String {
        let who = todo.author?.name ?? ""
        return switch todo.actionName {
        case "assigned": T.todoAssigned(name: who)
        case "mentioned": T.todoMentioned(name: who)
        case "directly_addressed": T.todoAddressed(name: who)
        case "review_requested": T.todoReview(name: who)
        case "review_submitted": T.todoReviewed(name: who)
        case "approval_required", "added_approver": T.todoApproval
        case "build_failed": T.todoBuild
        case "unmergeable": T.todoUnmergeable
        case "merge_train_removed": T.todoTrain
        case "marked": T.todoMarked
        case "member_access_requested": T.todoAccess(name: who)
        default: who
        }
    }
}
