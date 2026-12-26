import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// A board: columns side by side, cards that are carried between them.
public struct BoardScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var width
    var space: Space
    var wanted: Int?
    @State private var desk: BoardDesk?
    @State private var shown: String?
    @State private var sheet: Sheet?
    @State private var writing: Preset?
    @State private var deleting = false

    private enum Sheet: String, Identifiable { case create, rename, column; var id: String { rawValue } }
    /// A new issue that falls into a column at once.
    private struct Preset: Identifiable { var column: String; var labels: [String]; var id: String { column } }

    public init(_ space: Space, _ id: Int? = nil) { self.space = space; wanted = id }

    public var body: some View {
        ZStack {
            Backdrop()
            if let desk { content(desk) } else { ProgressView().controlSize(.large) }
        }
        .screen(desk?.board?.name ?? T.boardsTitle)
        .navigationSubtitle(space.raw.split(separator: "/").last.map(String.init) ?? "")
        .ownBar()
        .toolbarTitleMenu { if let desk, desk.board != nil { boards(desk) } }
        .toolbar {
            if let desk, desk.board != nil {
                ToolbarItem { FilterButton(Bindable(desk).filter, in: space, ordered: false) }
                if session.canWrite { ToolbarItem { Button { sheet = .column } label: { Image(icon: .plus) }.accessibilityLabel(T.boardAddColumn) } }
            }
        }
        .sheet(item: $sheet) { sheet in
            if let desk {
                switch sheet {
                case .create: LineEditor(title: T.boardNew, text: "") { await desk.create($0) }
                case .rename: LineEditor(title: T.boardRename, text: desk.board?.name ?? "") { await desk.rename($0) }
                case .column: NewColumn(space: space, taken: Set(desk.columns.map(\.title))) { await desk.add($0) }
                }
            }
        }
        .sheet(item: $writing) { preset in NewIssue(project: space.project, group: space.isGroup ? space.raw : nil, labels: preset.labels) { _ in Task { await desk?.load() } } }
        .confirmationDialog(T.boardDeleteAsk, isPresented: $deleting, titleVisibility: .visible) { Button(T.commonDelete, role: .destructive) { Task { await desk?.remove() } } } message: { Text(T.boardDeleteText) }
        .keeping(every: 60) {
            let one = desk ?? BoardDesk(space, session, work)
            let first = desk == nil
            desk = one
            await one.load(first ? wanted : nil)
        }
        .onChange(of: desk?.filter) { old, _ in if old != nil { Task { await desk?.narrow() } } }
    }

    @ViewBuilder private func content(_ desk: BoardDesk) -> some View {
        if desk.board != nil {
            GeometryReader { g in
                let one = width == .compact ? min(g.size.width - 48, 420) : 320
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(desk.columns) { column in
                            ColumnView(desk: desk, column: column, foot: g.safeAreaInsets.bottom) { writing = Preset(column: column.id, labels: (column.type == "label" ? [column.title] : []) + desk.filter.labels) }
                                .frame(width: one)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollIndicators(.hidden)
                .contentMargins(.horizontal, 16, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $shown, anchor: .leading)
                .ignoresSafeArea(edges: .bottom)
                .safeAreaBar(edge: .top) { if CGFloat(desk.columns.count) * (one + 12) > g.size.width { Strip(desk: desk, shown: $shown).padding(.bottom, 8) } }
            }
        } else if let failure = desk.failure { ScrollView { Trouble(failure) { await desk.load() }.padding(.top, 80) } } else if desk.asked {
            Blank(.board, T.boardsEmpty) { if session.canWrite { Button(T.boardNew) { sheet = .create }.mainButton(.regular) } }
        } else { ProgressView().controlSize(.large) }
    }

    @ViewBuilder private func boards(_ desk: BoardDesk) -> some View {
        if desk.boards.count > 1 {
            Picker(T.boardsTitle, selection: Binding { desk.board?.id ?? 0 } set: { id in shown = nil; Task { await desk.load(id) } }) { ForEach(desk.boards) { Text($0.name).tag($0.id) } }.pickerStyle(.inline)
        }
        if session.canWrite {
            Button { sheet = .rename } label: { Label(T.boardRename, .pencil) }
            Button { sheet = .create } label: { Label(T.boardNew, .plus) }
            if desk.boards.count > 1 { Button(role: .destructive) { deleting = true } label: { Label(T.boardDelete, .trash) } }
        }
        if let id = desk.board?.id { WebActions(session.instance.page(space, "-/boards/\(id)")) }
    }
}

/// All the columns in a line: which one is seen, how much is in each, and somewhere to drop a card that goes far.
private struct Strip: View {
    var desk: BoardDesk
    @Binding var shown: String?

    var body: some View {
        let current = shown ?? desk.columns.first?.id
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: 8) { ForEach(desk.columns) { c in Chip(desk: desk, column: c, on: c.id == current) { withAnimation(.snappy) { shown = c.id } }.id(c.id) } }
            }
            .scrollIndicators(.hidden)
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .onChange(of: current) { _, new in withAnimation(.snappy) { reader.scrollTo(new, anchor: .center) } }
        }
    }

    private struct Chip: View {
        var desk: BoardDesk
        var column: Board.Column
        var on: Bool
        var open: () -> Void
        @State private var over = false

        var body: some View {
            Button { Haptics.tap(); open() } label: {
                HStack(spacing: 6) {
                    Circle().fill(column.tint).frame(width: 8, height: 8)
                    Text(column.name).lineLimit(1)
                }
                .font(.subheadline.weight(on ? .semibold : .regular)).foregroundStyle(.primary)
                .padding(.horizontal, 12).frame(minHeight: 36)
                .background(over ? AnyShapeStyle(Theme.accent.opacity(0.3)) : on ? AnyShapeStyle(Color(uiColor: .secondarySystemFill)) : AnyShapeStyle(.clear), in: .capsule)
                .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
            .dropDestination(for: String.self) { items, _ in
                guard let (from, card) = items.first.flatMap(desk.find) else { return false }
                withAnimation(.snappy) { desk.move(card, from: from, to: column, first: true) }
                return true
            } isTargeted: { over = $0 }
            // a card held over a name for a moment brings its column
            .task(id: over) { if over, (try? await Task.sleep(for: .milliseconds(600))) != nil { open() } }
        }
    }
}

extension Board.Column {
    var tint: Color { type == "closed" ? Theme.merged : type == "backlog" ? Theme.ok : color.flatMap(Color.init(css:)) ?? .gray }
    /// The first and the last are named by the server in its own language.
    var name: String { type == "closed" ? T.stateClosed : type == "backlog" ? T.stateOpen : title.components(separatedBy: "::").last ?? title }
}

private struct ColumnView: View {
    @Environment(Session.self) private var session
    var desk: BoardDesk
    var column: Board.Column
    var foot: CGFloat
    var write: () -> Void
    @State private var over = false
    @State private var before: Int?
    @State private var removing = false

    var body: some View {
        let lane = desk.lane(column)
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(lane.cards) { card in
                    CardView(card: card, column: column, group: desk.space.isGroup)
                        .contextMenu { menu(card) }
                        .draggableCard(card, on: session.canWrite)
                        .padding(.top, before == card.id ? 32 : 0)
                        .dropDestination(for: String.self) { items, _ in drop(items, before: card) } isTargeted: { on in withAnimation(.snappy(duration: 0.2)) { if on { before = card.id } else if before == card.id { before = nil } } }
                }
                if lane.next != nil { ProgressView().frame(maxWidth: .infinity).padding().id(lane.cards.count).task { await desk.more(column) } }
                if lane.cards.isEmpty {
                    if let failure = lane.failure { Trouble(failure) { await desk.fill(column) } } else if !lane.asked { ForEach(0..<3, id: \.self) { _ in RoundedRectangle(cornerRadius: 16).fill(Theme.surface).frame(height: 88).opacity(0.6) }.accessibilityHidden(true) } else {
                        Text(T.boardEmptyColumn).font(.subheadline).foregroundStyle(.tertiary).frame(maxWidth: .infinity, minHeight: 88)
                    }
                }
            }
            .padding(.bottom, 24 + foot)
            .animation(.snappy, value: lane.cards.map(\.id))
        }
        .scrollIndicators(.hidden)
        .refreshable { await desk.load() }
        .safeAreaInset(edge: .top, spacing: 8) { header(lane) }
        .containerRelativeFrame(.vertical, alignment: .top)
        .background { if over { RoundedRectangle(cornerRadius: 20).fill(Theme.accent.opacity(0.15)).padding(-6) } }
        .dropDestination(for: String.self) { items, _ in drop(items, before: nil) } isTargeted: { over = $0 }
        .task(id: column.id) { if !lane.asked { await desk.fill(column) } }
        .confirmationDialog(T.columnRemoveAsk(name: column.name), isPresented: $removing, titleVisibility: .visible) { Button(T.columnRemove, role: .destructive) { Task { await desk.remove(column) } } } message: { Text(T.columnRemoveText) }
    }

    private func header(_ lane: BoardDesk.Lane) -> some View {
        HStack(spacing: 8) {
            Circle().fill(column.tint).frame(width: 10, height: 10)
            Text(column.name).font(.headline).lineLimit(1).accessibilityAddTraits(.isHeader)
            Text(String(lane.count)).font(.headline).foregroundStyle(.secondary).monospacedDigit().contentTransition(.numericText())
            Spacer(minLength: 0)
            if session.canWrite {
                if column.own {
                    Menu {
                        if let place = desk.place(column, by: -1) { Button { Task { await desk.shift(column, to: place) } } label: { Label(T.columnLeft, systemImage: "arrow.left") } }
                        if let place = desk.place(column, by: 1) { Button { Task { await desk.shift(column, to: place) } } label: { Label(T.columnRight, .arrowRight) } }
                        Button(role: .destructive) { removing = true } label: { Label(T.columnRemove, .trash) }
                    } label: { Image(icon: .dots).frame(width: 36, height: 36).contentShape(.rect) }
                        .accessibilityLabel(T.columnMore(name: column.name))
                }
                if column.type != "closed" { Button(action: write) { Image(icon: .plus).fontWeight(.medium).frame(width: 36, height: 36).contentShape(.rect) }.accessibilityLabel(T.columnNewIssue(name: column.name)) }
            }
        }
        .foregroundStyle(.primary)
        .buttonStyle(.plain)
        .padding(.leading, 4).frame(minHeight: 36)
    }

    @ViewBuilder private func menu(_ card: Issue) -> some View {
        if session.canWrite {
            Menu { ForEach(desk.columns.filter { $0.id != column.id }) { to in Button(to.name) { withAnimation(.snappy) { desk.move(card, from: column, to: to, first: true) } } } } label: { Label(T.cardMove, .arrowRight) }
            if let first = desk.lane(column).cards.first, first.id != card.id { Button { withAnimation(.snappy) { desk.move(card, from: column, to: column, before: first) } } label: { Label(T.cardTop, .arrowUp) } }
        }
        if let url = URL(string: card.webUrl) { WebActions(url) }
    }

    private func drop(_ items: [String], before card: Issue?) -> Bool {
        before = nil
        guard let (from, moved) = items.first.flatMap(desk.find) else { return false }
        withAnimation(.snappy) { desk.move(moved, from: from, to: column, before: card) }
        return true
    }
}

private extension View {
    /// A card is carried as its address: dropped into a message, it is a link.
    @ViewBuilder func draggableCard(_ card: Issue, on: Bool) -> some View { if on { draggable(card.webUrl) } else { self } }
}

private struct CardView: View {
    var card: Issue
    var column: Board.Column
    var group: Bool

    var body: some View {
        let open = card.state == "opened"
        NavigationLink(value: Place.issue(ProjectID(path: card.path), card.iid)) {
            VStack(alignment: .leading, spacing: 8) {
                Text(card.title).font(.body.weight(.medium)).foregroundStyle(open ? .primary : .secondary).lineLimit(4).multilineTextAlignment(.leading)
                // the column says its own label already
                let labels = (card.labels ?? []).filter { column.type != "label" || $0.name != column.title }
                if !labels.isEmpty { Flow { ForEach(labels, id: \.name) { LabelChip($0) } } }
                HStack(alignment: .bottom, spacing: 8) {
                    Flow(spacing: 8) {
                        Meta(group ? "\(card.path.split(separator: "/").last ?? "") #\(card.iid)" : "#\(card.iid)")
                        if card.confidential == true { Image(icon: .eyeOff).font(.footnote).foregroundStyle(Theme.warn).accessibilityLabel(T.issueConfidential) }
                        if let due = card.dueDate { Mark(Day.words(due), .calendar, Day.isPast(due) && open ? Theme.bad : .secondary) }
                        if let title = card.milestone?.title { Meta(title, .flag) }
                        if let n = card.userNotesCount, n > 0 { Meta(String(n), .message) }
                    }
                    Spacer(minLength: 0)
                    if let people = card.assignees, !people.isEmpty { Faces(people, size: 24) }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: .rect(cornerRadius: 16, style: .continuous))
            .contentShape(.rect(cornerRadius: 16))
            .contentShape(.dragPreview, .rect(cornerRadius: 16))
            .contentShape(.contextMenuPreview, .rect(cornerRadius: 16))
        }
        .buttonStyle(Pressed())
        .accessibilityElement(children: .combine)
    }
}

/// A label that isn't on the board yet becomes a column.
private struct NewColumn: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    var space: Space
    var taken: Set<String>
    var add: (GitLabAPI.Label) async -> Bool
    @State private var found: [GitLabAPI.Label]?
    @State private var search = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Grouped {
                if let found {
                    let shown = found.filter { !taken.contains($0.name) && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)) }
                    if shown.isEmpty { Blank(.tag, search.isEmpty ? T.columnNoLabels : T.searchNothing) }
                    Section {
                        ForEach(shown, id: \.name) { label in
                            Button { busy = true; Task { if await add(label) { dismiss() }; busy = false } } label: {
                                HStack(spacing: 12) { Circle().fill(Color(css: label.color) ?? .gray).frame(width: 12, height: 12); Text(label.name); Spacer() }.contentShape(.rect)
                            }
                            .foregroundStyle(.primary)
                        }
                    } footer: { if !shown.isEmpty { Text(T.columnHint) } }
                } else { Skeleton() }
            }
            .disabled(busy)
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always))
            .screen(T.boardAddColumn)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
            .task { found = (try? await session.gitlab.all(Calls.labels(in: space))) ?? [] }
        }
        .presentationDetents([.medium, .large])
    }
}
