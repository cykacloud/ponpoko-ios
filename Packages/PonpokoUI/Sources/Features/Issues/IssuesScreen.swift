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
        GlassList {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { IssueRow($0) }
            ListEnd(pages, retry: load) { Blank(.circleDot, scope == .assigned ? T.issuesEmptyAssigned : T.issuesEmptyCreated) }
        }
        .refreshable { await load() }
        .topBar { Chips($scope, [.init(.assigned, T.reviewsAssigned), .init(.created, T.reviewsCreated)]) }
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
        GlassList {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { IssueRow($0, showsProject: false) }
            ListEnd(pages, retry: load) { Blank(.circleDot, asked.isEmpty ? T.issuesEmptyProject : T.searchNothing) }
        }
        .refreshable { await load() }
        .searchable(text: $search, prompt: T.issuesSearch)
        .topBar { Chips($state, [.init("opened", T.stateOpen), .init("closed", T.stateClosed), .init("all", T.commonAll)]) }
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
            GlassList {
                Part { TextField(T.issueTitle, text: $title, axis: .vertical).font(Onest.headline).focused($focused) }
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
    @State private var showsAll = false

    public init(_ project: ProjectID, _ iid: Int) { self.project = project; self.iid = iid }

    private var path: String { issue.value?.references?.full?.split(separator: "#").first.map(String.init) ?? project.raw }
    private var place: Whereabouts { Whereabouts(project: path) }

    public var body: some View {
        Showing(issue, retry: load) { issue in
            ScrollView {
                LazyVStack(spacing: 14) {
                    OldNote(from: self.issue.from, failure: self.issue.failure)
                    header(issue)
                    if let text = issue.description, !text.allSatisfy(\.isWhitespace) {
                        Card { ProseView(text, in: place, tick: session.canWrite ? { task, on in Task { await set(["description": .string(Prose.tick(text, task: task, on))]) } } : nil) }
                    }
                    if let talk { conversation(talk) }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
                .page()
            }
            .refreshable { await load() }
            .background { Backdrop() }
            .safeAreaBar(edge: .bottom) {
                if session.canWrite {
                    HStack(spacing: 10) {
                        Button { writing = true } label: { Label(T.talkComment, .message, size: 18).frame(maxWidth: .infinity) }.glassButton(.large)
                        let open = issue.state == "opened"
                        Button { Task { await set(["state_event": open ? "close" : "reopen"]) } } label: { Label(open ? T.issueClose : T.issueReopen, open ? .circleCheck : .circleDot, size: 18).frame(maxWidth: .infinity) }.glassButton(.large)
                    }
                    .lineLimit(1).padding(.horizontal, 16).padding(.bottom, 6).page()
                }
            }
        }
        .screen("#\(iid)")
        .ownBar()
        .toolbar {
            ToolbarItem {
                Menu {
                    if let url = issue.value.flatMap({ URL(string: $0.webUrl) }) { WebActions(url) }
                    if let full = issue.value?.references?.full { Button { UIPasteboard.general.string = full } label: { MenuLabel(T.commonCopyRef, .hash) } }
                    if session.canWrite { Button { editing = true } label: { MenuLabel(T.mrEditDescription, .pencil) } }
                } label: { Image(icon: .dots) }
                    .accessibilityLabel(T.commonMore)
            }
        }
        .sheet(isPresented: $writing) { Composer(T.talkComment, key: "comment \(project.raw)#\(iid)", place: place) { await talk?.say($0) ?? false } }
        .sheet(isPresented: $editing) { Composer(T.mrEditDescription, start: issue.value?.description ?? "", place: place) { await set(["description": .string($0)]) } }
        .keeping(issue.value.map { [.issueNotes($0.id)] } ?? [], every: 60, load)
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
            NavigationLink(value: Place.project(ProjectID(path: path))) {
                HStack(spacing: 5) { Text(path).lineLimit(1).truncationMode(.head); IconView(.chevronRight, size: 14, relativeTo: .footnote) }.font(Onest.footnote.weight(.medium)).foregroundStyle(Theme.text2).frame(minHeight: 28).contentShape(.rect)
            }
            .buttonStyle(.plain)
            Text(issue.title).font(Onest.title2.weight(.bold)).foregroundStyle(Theme.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Flow(spacing: 8) {
                issue.state == "opened" ? Pill(T.stateOpen, .circleDot, color: Theme.ok) : Pill(T.stateClosed, .circleCheck, color: Theme.merged)
                if issue.confidential == true { Pill(T.issueConfidential, .eyeOff, color: Theme.warn) }
                if let due = issue.dueDate { Pill(Day.words(due), .calendarDue, color: Day.isPast(due) && issue.state == "opened" ? Theme.bad : Theme.text2) }
                if let m = issue.milestone { Pill(m.title, .flag) }
                if let w = issue.weight { Pill(String(w), .box) }
            }
            HStack(spacing: 8) {
                Avatar(issue.author, size: 26)
                Text("\(Text(issue.author?.name ?? "").fontWeight(.semibold).foregroundStyle(Theme.text)) · \(Ago.words(issue.createdAt))").font(Onest.footnote).foregroundStyle(Theme.text2)
            }
            .accessibilityElement(children: .combine)
            if let people = issue.assignees, !people.isEmpty {
                HStack(spacing: 8) { Text(T.mrAssignees).font(Onest.footnote).foregroundStyle(Theme.text2); Faces(people, size: 24) }.accessibilityElement(children: .combine)
            }
            if let labels = issue.labels, !labels.isEmpty { Flow { ForEach(labels, id: \.name) { LabelChip($0) } } }
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func conversation(_ talk: Talk) -> some View {
        let quiet = talk.discussions.contains { $0.notes.first?.system == true }
        if !talk.discussions.isEmpty {
            HStack {
                Text(T.mrActivity).font(Onest.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                if quiet { Button(showsAll ? T.mrHideQuiet : T.mrShowQuiet) { withAnimation(.snappy) { showsAll.toggle() } }.font(Onest.footnote.weight(.medium)).tint(Theme.accent).frame(minHeight: 34) }
            }
            .padding(.horizontal, 4)
            ForEach(talk.discussions) { thread in
                if let first = thread.notes.first {
                    if first.system { if showsAll { SystemLine(first).padding(.horizontal, 4) } } else { Card { ThreadView(thread, in: talk, place: place) } }
                }
            }
        }
    }
}
