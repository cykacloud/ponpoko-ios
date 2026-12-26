import Design
import Editor
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// A snippet being written: its name, who may see it, and one or more files in the app's editor.
struct SnippetEditor: View {
    struct Part: Identifiable, Hashable { let id = UUID(); var was: String?; var path: String; var text: String; var before = "" }
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID?
    var snippet: Snippet?
    var done: (Snippet) -> Void
    @State private var title: String
    @State private var about: String
    @State private var visibility: String
    @State private var parts: [Part]
    @State private var writing: Part?
    @State private var busy = false
    private let start: [Part]

    init(project: ProjectID?, snippet: Snippet?, texts: [String: String], done: @escaping (Snippet) -> Void) {
        self.project = project
        self.snippet = snippet
        self.done = done
        start = snippet?.parts.map { Part(was: $0.path, path: $0.path, text: texts[$0.path] ?? "", before: texts[$0.path] ?? "") } ?? []
        _title = State(initialValue: snippet?.title ?? "")
        _about = State(initialValue: snippet?.description ?? "")
        _visibility = State(initialValue: snippet?.visibility ?? "private")
        _parts = State(initialValue: start.isEmpty ? [Part(path: "", text: "")] : start)
    }

    private var ready: Bool { !title.allSatisfy(\.isWhitespace) && !parts.isEmpty && parts.allSatisfy { !$0.path.isEmpty && !$0.text.isEmpty } && Set(parts.map(\.path)).count == parts.count }

    var body: some View {
        NavigationStack {
            Grouped {
                Section {
                    TextField(T.issueTitle, text: $title).font(.headline)
                    TextField(T.issueDescription, text: $about, axis: .vertical).lineLimit(2...8)
                }
                Section { Picker(selection: $visibility) { ForEach(SnippetReach.all, id: \.self) { Label(SnippetReach.words($0), SnippetReach.icon($0)).tag($0) } } label: { TileLabel(T.snippetWho, SnippetReach.icon(visibility), .blue) } }
                ForEach($parts) { $part in
                    Section {
                        TextField(T.snippetFile, text: $part.path).font(Mono.body).autocorrectionDisabled().textInputAutocapitalization(.never)
                        Button { writing = part } label: {
                            if part.text.isEmpty { Label(T.snippetWrite, .edit) } else {
                                Text(part.text.split(separator: "\n", omittingEmptySubsequences: false).prefix(6).joined(separator: "\n")).font(Mono.caption).foregroundStyle(Theme.text).lineLimit(6).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                            }
                        }
                        if parts.count > 1 { Button(T.snippetDropFile, role: .destructive) { withAnimation { parts.removeAll { $0.id == part.id } } } }
                    }
                }
                Section { Button { withAnimation { parts.append(Part(path: "", text: "")) } } label: { Label(T.snippetAddFile, .filePlus) }.disabled(parts.count >= 10) }
            }
            .listSectionSpacing(20)
            .screen(snippet == nil ? T.snippetNew : T.commonEdit)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonSave, busy: busy, action: save).disabled(!ready) }
            }
            .fullScreenCover(item: $writing) { part in
                HandEditor(part.path.isEmpty ? T.snippetFile : part.path, text: part.text, path: part.path) { text in if let i = parts.firstIndex(where: { $0.id == part.id }) { parts[i].text = text } }
            }
        }
        .interactiveDismissDisabled(!title.isEmpty || parts != start)
    }

    /// What became of the files, as the server wants it told.
    private var changes: [Snippet.Change] {
        let left = Set(parts.compactMap(\.was))
        return start.filter { !left.contains($0.path) }.map { .delete($0.path) } + parts.compactMap { p in
            guard let was = p.was else { return .create(p.path, p.text) }
            return was != p.path ? .move(from: was, to: p.path, p.text) : p.text != p.before ? .update(p.path, p.text) : nil
        }
    }

    private func save() {
        busy = true
        Task {
            var one: Snippet?
            let ok = await work.act(snippet == nil ? T.snippetCreated : T.snippetSaved) {
                one = try await session.gitlab.get(snippet.map { Calls.update(project, snippet: $0.id, title: title, description: about, visibility: visibility, changes) }
                    ?? Calls.createSnippet(project, title: title, description: about, visibility: visibility, parts.map { ($0.path, $0.text) }))
            }
            busy = false
            guard ok, let one else { return }
            session.changes += 1
            dismiss()
            done(one)
        }
    }
}
