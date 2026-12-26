import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// A group's epics, those of its subgroups too.
public struct EpicsScreen: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    var group: String
    @State private var pages = Pages<Epic>()
    @State private var state = "opened"
    @State private var search = ""
    @State private var asked = ""
    @State private var writing = false

    public init(_ group: String) { self.group = group }
    private struct Key: Hashable { var state: String; var asked: String; var changes: Int }

    public var body: some View {
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { EpicRow($0, group: group) }
            ListEnd(pages, retry: load) { Blank(.epic, asked.isEmpty ? T.epicsEmpty : T.searchNothing) }
        }
        .refreshable { await load() }
        .looks(for: $search, prompt: T.issuesSearch, $asked)
        .topBar { Segments($state, [("opened", T.reviewsOpen), ("closed", T.reviewsClosed), ("all", T.commonAll)]) }
        .screen(T.epicsTitle)
        .toolbar { if session.canWrite { ToolbarItem { Button { writing = true } label: { Image(icon: .plus) }.accessibilityLabel(T.epicNew) } } }
        .sheet(isPresented: $writing) { NewEpic(group: group) { router.open(.epic(group, $0.iid)) } }
        .task(id: Key(state: state, asked: asked, changes: session.changes)) { pages.clear(); await load() }
    }

    private func load() async {
        let (group, state, asked) = (group, state, asked)
        await pages.load(asked.isEmpty ? "epics \(group) \(state)" : nil, session) { try await Slice($0.page(Calls.epics(group, state: state, search: asked.isEmpty ? nil : asked), Int($1 ?? "1") ?? 1)) }
    }
}

/// An epic: what it is about, when, and the epics and issues it is made of.
public struct EpicScreen: View {
    nonisolated struct Whole: Codable, Sendable { var epic: Epic; var epics: [Epic]; var issues: [Issue] }
    @Environment(\.dismiss) private var dismiss
    @Environment(Router.self) private var router
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var group: String
    var iid: Int
    @State private var whole = Loaded<Whole>()
    @State private var talk: Talk?
    @State private var sheet: Sheet?
    @State private var deleting = false
    private enum Sheet: String, Identifiable { case comment, title, text, labels, start, due, issue, epic; var id: String { rawValue } }

    public init(_ group: String, _ iid: Int) { self.group = group; self.iid = iid }
    private var place: Whereabouts { Whereabouts(project: nil, group: group) }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            let epic = whole.epic, open = epic.state == "opened"
            Grouped(glow: open ? .orange : Theme.merged) {
                Section {
                    OldNote(from: self.whole.from, failure: self.whole.failure)
                    header(epic, open: open)
                }
                .pageHead()
                Section {
                    if let text = epic.description, !text.allSatisfy(\.isWhitespace) {
                        ProseView(text, in: place, tick: session.canWrite ? { task, on in Task { await set(["description": .string(Prose.tick(text, task: task, on))]) } } : nil).padding(.vertical, 4)
                    }
                    if let talk { SubjectCheers(talk).listRowSeparator(.hidden) }
                }
                Section {
                    row(T.mrLabels, .tag, .orange, .labels, epic.labels.map { $0.isEmpty ? T.commonNone : String($0.count) } ?? T.commonNone)
                    row(T.dayStart, .calendar, .teal, .start, epic.startDate.map(Day.words) ?? T.commonNone)
                    row(T.issueDue, .calendarDue, .pink, .due, epic.dueDate.map(Day.words) ?? T.commonNone)
                }
                if !whole.epics.isEmpty || session.canWrite {
                    Part(T.epicsTitle) {
                        ForEach(whole.epics) { EpicRow($0, group: group) }
                        if session.canWrite { Button { sheet = .epic } label: { Label(T.epicNewPart, .plus) } }
                    }
                }
                if !whole.issues.isEmpty || session.canWrite {
                    Section {
                        if !whole.issues.isEmpty { ProgressLine(whole.issues.count { $0.state == "closed" }, of: whole.issues.count).padding(.vertical, 8) }
                        ForEach(whole.issues) { IssueRow($0) }
                        if session.canWrite { Button { sheet = .issue } label: { Label(T.epicAddIssue, .plus) } }
                    } header: {
                        HStack { Text(T.issuesTitle); if !whole.issues.isEmpty { Text("\(whole.issues.count { $0.state == "closed" })/\(whole.issues.count)").monospacedDigit() } }
                    }
                }
                if let talk { Conversation(talk, place: place) }
            }
            .follows(talk)
            .listSectionSpacing(20)
            .refreshable { await load() }
            .toolbar {
                if session.canWrite {
                    ToolbarItem(placement: .bottomBar) { Button { sheet = .comment } label: { Label(T.talkComment, .edit) } }
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) { Button { Task { await set(["state_event": open ? "close" : "reopen"]) } } label: { Text(open ? T.issueClose : T.issueReopen).fontWeight(.semibold) } }
                }
            }
        }
        .screen("&\(iid)")
        .navigationSubtitle(group.split(separator: "/").last.map(String.init) ?? "")
        .ownBar()
        .toolbar { ToolbarItem { menu } }
        .sheet(item: $sheet, content: sheets)
        .confirmationDialog(T.epicDeleteAsk, isPresented: $deleting, titleVisibility: .visible) { Button(T.commonDelete, role: .destructive) { Task { await delete() } } } message: { Text(T.commonNoReturn) }
        .keeping(every: 90, id: session.changes, load)
    }

    private func header(_ epic: Epic, open: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let parent = epic.parentIid {
                Button { router.open(.epic(group, parent)) } label: {
                    HStack(spacing: 6) { Image(icon: .epic).imageScale(.small); Text("&\(parent)"); Image(icon: .chevronRight).imageScale(.small).foregroundStyle(.tertiary) }.font(.subheadline.weight(.medium)).foregroundStyle(.secondary).contentShape(.rect)
                }
                .buttonStyle(.plain).accessibilityLabel(T.issuePartOf(name: "&\(parent)"))
            }
            Flow(spacing: 8) {
                open ? StatePill(T.stateOpen, .epic, .orange) : StatePill(T.stateClosed, .circleCheckFilled, Theme.merged)
                if epic.confidential == true { StatePill(T.issueConfidential, .eyeOff, Theme.warn) }
            }
            Text(epic.title).font(.title.weight(.bold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                Avatar(epic.author, size: 28)
                Text("\(Text(epic.author?.name ?? "").foregroundStyle(.primary).fontWeight(.medium)) · \(Ago.words(epic.createdAt))").font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            if let labels = epic.labels, !labels.isEmpty { Flow { ForEach(labels, id: \.name) { LabelChip($0) } } }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func row(_ title: String, _ icon: Icon, _ color: Color, _ field: Sheet, _ value: String) -> some View {
        let label = TileLabel(title, icon, color, value: value)
        if session.canWrite { Button { sheet = field } label: { label.contentShape(.rect) }.foregroundStyle(.primary) } else { label }
    }

    private var menu: some View {
        Menu {
            if let epic = whole.value?.epic {
                if let url = URL(string: epic.webUrl) { WebActions(url) }
                Button { router.open(.group(group)) } label: { Label(T.epicOpenGroup, .usersGroup) }
                Button { UIPasteboard.general.string = epic.references?.full ?? "\(group)&\(iid)" } label: { Label(T.commonCopyRef, .hash) }
                if session.canWrite {
                    Divider()
                    Button { sheet = .title } label: { Label(T.mrEditTitle, .pencil) }
                    Button { sheet = .text } label: { Label(T.mrEditDescription, .fileText) }
                    Button { Task { await set(["confidential": .bool(epic.confidential != true)]) } } label: { Label(epic.confidential == true ? T.issueMakePublic : T.issueMakeConfidential, epic.confidential == true ? .eye : .eyeOff) }
                    Divider()
                    Button(role: .destructive) { deleting = true } label: { Label(T.epicDelete, .trash) }
                }
            }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    @ViewBuilder private func sheets(_ sheet: Sheet) -> some View {
        let epic = whole.value?.epic
        switch sheet {
        case .comment: Composer(T.talkComment, key: "comment \(group)&\(iid)", place: place) { await talk?.say($0) ?? false }
        case .title: LineEditor(title: T.mrEditTitle, text: epic?.title ?? "") { await set(["title": .string($0)]) }
        case .text: Composer(T.mrEditDescription, start: epic?.description ?? "", place: place) { await set(["description": .string($0)]) }
        case .labels: LabelsPicker(in: .group(group), chosen: (epic?.labels ?? []).map(\.name)) { await set(["labels": .string($0.joined(separator: ","))]) }
        // a day set by hand; without the flag the server would take it from the milestones
        case .start: DayPicker(T.dayStart, chosen: epic?.startDate) { await set(["start_date_is_fixed": .bool($0 != nil), "start_date_fixed": $0.map(JSON.string) ?? .null]) }
        case .due: DayPicker(T.issueDue, chosen: epic?.dueDate) { await set(["due_date_is_fixed": .bool($0 != nil), "due_date_fixed": $0.map(JSON.string) ?? .null]) }
        case .issue: IssuePicker(T.epicAddIssue, in: .group(group)) { issue in
            guard await work.act(nil, { _ = try await session.gitlab.run(Calls.add(group, epic: iid, issue: issue.id)) }) else { return false }
            session.changes += 1
            return true
        }
        case .epic: NewEpic(group: group, parent: epic?.id) { _ in }
        }
    }

    private func load() async {
        let (group, iid) = (group, iid)
        await whole.load("epic \(group)&\(iid)", session) { gitlab in
            async let epics = try? gitlab.get(Calls.epics(group, in: iid))
            async let issues = try? gitlab.all(Calls.issues(group, in: iid), most: 200)
            return try await Whole(epic: gitlab.get(Calls.epic(group, iid)), epics: epics ?? [], issues: issues ?? [])
        }
        // its comments are asked for by the number it has on the whole server
        guard let id = whole.value?.epic.id else { return }
        let talk = talk ?? Talk(.epic(group, id: id, iid: iid), session, work)
        self.talk = talk
        await talk.load()
    }

    @discardableResult private func set(_ fields: [String: JSON]) async -> Bool {
        let ok = await work.act(nil) { _ = try await session.gitlab.run(Calls.update(group, epic: iid, fields)) }
        if ok { session.changes += 1 } else { await load() }
        return ok
    }

    private func delete() async {
        guard await work.act(T.epicDeleted, { _ = try await session.gitlab.run(Calls.delete(group, epic: iid)) }) else { return }
        dismiss()
        session.changes += 1
    }
}

struct NewEpic: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var group: String
    var parent: Int?
    var made: (Epic) -> Void
    @State private var title = ""
    @State private var text = ""
    @State private var labels: [String] = []
    @State private var start: String?
    @State private var due: String?
    @State private var confidential = false
    @State private var picking: Field?
    @State private var busy = false
    @FocusState private var focused: Bool
    private enum Field: String, Identifiable { case labels, start, due; var id: String { rawValue } }

    var body: some View {
        NavigationStack {
            Grouped {
                Section {
                    TextField(T.issueTitle, text: $title, axis: .vertical).font(.headline).focused($focused)
                    TextField(T.issueDescription, text: $text, axis: .vertical).lineLimit(5...16)
                }
                Section {
                    row(T.mrLabels, .tag, .orange, .labels, labels.isEmpty ? T.commonNone : labels.count == 1 ? labels[0] : String(labels.count))
                    row(T.dayStart, .calendar, .teal, .start, start.map(Day.words) ?? T.commonNone)
                    row(T.issueDue, .calendarDue, .pink, .due, due.map(Day.words) ?? T.commonNone)
                    Toggle(isOn: $confidential) { TileLabel(T.issueConfidential, .eyeOff, .gray) }
                }
            }
            .screen(T.epicNew)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonCreate, busy: busy, action: create).disabled(title.allSatisfy(\.isWhitespace)) }
            }
            .sheet(item: $picking) { field in
                switch field {
                case .labels: LabelsPicker(in: .group(group), chosen: labels) { labels = $0; return true }
                case .start: DayPicker(T.dayStart, chosen: start) { start = $0; return true }
                case .due: DayPicker(T.issueDue, chosen: due) { due = $0; return true }
                }
            }
        }
        .interactiveDismissDisabled(!title.isEmpty || !text.isEmpty)
        .onAppear { focused = true }
    }

    private func row(_ title: String, _ icon: Icon, _ color: Color, _ field: Field, _ value: String) -> some View {
        Button { picking = field } label: { TileLabel(title, icon, color, value: value).contentShape(.rect) }.foregroundStyle(.primary)
    }

    private func create() {
        busy = true
        Task {
            var more: [String: JSON] = ["description": .string(text)], epic: Epic?
            if !labels.isEmpty { more["labels"] = .string(labels.joined(separator: ",")) }
            if let start { more["start_date_is_fixed"] = true; more["start_date_fixed"] = .string(start) }
            if let due { more["due_date_is_fixed"] = true; more["due_date_fixed"] = .string(due) }
            if let parent { more["parent_id"] = .int(parent) }
            if confidential { more["confidential"] = true }
            let ok = await work.act(T.epicCreated) { epic = try await session.gitlab.get(Calls.createEpic(group, title: title, more)) }
            busy = false
            guard ok, let epic else { return }
            session.changes += 1
            dismiss()
            made(epic)
        }
    }
}
