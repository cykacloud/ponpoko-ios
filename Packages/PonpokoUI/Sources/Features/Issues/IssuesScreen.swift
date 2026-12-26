import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// My issues, wherever they are.
public struct IssuesScreen: View {
    @Environment(Session.self) private var session
    @State private var pages = Pages<Issue>()
    @State private var scope = Calls.Scope.assigned

    public init() {}
    private struct Key: Hashable { var scope: Calls.Scope; var changes: Int }

    public var body: some View {
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { IssueRow($0) }
            ListEnd(pages, retry: load) { Blank(.circleDot, scope == .assigned ? T.issuesEmptyAssigned : T.issuesEmptyCreated) }
        }
        .refreshable { await load() }
        .topBar { Segments($scope, [(.assigned, T.issuesAssigned), (.created, T.issuesCreated)]) }
        .screen(T.issuesTitle, large: true)
        .task(id: Key(scope: scope, changes: session.changes)) { pages.clear(); await load() }
    }

    private func load() async {
        let scope = scope
        await pages.load("issues \(scope.rawValue)", session) { try await Slice($0.page(Calls.issues(scope), Int($1 ?? "1") ?? 1)) }
    }
}

/// A project's issues.
public struct ProjectIssuesScreen: View {
    @Environment(Session.self) private var session
    var project: ProjectID
    @State private var pages = Pages<Issue>()
    @State private var state = "opened"
    @State private var search = ""
    @State private var asked = ""
    @State private var writing = false

    public init(_ project: ProjectID) { self.project = project }
    private struct Key: Hashable { var state: String; var search: String; var changes: Int }

    public var body: some View {
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { IssueRow($0, showsProject: false) }
            ListEnd(pages, retry: load) { Blank(.circleDot, asked.isEmpty ? T.issuesEmptyProject : T.searchNothing) }
        }
        .refreshable { await load() }
        .searchable(text: $search, prompt: T.issuesSearch)
        .topBar { Segments($state, [("opened", T.reviewsOpen), ("closed", T.reviewsClosed), ("all", T.commonAll)]) }
        .screen(T.issuesTitle)
        .toolbar { if session.canWrite { ToolbarItem { Button { writing = true } label: { Image(icon: .plus) }.accessibilityLabel(T.issueNew) } } }
        .sheet(isPresented: $writing) { NewIssue(project: project) }
        .task(id: search) { if (try? await Task.sleep(for: .milliseconds(search.isEmpty ? 0 : 350))) != nil { asked = search } }
        .task(id: Key(state: state, search: asked, changes: session.changes)) { pages.clear(); await load() }
    }

    private func load() async {
        let (project, state, asked) = (project, state, asked)
        await pages.load(asked.isEmpty ? "issues \(project.raw) \(state)" : nil, session) {
            try await Slice($0.page(Calls.issues(in: project, state: state, search: asked.isEmpty ? nil : asked), Int($1 ?? "1") ?? 1))
        }
    }
}

private struct NewIssue: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    @State private var title = ""
    @State private var text = ""
    @State private var busy = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Grouped {
                Part { TextField(T.issueTitle, text: $title, axis: .vertical).font(.headline).focused($focused) }
                Part { TextField(T.issueDescription, text: $text, axis: .vertical).lineLimit(8...30) }
            }
            .screen(T.issueNew)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) {
                    ConfirmButton(T.commonCreate, busy: busy) {
                        busy = true
                        Task {
                            if await work.act(T.issueCreated, { _ = try await session.gitlab.run(Calls.createIssue(project, title: title, description: text)) }) { session.changes += 1; dismiss() }
                            busy = false
                        }
                    }
                    .disabled(title.allSatisfy(\.isWhitespace))
                }
            }
        }
        .interactiveDismissDisabled(!title.isEmpty || !text.isEmpty)
        .onAppear { focused = true }
    }
}

public struct IssueScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var iid: Int
    @State private var issue = Loaded<Issue>()
    @State private var talk: Talk?
    @State private var writing = false
    @State private var editing = false
    @State private var naming = false
    @State private var picking: Field?
    @State private var showsAll = false
    private enum Field: String, Identifiable { case assignees, labels; var id: String { rawValue } }

    public init(_ project: ProjectID, _ iid: Int) { self.project = project; self.iid = iid }

    private var path: String { issue.value?.references?.full?.split(separator: "#").first.map(String.init) ?? project.raw }
    private var place: Whereabouts { Whereabouts(project: path) }

    public var body: some View {
        Showing(issue, retry: load) { issue in
            let open = issue.state == "opened"
            Grouped(glow: open ? Theme.ok : Theme.merged) {
                Section {
                    OldNote(from: self.issue.from, failure: self.issue.failure)
                    header(issue)
                }
                .listRowBackground(Color.clear).listRowSeparator(.hidden).listRowInsets(.init(top: 0, leading: 4, bottom: 8, trailing: 4))
                Section {
                    if let text = issue.description, !text.allSatisfy(\.isWhitespace) {
                        ProseView(text, in: place, tick: session.canWrite ? { task, on in Task { await set(["description": .string(Prose.tick(text, task: task, on))]) } } : nil).padding(.vertical, 4)
                    }
                    if let talk { SubjectCheers(talk).listRowSeparator(.hidden) }
                }
                Section {
                    row(T.mrAssignees, .userFilled, .green, .assignees) { if let people = issue.assignees, !people.isEmpty { if people.count == 1 { Text(people[0].name).lineLimit(1) }; Faces(people, size: 26) } else { Text(T.commonNobody) } }
                    row(T.mrLabels, .tag, .orange, .labels) { Text(issue.labels.map { $0.isEmpty ? T.commonNone : String($0.count) } ?? "") }
                    if let due = issue.dueDate { TileLabel(T.issueDue, .calendar, Day.isPast(due) && open ? .red : .pink, value: Day.words(due)) }
                    if let m = issue.milestone { TileLabel(T.mrMilestone, .flag, .red, value: m.title) }
                    if let w = issue.weight { TileLabel(T.issueWeight, .box, .brown, value: String(w)) }
                }
                if let talk { conversation(talk) }
            }
            .listSectionSpacing(20)
            .refreshable { await load() }
            .toolbar {
                if session.canWrite {
                    ToolbarItem(placement: .bottomBar) { Button { writing = true } label: { Label(T.talkComment, .edit) } }
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) {
                        let button = Button { Task { await set(["state_event": open ? "close" : "reopen"]) } } label: { Text(open ? T.issueClose : T.issueReopen).fontWeight(.semibold) }
                        if open { button.buttonStyle(.glassProminent).tint(Theme.merged) } else { button }
                    }
                }
            }
        }
        .screen("#\(iid)")
        .navigationSubtitle(path.split(separator: "/").last.map(String.init) ?? "")
        .ownBar()
        .toolbar {
            ToolbarItem {
                Menu {
                    if let url = issue.value.flatMap({ URL(string: $0.webUrl) }) { WebActions(url) }
                    NavigationLink(value: Place.project(ProjectID(path: path))) { Label(T.mrOpenProject, .folders) }
                    if let full = issue.value?.references?.full { Button { UIPasteboard.general.string = full } label: { Label(T.commonCopyRef, .hash) } }
                    if session.canWrite {
                        Button { naming = true } label: { Label(T.mrEditTitle, .pencil) }
                        Button { editing = true } label: { Label(T.mrEditDescription, .fileText) }
                    }
                } label: { Image(icon: .dots) }
                    .accessibilityLabel(T.commonMore)
            }
        }
        .sheet(isPresented: $writing) { Composer(T.talkComment, key: "comment \(project.raw)#\(iid)", place: place) { await talk?.say($0) ?? false } }
        .sheet(isPresented: $editing) { Composer(T.mrEditDescription, start: issue.value?.description ?? "", place: place) { await set(["description": .string($0)]) } }
        .sheet(isPresented: $naming) { LineEditor(title: T.mrEditTitle, text: issue.value?.title ?? "") { await set(["title": .string($0)]) } }
        .sheet(item: $picking) { field in
            switch field {
            case .assignees: PeoplePicker(T.mrAssignees, project: project, chosen: issue.value?.assignees ?? []) { await set(["assignee_ids": .list($0.map { .int($0.id) })]) }
            case .labels: LabelsPicker(project: project, chosen: (issue.value?.labels ?? []).map(\.name)) { await set(["labels": .string($0.joined(separator: ","))]) }
            }
        }
        .keeping(issue.value.map { [.issueNotes($0.id)] } ?? [], every: 60, load)
    }

    @ViewBuilder private func row(_ title: String, _ icon: Icon, _ color: Color, _ field: Field, @ViewBuilder _ value: () -> some View) -> some View {
        let label = HStack { TileLabel(title, icon, color); value().foregroundStyle(.secondary) }
        if session.canWrite { Button { picking = field } label: { label.contentShape(.rect) }.foregroundStyle(.primary) } else { label }
    }

    private func load() async {
        let talk = talk ?? Talk(.issue(project, iid), session, work)
        self.talk = talk
        let (project, iid) = (project, iid)
        async let words: Void = talk.load()
        await issue.load("issue \(project.raw)#\(iid)", session) { gitlab in
            guard let one = try await gitlab.get(Calls.issue(project, iid)).first else { throw Failure.notFound }
            return one
        }
        await words
    }

    @discardableResult private func set(_ fields: [String: JSON]) async -> Bool {
        let ok = await work.act { _ = try await session.gitlab.run(Calls.update(project, issue: iid, fields)) }
        await load()
        if ok { session.changes += 1 }
        return ok
    }

    private func header(_ issue: Issue) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                issue.state == "opened" ? StatePill(T.stateOpen, .circleDot, Theme.ok) : StatePill(T.stateClosed, .circleCheckFilled, Theme.merged)
                if issue.confidential == true { StatePill(T.issueConfidential, .eyeOff, Theme.warn) }
            }
            Text(issue.title).font(.title.weight(.bold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                Avatar(issue.author, size: 28)
                Text("\(Text(issue.author?.name ?? "").foregroundStyle(.primary).fontWeight(.medium)) · \(Ago.words(issue.createdAt))").font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            if let labels = issue.labels, !labels.isEmpty { Flow { ForEach(labels, id: \.name) { LabelChip($0) } } }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func conversation(_ talk: Talk) -> some View {
        let quiet = talk.discussions.contains { $0.notes.first?.system == true }
        if !talk.discussions.isEmpty {
            Section {} header: { TalkHeader(open: 0, quiet: quiet, showsAll: $showsAll) }.listSectionSpacing(0)
            ForEach(talk.discussions) { thread in ThreadSection(thread, in: talk, place: place, showsAll: showsAll) }
            WaitingLetters(talk, place: place)
        }
    }
}
