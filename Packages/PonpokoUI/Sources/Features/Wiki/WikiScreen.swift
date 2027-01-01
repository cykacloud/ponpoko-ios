import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// A wiki: all its pages, or one of them.
public struct WikiScreen: View {
    var space: Space
    var slug: String?
    public init(_ space: Space, _ slug: String?) { self.space = space; self.slug = slug }
    public var body: some View { if let slug { PageScreen(space: space, slug: slug) } else { IndexScreen(space: space) } }
}

/// The pages by their folders, the front one first.
private struct IndexScreen: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    var space: Space
    @State private var pages = Loaded<[WikiPage]>()
    @State private var search = ""
    @State private var writing: Draft?

    var body: some View {
        Showing(pages, retry: load) { all in
            Grouped {
                OldNote(from: pages.from, failure: pages.failure)
                if all.isEmpty {
                    Blank(.wiki, T.wikiEmpty, T.wikiEmptyText) { if session.canWrite { Button(T.wikiFirst) { writing = Draft(slug: nil, title: "home", text: "") }.mainButton(.regular) } }
                } else if search.isEmpty {
                    if let home = all.first(where: { $0.slug == "home" }) { Section { row(home, .home, .blue) } }
                    ForEach(folders(all), id: \.0) { name, pages in
                        Part(name.isEmpty ? nil : name.replacing("-", with: " ").replacing("/", with: " / ")) { ForEach(pages) { row($0) } }
                    }
                } else {
                    let found = all.filter { $0.title.localizedCaseInsensitiveContains(search) || $0.slug.localizedCaseInsensitiveContains(search) }
                    if found.isEmpty { Blank(.search, T.searchNothing) }
                    ForEach(found) { row($0) }
                }
            }
            .refreshable { await load() }
            .finds($search, T.wikiSearch)
        }
        .screen(T.wikiTitle)
        .navigationSubtitle(space.raw.split(separator: "/").last.map(String.init) ?? "")
        .toolbar { if session.canWrite, pages.value != nil { ToolbarItem { Button { writing = Draft(slug: nil, title: "", text: "") } label: { Image(icon: .plus) }.accessibilityLabel(T.wikiNew) } } }
        .sheet(item: $writing) { WikiEditor(space: space, draft: $0) { router.open(.wiki(space, $0.slug)) } }
        .task(id: session.changes) { await load() }
    }

    private func row(_ page: WikiPage, _ icon: Icon = .fileText, _ color: Color = .gray) -> some View {
        PlaceLink(.wiki(space, page.slug), web: session.instance.page(space, "-/wikis/" + page.slug)) { TileLabel(page.title, icon, color) }
    }

    /// Pages without a folder first.
    private func folders(_ all: [WikiPage]) -> [(String, [WikiPage])] {
        Dictionary(grouping: all.filter { $0.slug != "home" }, by: \.folder).map { ($0.key, $0.value.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }) }.sorted { $0.0.localizedStandardCompare($1.0) == .orderedAscending }
    }

    private func load() async { let space = space; await pages.load("wiki \(space.key)", session) { try await $0.get(Calls.wiki(space)) } }
}

private struct PageScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(Router.self) private var router
    var space: Space
    var slug: String
    @State private var spots = Spots()
    @State private var headings: [Prose.Heading] = []
    @State private var page = Loaded<WikiPage>()
    @State private var writing: Draft?
    @State private var deleting = false

    private var web: URL { session.instance.page(space, "-/wikis/" + slug) }
    private var place: Whereabouts { Whereabouts(project: space.project?.raw, folder: slug.split(separator: "/").dropLast().joined(separator: "/"), wiki: space, group: space.isGroup ? space.raw : nil) }

    var body: some View {
        SwiftUI.Group {
            // a link to a page nobody has written yet is how a wiki grows
            if page.value == nil, page.failure == .notFound {
                Blank(.wiki, T.wikiNoPage, WikiText.title(slug)) { if session.canWrite { Button(T.wikiWrite) { writing = Draft(slug: nil, title: slug, text: "") }.mainButton(.regular) } }.background { Backdrop() }
            } else {
                Showing(page, retry: load) { page in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            OldNote(from: self.page.from, failure: self.page.failure)
                            Text(page.title).font(.largeTitle.weight(.bold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                            ProseView(page.format == "markdown" ? WikiText.plain(page.content ?? "") : page.content ?? "", in: place, spots: spots) { headings = $0 }
                        }
                        .padding(20).page()
                    }
                    .background { Backdrop(ground: Color(uiColor: .systemBackground)) }
                    .refreshable { await load() }
                }
            }
        }
        .page(named: page.value?.title ?? WikiText.title(slug))
        .visited(.wiki(space, slug), page.value?.title)
        .toolbar {
            if session.canWrite, let page = page.value, page.format == "markdown" { ToolbarItem { Button { writing = Draft(slug: page.slug, title: page.slug, text: page.content ?? "", format: page.format) } label: { Image(icon: .pencil) }.accessibilityLabel(T.commonEdit) } }
            if headings.count > 2 { ToolbarItem { ContentsMenu(headings, spots) } }
            ToolbarItem {
                Menu {
                    WebActions(web)
                    Button { router.open(.wiki(space, nil)) } label: { Label(T.wikiAll, .list) }
                    Button { UIApplication.shared.open(web.appending(path: "history")) } label: { Label(T.fileHistory, .history) }
                    if session.canWrite, page.value != nil { Divider(); Button(role: .destructive) { deleting = true } label: { Label(T.wikiDelete, .trash) } }
                } label: { Image(icon: .dots) }
                    .accessibilityLabel(T.commonMore)
            }
        }
        .sheet(item: $writing) { draft in
            WikiEditor(space: space, draft: draft) { saved in if saved.slug == slug { Task { await load() } } else { dismiss(); router.open(.wiki(space, saved.slug)) } }
        }
        .confirmationDialog(T.wikiDeleteAsk, isPresented: $deleting, titleVisibility: .visible) { Button(T.commonDelete, role: .destructive) { Task { await delete() } } } message: { Text(T.commonNoReturn) }
        .task { await load() }
    }

    private func load() async {
        let (space, slug) = (space, slug)
        await page.load("wiki \(space.key) \(slug)", session) { gitlab in
            let one = try await gitlab.get(Calls.wiki(space, slug))
            // other languages of markup are drawn by the server
            return one.format == nil || one.format == "markdown" ? one : try await gitlab.get(Calls.wiki(space, slug, drawn: true))
        }
    }

    private func delete() async {
        guard await work.act(T.wikiDeleted, { _ = try await session.gitlab.run(Calls.delete(space, wiki: slug)) }) else { return }
        dismiss()
        session.changes += 1
    }
}

/// What the editor opens with. Without `slug`, a new page.
struct Draft: Identifiable {
    var slug: String?
    var title: String
    var text: String
    var format: String?
    var id: String { slug ?? "new" }
}

struct WikiEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    var draft: Draft
    var done: (WikiPage) -> Void
    @State private var title: String
    @State private var text: String
    @State private var preview = false
    @State private var busy = false

    init(space: Space, draft: Draft, done: @escaping (WikiPage) -> Void) { self.space = space; self.draft = draft; self.done = done; _title = State(initialValue: draft.title); _text = State(initialValue: draft.text) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !preview {
                    TextField(T.wikiPath, text: $title).font(.headline).autocorrectionDisabled().padding(.horizontal, 16).padding(.vertical, 12)
                    Divider().padding(.leading, 16)
                }
                Scribe($text, preview: preview, place: Whereabouts(project: space.project?.raw, wiki: space, group: space.isGroup ? space.raw : nil), focuses: !draft.title.isEmpty)
            }
            .background(Theme.bg)
            .screen(draft.slug == nil ? T.wikiNew : T.commonEdit)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem { Button { preview.toggle() } label: { Image(icon: preview ? .pencil : .eye) }.accessibilityLabel(preview ? T.commonEdit : T.talkPreview).disabled(text.isEmpty) }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonSave, busy: busy, action: save).disabled(title.allSatisfy(\.isWhitespace) || text.allSatisfy(\.isWhitespace)) }
            }
        }
        .interactiveDismissDisabled(title != draft.title || text != draft.text)
    }

    private func save() {
        busy = true
        Task {
            var page: WikiPage?
            let ok = await work.act(T.wikiSaved) {
                page = try await session.gitlab.get(draft.slug.map { Calls.update(space, wiki: $0, title: title, text, format: draft.format) } ?? Calls.createWiki(space, title: title, text))
            }
            busy = false
            guard ok, let page else { return }
            session.changes += 1
            dismiss()
            done(page)
        }
    }
}
