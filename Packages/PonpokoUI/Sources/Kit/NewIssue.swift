import Design
import GitLabAPI
import SwiftUI
import Texts

/// An issue being made, with whatever is known of it already: where, its labels, its milestone.
public struct NewIssue: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var group: String?
    var made: (Issue) -> Void
    @State private var project: ProjectID?
    @State private var title = ""
    @State private var text = ""
    @State private var people: [User] = []
    @State private var labels: [String]
    @State private var milestone: Milestone?
    @State private var due: String?
    @State private var confidential = false
    @State private var incident = false
    @State private var templates: [Template] = []
    @State private var picking: Field?
    @State private var busy = false
    @FocusState private var focused: Bool
    private enum Field: String, Identifiable { case project, people, labels, milestone, due, text; var id: String { rawValue } }

    /// Without a project it is asked for: of `group`, or any of the person's own.
    public init(project: ProjectID?, group: String? = nil, labels: [String] = [], milestone: Milestone? = nil, title: String = "", text: String = "", made: @escaping (Issue) -> Void) {
        self.group = group
        self.made = made
        _project = State(initialValue: project)
        _labels = State(initialValue: labels)
        _milestone = State(initialValue: milestone)
        _title = State(initialValue: title)
        _text = State(initialValue: text)
        asksProject = project == nil
    }
    private let asksProject: Bool

    public var body: some View {
        NavigationStack {
            Grouped {
                if asksProject { Section { row(T.pickProject, .folders, .blue, .project, project?.raw.split(separator: "/").last.map(String.init) ?? T.mrChoose) } }
                Section {
                    TextField(T.issueTitle, text: $title, axis: .vertical).font(.headline).focused($focused)
                    TextField(T.issueDescription, text: $text, axis: .vertical).lineLimit(5...16)
                }
                Section {
                    Button { picking = .text } label: { Label(T.issueWriteLarge, .edit) }
                    if !templates.isEmpty {
                        Menu { ForEach(templates) { t in Button(t.name) { Task { await use(t) } } } } label: { Label(T.issueTemplate, .duplicate).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) }
                    }
                }
                if project != nil {
                    Section {
                        Button { picking = .people } label: { HStack { TileLabel(T.mrAssignees, .userFilled, .green); if people.isEmpty { Text(T.commonNobody).foregroundStyle(.secondary) } else { Faces(people, size: 26) } }.contentShape(.rect) }.foregroundStyle(.primary)
                        row(T.mrLabels, .tag, .orange, .labels, labels.isEmpty ? T.commonNone : labels.count == 1 ? labels[0] : String(labels.count))
                        row(T.mrMilestone, .flag, .red, .milestone, milestone?.title ?? T.commonNone)
                        row(T.issueDue, .calendar, .pink, .due, due.map(Day.words) ?? T.commonNone)
                    }
                    Section { Toggle(isOn: $incident) { TileLabel(T.typeIncident, .alertTriangle, .red) } } footer: { Text(T.typeIncidentHint) }
                    Section { Toggle(isOn: $confidential) { TileLabel(T.issueConfidential, .eyeOff, .gray) } } footer: { Text(T.issueConfidentialHint) }
                }
            }
            .screen(T.issueNew)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonCreate, busy: busy, action: create).disabled(project == nil || title.allSatisfy(\.isWhitespace)) }
            }
            .sheet(item: $picking, content: picker)
            .task(id: project) { if let project { templates = (try? await session.gitlab.get(Calls.templates(project))) ?? [] } }
        }
        .interactiveDismissDisabled(!title.isEmpty || !text.isEmpty)
        .onAppear { focused = project != nil }
    }

    private func row(_ title: String, _ icon: Icon, _ color: Color, _ field: Field, _ value: String) -> some View {
        Button { picking = field } label: { TileLabel(title, icon, color, value: value).contentShape(.rect) }.foregroundStyle(.primary)
    }

    @ViewBuilder private func picker(_ field: Field) -> some View {
        if field == .project { ProjectPicker(chosen: project?.raw, group: group) { project = ProjectID(path: $0.pathWithNamespace); focused = true; return true } } else if let project {
            switch field {
            case .people: PeoplePicker(T.mrAssignees, project: project, chosen: people) { people = $0; return true }
            case .labels: LabelsPicker(project: project, chosen: labels) { labels = $0; return true }
            case .milestone: MilestonePicker(in: .project(project), chosen: milestone?.title) { milestone = $0; return true }
            case .due: DayPicker(T.issueDue, chosen: due) { due = $0; return true }
            default: Composer(T.issueDescription, start: text, place: Whereabouts(project: project.raw)) { text = $0; return true }
            }
        } else { Composer(T.issueDescription, start: text, place: Whereabouts(project: nil)) { text = $0; return true } }
    }

    private func use(_ template: Template) async {
        guard let project, let found = try? await session.gitlab.get(Calls.template(project, template.id)).content else { return }
        text = text.isEmpty ? found : text + "\n\n" + found
    }

    private func create() {
        guard let project else { return }
        busy = true
        Task {
            var more: [String: JSON] = [:], issue: Issue?
            if !people.isEmpty { more["assignee_ids"] = .list(people.map { .int($0.id) }) }
            if !labels.isEmpty { more["labels"] = .string(labels.joined(separator: ",")) }
            if let milestone { more["milestone_id"] = .int(milestone.id) }
            if let due { more["due_date"] = .string(due) }
            if confidential { more["confidential"] = true }
            if incident { more["issue_type"] = "incident" }
            let ok = await work.act(T.issueCreated) { issue = try await session.gitlab.get(Calls.createIssue(project, title: title, description: text, more)) }
            busy = false
            guard ok, let issue else { return }
            session.changes += 1
            dismiss()
            made(issue)
        }
    }
}
