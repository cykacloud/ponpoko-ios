import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// Snippets: mine, or a project's.
public struct SnippetsScreen: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    var project: ProjectID?
    /// As one of the app's sections it has a large title.
    var large: Bool
    @State private var pages = Pages<Snippet>()
    @State private var writing = false

    public init(_ project: ProjectID? = nil, large: Bool = false) { self.project = project; self.large = large }

    public var body: some View {
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { SnippetRow(snippet: $0, project: project) }
            ListEnd(pages, retry: load) { Blank(.snippet, T.snippetsEmpty, T.snippetsEmptyText) }
        }
        .refreshable { await load() }
        .screen(T.snippetsTitle, large: large)
        .toolbar { if session.canWrite { ToolbarItem { Button { writing = true } label: { Image(icon: .plus) }.accessibilityLabel(T.snippetNew) } } }
        .sheet(isPresented: $writing) { SnippetEditor(project: project, snippet: nil, texts: [:]) { router.open(.snippet(project, $0.id)) } }
        .task(id: session.changes) { await load() }
    }

    private func load() async { let project = project; await pages.load("snippets \(project?.raw ?? "")", session) { try await Slice($0.page(Calls.snippets(project), Int($1 ?? "1") ?? 1)) } }
}

private struct SnippetRow: View {
    var snippet: Snippet
    var project: ProjectID?
    var body: some View {
        PlaceLink(.snippet(project, snippet.id), web: URL(string: snippet.webUrl)) {
            FeedRow(snippet.title, over: snippet.parts.map(\.path).joined(separator: ", "), date: snippet.updatedAt ?? snippet.createdAt, text: snippet.description.map { Prose.summary($0, most: 120) }) {
                IconView(.snippet, size: 26).foregroundStyle(Theme.accent)
            } foot: { HStack(spacing: 8) { Meta(Reach.words(snippet.visibility), Reach.icon(snippet.visibility)); if project != nil, let name = snippet.author?.name { Meta(name, .user) } } }
        }
        .accessibilityElement(children: .combine)
    }

    typealias Reach = SnippetReach
}

/// Who may see one.
enum SnippetReach {
    static let all = ["private", "internal", "public"]
    static func words(_ raw: String?) -> String { switch raw { case "public": T.projectPublic; case "internal": T.projectInternal; default: T.projectPrivate } }
    static func icon(_ raw: String?) -> Icon { switch raw { case "public": .world; case "internal": .shield; default: .lock } }
}

/// A snippet: what it is for, and its files one under another.
public struct SnippetScreen: View {
    nonisolated struct Whole: Codable, Sendable { var snippet: Snippet; var texts: [String: String] }
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID?
    var id: Int
    @State private var whole = Loaded<Whole>()
    @State private var reading: Snippet.File?
    @State private var editing = false
    @State private var deleting = false
    private let most = 24

    public init(_ project: ProjectID?, _ id: Int) { self.project = project; self.id = id }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            let s = whole.snippet
            Grouped {
                Section {
                    OldNote(from: self.whole.from, failure: self.whole.failure)
                    VStack(alignment: .leading, spacing: 12) {
                        Text(s.title).font(.title.weight(.bold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        HStack(spacing: 8) {
                            Avatar(s.author, size: 28)
                            Text("\(Text(s.author?.name ?? "").foregroundStyle(.primary).fontWeight(.medium)) · \((s.updatedAt ?? s.createdAt).map { Ago.words($0) } ?? "")").font(.subheadline).foregroundStyle(.secondary)
                        }
                        Meta(SnippetReach.words(s.visibility), SnippetReach.icon(s.visibility))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .pageHead()
                if let about = s.description, !about.allSatisfy(\.isWhitespace) { Section { ProseView(about, in: Whereabouts(project: project?.raw)).padding(.vertical, 4) } }
                ForEach(s.parts) { file in
                    let text = whole.texts[file.path] ?? "", lines = text.trimmingCharacters(in: .newlines).split(separator: "\n", omittingEmptySubsequences: false)
                    Section {
                        CodeSample(lines.prefix(most).joined(separator: "\n"), language: file.path.split(separator: ".").last.map(String.init) ?? "")
                            .listRowInsets(.init()).listRowSeparator(.hidden)
                        Button { reading = file } label: {
                            HStack { Label(T.snippetRead, .fileCode); Spacer(); if lines.count > most { Text(T.snippetLines(count: lines.count)).foregroundStyle(.secondary) } }
                        }
                    } header: {
                        HStack { Text(file.path).font(Mono.footnote).textCase(nil).lineLimit(1).truncationMode(.middle); Spacer(); CopyButton(text, label: T.fileCopy) }
                    }
                }
            }
            .listSectionSpacing(20)
            .refreshable { await load() }
        }
        .screen("$\(id)")
        .visited(.snippet(project, id), whole.value?.snippet.title)
        .toolbar {
            if let s = whole.value?.snippet {
                if session.canWrite, project != nil || s.author?.id == session.me.id { ToolbarItem { Button { editing = true } label: { Image(icon: .pencil) }.accessibilityLabel(T.commonEdit) } }
                ToolbarItem {
                    Menu {
                        if let url = URL(string: s.webUrl) { WebActions(url) }
                        if session.canWrite, project != nil || s.author?.id == session.me.id { Divider(); Button(role: .destructive) { deleting = true } label: { Label(T.snippetDelete, .trash) } }
                    } label: { Image(icon: .dots) }
                        .accessibilityLabel(T.commonMore)
                }
            }
        }
        .fullScreenCover(item: $reading) { file in
            NavigationStack {
                CodeFileView(whole.value?.texts[file.path] ?? "", path: file.path)
                    .screen(file.path)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { CloseButton() }
                        ToolbarItem { ShareLink(item: whole.value?.texts[file.path] ?? "") { Image(icon: .share) } }
                    }
            }
        }
        .sheet(isPresented: $editing) { if let whole = whole.value { SnippetEditor(project: project, snippet: whole.snippet, texts: whole.texts) { _ in Task { await load() } } } }
        .confirmationDialog(T.snippetDeleteAsk, isPresented: $deleting, titleVisibility: .visible) { Button(T.commonDelete, role: .destructive) { Task { await delete() } } } message: { Text(T.commonNoReturn) }
        .task { await load() }
    }

    private func load() async {
        let (project, id) = (project, id)
        await whole.load("snippet \(project?.raw ?? "")$\(id)", session) { gitlab in
            let snippet = try await gitlab.get(Calls.snippet(project, id))
            var texts: [String: String] = [:]
            try await withThrowingTaskGroup(of: (String, String).self) { group in
                for file in snippet.parts { group.addTask { (file.path, try await gitlab.text(Calls.text(project, snippet: id, file)).0) } }
                for try await (path, text) in group { texts[path] = text }
            }
            return Whole(snippet: snippet, texts: texts)
        }
    }

    private func delete() async {
        guard await work.act(T.snippetDeleted, { _ = try await session.gitlab.run(Calls.delete(project, snippet: id)) }) else { return }
        dismiss()
        session.changes += 1
    }
}
