import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

extension Severity {
    var words: String { switch self { case .unknown: T.incidentUnknown; case .low: T.incidentLow; case .medium: T.incidentMedium; case .high: T.incidentHigh; case .critical: T.incidentCritical } }
}

struct SeverityRow: View {
    @Environment(Session.self) private var session
    var now: Severity
    var set: (Severity) async -> Void
    var body: some View {
        Picker(selection: Binding { now } set: { new in Task { await set(new) } }) {
            ForEach(Severity.allCases.reversed(), id: \.self) { Text($0.words).tag($0) }
        } label: { TileLabel(T.incidentSeverity, .alertTriangle, .red) }
            .disabled(!session.canWrite)
    }
}

/// What happened during an incident, by the hour. GitLab writes down who changed what, people write down the rest.
struct StoryPart: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var story: [Happening]
    var issue: Int
    var project: String
    var reload: () async -> Void
    @State private var writing = false

    var body: some View {
        Part(T.incidentStory) {
            ForEach(story) { h in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(h.occurredAt, format: .dateTime.hour().minute().locale(T.locale)).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 4) {
                        ProseView(h.note ?? "", in: Whereabouts(project: project))
                        Text([h.editable ? h.author?.name : nil, Ago.words(h.occurredAt)].compactMap(\.self).joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
                .swipeActions { if session.canWrite, h.editable { Button(role: .destructive) { Task { await delete(h) } } label: { Label(T.commonDelete, .trash) } } }
            }
            if session.canWrite { Button { writing = true } label: { Label(T.incidentAdd, .plus) }.sheet(isPresented: $writing) { HappeningEditor(issue: issue, done: reload) } }
        }
    }

    private func delete(_ h: Happening) async { if await work.act(nil, { try await session.gitlab.delete(happening: h.id) }) { await reload() } }
}

private struct HappeningEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var issue: Int
    var done: () async -> Void
    @State private var note = ""
    @State private var time = Date.now

    var body: some View {
        EditSheet(T.incidentAdd, confirm: T.commonSave, ready: !note.allSatisfy(\.isWhitespace), save: save) {
            Section { TextField(T.incidentWhat, text: $note, axis: .vertical).lineLimit(3...8) }
            Section { DatePicker(T.incidentWhen, selection: $time, in: ...Date.now) }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() async -> Bool {
        let ok = await work.act(nil) { try await session.gitlab.add(happening: note, at: time, toIssue: issue) }
        if ok { await done() }
        return ok
    }
}
