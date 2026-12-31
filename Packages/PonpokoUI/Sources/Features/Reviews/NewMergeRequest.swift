import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// A merge request being made: from where, to where, what it is, who looks.
public struct NewMergeRequest: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(Router.self) private var router: Router?
    var project: ProjectID
    @State private var source: String?
    @State private var target: String?
    @State private var title = ""
    @State private var text = ""
    @State private var draft = false
    @State private var squash = false
    @State private var remove = true
    @State private var reviewers: [User] = []
    @State private var assignees: [User] = []
    @State private var labels: [String] = []
    @State private var compared = Loaded<Comparison>()
    /// nil until the server has said which there are.
    @State private var templates: [Template]?
    @State private var picking: Field?
    @State private var busy = false
    @State private var typed = false
    @FocusState private var focused: Bool

    enum Field: String, Identifiable { case source, target, reviewers, assignees, labels; var id: String { rawValue } }

    public init(_ project: ProjectID, from source: String? = nil) { self.project = project; _source = State(initialValue: source) }

    private struct Key: Hashable { var source: String?; var target: String? }

    public var body: some View {
        NavigationStack {
            Grouped {
                Section {
                    branch(T.mrFrom, source, .source)
                    branch(T.mrInto, target, .target)
                } footer: { if let c = compared.value, source != nil { Text(c.commits.isEmpty ? T.mrNothingNew : "\(T.compareCommits(count: c.commits.count)), \(T.mrFiles(count: c.diffs.count))") } }
                Section {
                    TextField(T.mrTitle, text: Binding { title } set: { title = $0; typed = true }, axis: .vertical).font(.headline).focused($focused)
                    TextField(T.issueDescription, text: $text, axis: .vertical).lineLimit(5...16)
                    if let templates, !templates.isEmpty {
                        Menu { ForEach(templates) { t in Button(t.name) { Task { await use(t) } } } } label: { Label(T.mrTemplate, .duplicate).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) }
                    }
                    if let c = compared.value, !c.commits.isEmpty, let source { SuggestButton($text) { .describe(source, c.commits.map(\.headline), c.diffs.map { ($0.newPath, $0.diff) }) } }
                }
                Section {
                    row(T.mrReviewers, .eye, .indigo, .reviewers) { if reviewers.isEmpty { Text(T.commonNobody) } else { Faces(reviewers, size: 26) } }
                    row(T.mrAssignees, .userFilled, .green, .assignees) { if assignees.isEmpty { Text(T.commonNobody) } else { Faces(assignees, size: 26) } }
                    row(T.mrLabels, .tag, .orange, .labels) { Text(labels.isEmpty ? T.commonNone : String(labels.count)) }
                }
                Section {
                    Toggle(T.stateDraft, isOn: $draft)
                    Toggle(T.mrSquash, isOn: $squash)
                    Toggle(T.mrRemoveBranch, isOn: $remove)
                }
                if let c = compared.value, !c.commits.isEmpty { Part(T.mrCommits) { ForEach(c.commits.reversed()) { CommitRow($0, project: project).disabled(true) } } }
            }
            .screen(T.mrNew)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonCreate, busy: busy, action: create).disabled(!ready) }
            }
            .sheet(item: $picking, content: picker)
            .task { if target == nil { target = try? await session.gitlab.get(Calls.project(project)).defaultBranch } }
            .task(id: Key(source: source, target: target)) { await compare() }
        }
        .interactiveDismissDisabled(typed || !text.isEmpty)
    }

    private var ready: Bool { source != nil && target != nil && source != target && !title.allSatisfy(\.isWhitespace) }

    private func branch(_ name: String, _ value: String?, _ field: Field) -> some View {
        Button { picking = field } label: {
            HStack { Text(name); Spacer(minLength: 16); Text(value ?? T.mrChoose).font(value == nil ? .body : Mono.body).foregroundStyle(value == nil ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.secondary)).lineLimit(1).truncationMode(.middle); Image(icon: .chevronUpDown).font(.footnote).foregroundStyle(.tertiary) }.contentShape(.rect)
        }
        .foregroundStyle(.primary)
    }
    private func row(_ title: String, _ icon: Icon, _ color: Color, _ field: Field, @ViewBuilder _ value: () -> some View) -> some View {
        Button { picking = field } label: { TileRow(title, icon, color) { HStack(spacing: 8) { value() } }.contentShape(.rect) }.foregroundStyle(.primary)
    }

    @ViewBuilder private func picker(_ field: Field) -> some View {
        switch field {
        case .source: BranchPicker(T.mrFrom, project: project, chosen: source) { source = $0 }
        case .target: BranchPicker(T.mrInto, project: project, chosen: target) { target = $0 }
        case .reviewers: PeoplePicker(T.mrReviewers, project: project, chosen: reviewers) { reviewers = $0; return true }
        case .assignees: PeoplePicker(T.mrAssignees, project: project, chosen: assignees) { assignees = $0; return true }
        case .labels: LabelsPicker(project: project, chosen: labels) { labels = $0; return true }
        }
    }

    /// What would go in; the only commit, or the branch's name, gives the title until somebody writes one.
    private func compare() async {
        guard let source, let target, source != target else { return }
        await compared.load("compare \(project.raw) \(target) \(source)", session) { try await $0.get(Calls.compare(project, from: target, to: source)) }
        guard !typed, let c = compared.value else { return }
        let last = source.split(separator: "/").last.map(String.init) ?? source
        title = c.commits.count == 1 ? c.commits[0].title ?? last : last.replacing(/[-_]+/, with: " ").capitalizedFirst
        if templates == nil { templates = (try? await session.gitlab.get(Calls.templates(project, of: .mergeRequests))) ?? [] }
        // as on the web: a project's own default stands there before anything is written
        if text.isEmpty, let own = templates?.first(where: \.isDefault) { await use(own) }
        if c.commits.count == 1, text.isEmpty { text = (c.commits[0].message ?? "").split(separator: "\n", omittingEmptySubsequences: false).dropFirst().joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    private func use(_ template: Template) async {
        guard let raw = try? await session.gitlab.get(Calls.template(project, template.id, of: .mergeRequests)).content else { return }
        let found = Template.filled(raw, from: source ?? "", to: target ?? "", compared.value?.commits ?? [])
        text = text.isEmpty ? found : text + "\n\n" + found
    }

    private func create() {
        guard let source, let target else { return }
        busy = true
        Task {
            var more: [String: JSON] = ["squash": .bool(squash), "remove_source_branch": .bool(remove)]
            if !reviewers.isEmpty { more["reviewer_ids"] = .list(reviewers.map { .int($0.id) }) }
            if !assignees.isEmpty { more["assignee_ids"] = .list(assignees.map { .int($0.id) }) }
            if !labels.isEmpty { more["labels"] = .string(labels.joined(separator: ",")) }
            var made: MergeRequest?
            let ok = await work.act(T.mrCreated) { made = try await session.gitlab.get(Calls.createMergeRequest(project, from: source, to: target, title: draft ? "Draft: " + title : title, description: text, more)) }
            busy = false
            guard ok else { return }
            session.changes += 1
            dismiss()
            if let made { router?.open(.mergeRequest(project, made.iid)) }
        }
    }
}

private extension String { var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() } }
