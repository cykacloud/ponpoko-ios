import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// What a project has given out, the newest first.
public struct ReleasesScreen: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    var project: ProjectID
    @State private var pages = Pages<Release>()
    @State private var writing = false

    public init(_ project: ProjectID) { self.project = project }

    public var body: some View {
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { ReleaseRow(release: $0, project: project, latest: $0.id == pages.items.first { $0.upcomingRelease != true }?.id) }
            ListEnd(pages, retry: load) { Blank(.gift, T.releasesEmpty, T.releasesEmptyText) }
        }
        .refreshable { await load() }
        .screen(T.releasesTitle)
        .toolbar { if session.canWrite { ToolbarItem { Button { writing = true } label: { Image(icon: .plus) }.accessibilityLabel(T.releaseNew) } } }
        .sheet(isPresented: $writing) { ReleaseEditor(project: project, release: nil) { router.open(.release(project, $0.tagName)) } }
        .task(id: session.changes) { await load() }
    }

    private func load() async { let project = project; await pages.load("releases \(project.raw)", session) { try await Slice($0.page(Calls.releases(project), Int($1 ?? "1") ?? 1)) } }
}

struct ReleaseRow: View {
    @Environment(Session.self) private var session
    var release: Release
    var project: ProjectID
    var latest: Bool

    var body: some View {
        PlaceLink(.release(project, release.tagName), web: session.web(.project(project), "-/releases/\(release.tagName)")) {
            FeedRow(release.title, over: release.tagName, date: release.releasedAt ?? release.createdAt, text: release.description.map { Prose.summary($0, most: 160) }) {
                IconView(.gift, size: 26).foregroundStyle(latest ? Theme.accent : .secondary)
            } foot: {
                Flow(spacing: 10) {
                    if latest { Mark(T.releaseLatest, .circleCheckFilled, Theme.ok) }
                    if release.upcomingRelease == true { Mark(T.releaseUpcoming, .clock, Theme.warn) }
                    if let n = release.assets?.links?.count, n > 0 { Meta(String(n), .download).accessibilityLabel(T.releaseFiles(count: n)) }
                    if let name = release.author?.name { Meta(name, .user) }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A release: what is new in it, and what can be taken.
public struct ReleaseScreen: View {
    private enum Sheet: String, Identifiable { case edit, link; var id: String { rawValue } }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var tag: String
    @State private var release = Loaded<Release>()
    @State private var sheet: Sheet?
    @State private var deleting = false

    public init(_ project: ProjectID, _ tag: String) { self.project = project; self.tag = tag }

    public var body: some View {
        Showing(release, retry: load) { r in
            Grouped(glow: Theme.accent) {
                Section {
                    OldNote(from: release.from, failure: release.failure)
                    header(r)
                }
                .pageHead()
                if let text = r.description, !text.allSatisfy(\.isWhitespace) { Section { ProseView(text, in: Whereabouts(project: project.raw, ref: r.tagName)).padding(.vertical, 8) } }
                downloads(r)
                Section {
                    NavigationLink(value: Place.tree(project, ref: r.tagName, path: "")) { TileLabel(T.releaseCode, .folderFilled, .blue) }
                    if let commit = r.commit { NavigationLink(value: Place.commit(project, commit.id)) { TileLabel(T.pipelineCommit, .gitCommit, .indigo, value: commit.title) } }
                    ForEach(r.milestones ?? []) { m in
                        if let iid = m.iid { NavigationLink(value: m.webUrl.flatMap(URL.init(string:)).flatMap { Place(url: $0, on: session.instance) } ?? .milestone(.project(project), iid)) { TileLabel(T.mrMilestone, .flag, .red, value: m.title) } }
                    }
                }
            }
            .refreshable { await load() }
        }
        .screen(tag)
        .toolbar { ToolbarItem { menu } }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .edit: ReleaseEditor(project: project, release: release.value) { _ in }
            case .link: LinkEditor(project: project, tag: tag)
            }
        }
        .confirmationDialog(T.releaseDeleteAsk, isPresented: $deleting, titleVisibility: .visible) { Button(T.commonDelete, role: .destructive) { Task { await delete() } } } message: { Text(T.releaseDeleteText) }
        .task(id: session.changes) { await load() }
    }

    private func header(_ r: Release) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Flow(spacing: 8) {
                StatePill(r.tagName, .tag, Theme.accent)
                if r.upcomingRelease == true { StatePill(T.releaseUpcoming, .clock, Theme.warn) }
            }
            Text(r.title).font(.title.weight(.bold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                if let author = r.author { Avatar(author, size: 28) }
                Text("\(Text(r.author?.name ?? "").foregroundStyle(.primary).fontWeight(.medium)) · \((r.releasedAt ?? r.createdAt).map { Ago.words($0) } ?? "")").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func downloads(_ r: Release) -> some View {
        let links = r.assets?.links ?? [], sources = (r.assets?.sources ?? []).filter { ["zip", "tar.gz"].contains($0.format) }
        if !links.isEmpty || !sources.isEmpty {
            Part(T.releaseDownloads) {
                ForEach(links) { link(r, $0) }
                ForEach(sources) { s in
                    FileRow("\(project.raw.split(separator: "/").last ?? "code")-\(r.tagName).\(s.format)") { try await $0.file(Calls.archive(project, ref: r.tagName, format: s.format)) } label: { NamedRow(T.releaseSource, s.format) { IconTile(.fileCode, .gray) } }
                }
            }
        }
    }

    @ViewBuilder private func link(_ r: Release, _ l: Release.Link) -> some View {
        let url = URL(string: l.url), (icon, color): (Icon, Color) = switch l.kind { case .package: (.box, .orange); case .image: (.cube, .blue); case .runbook: (.book, .green); case .other: (.link, .teal) }
        // what lies on this server needs the sign-in, and a browser may not have it; an image is no file
        let here = url?.host() == session.instance.url.host() && l.kind != .image && l.kind != .runbook
        SwiftUI.Group {
            if here, let url {
                FileRow(l.name) { try await $0.file(at: url) } label: { NamedRow(l.name, kind(l.kind)) { IconTile(icon, color) } }
            } else {
                Button { if let url { openURL(url) } } label: {
                    HStack(spacing: 12) { NamedRow(l.name, url?.host() ?? kind(l.kind)) { IconTile(icon, color) }; Image(icon: .externalLink).foregroundStyle(Theme.accent).accessibilityHidden(true) }.contentShape(.rect)
                }
                .foregroundStyle(.primary)
            }
        }
        .contextMenu {
            Button { UIPasteboard.general.string = l.directAssetUrl ?? l.url; Haptics.tap() } label: { Label(T.commonCopyLink, .link) }
            if session.canWrite { Button(role: .destructive) { Task { await drop(l) } } label: { Label(T.releaseLinkRemove, .trash) } }
        }
        .swipeActions { if session.canWrite { Button(role: .destructive) { Task { await drop(l) } } label: { Label(T.releaseLinkRemove, .trash) } } }
    }

    private func kind(_ kind: Release.Link.Kind) -> String { switch kind { case .package: T.assetPackage; case .image: T.assetImage; case .runbook: T.assetRunbook; case .other: T.assetOther } }

    private var menu: some View {
        Menu {
            if let r = release.value {
                if let url = session.web(.project(project), "-/releases/\(r.tagName)") { WebActions(url) }
                if session.canWrite {
                    Divider()
                    Button { sheet = .edit } label: { Label(T.commonEdit, .pencil) }
                    Button { sheet = .link } label: { Label(T.releaseLinkNew, .link) }
                    Button(role: .destructive) { deleting = true } label: { Label(T.releaseDelete, .trash) }
                }
            }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    private func load() async { let (project, tag) = (project, tag); await release.load("release \(project.raw) \(tag)", session) { try await $0.get(Calls.release(project, tag)) } }

    private func drop(_ link: Release.Link) async {
        if await work.act(nil, { try await session.gitlab.run(Calls.delete(project, release: tag, link: link.id)) }) { session.changes += 1 }
    }

    private func delete() async {
        guard await work.act(T.releaseDeleted, { try await session.gitlab.run(Calls.delete(project, release: tag)) }) else { return }
        dismiss()
        session.changes += 1
    }
}

struct ReleaseEditor: View {
    private enum Field: String, Identifiable { case tag, from, text, milestone; var id: String { rawValue } }
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var release: Release?
    var done: (Release) -> Void
    @State private var tag: String
    /// The tag was picked from those that are there.
    @State private var known = false
    @State private var from: String?
    @State private var title: String
    @State private var text: String
    @State private var milestones: [String]
    @State private var picking: Field?
    @State private var gathering = false
    @State private var logging = false
    /// The text opens as it will be read: it has just been put together.
    @State private var shows = false

    init(project: ProjectID, release: Release?, done: @escaping (Release) -> Void) {
        self.project = project
        self.release = release
        self.done = done
        _tag = State(initialValue: release?.tagName ?? "")
        _title = State(initialValue: release?.name ?? "")
        _text = State(initialValue: release?.description ?? "")
        _milestones = State(initialValue: release?.milestones?.map(\.title) ?? [])
    }

    private var word: String { tag.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        EditSheet(release == nil ? T.releaseNew : T.commonEdit, confirm: release == nil ? T.releasePublish : T.commonSave, ready: !word.isEmpty, save: save) {
            if release == nil {
                Section {
                    HStack(spacing: 8) {
                        CodeField(T.releaseTag, "v1.0.0", text: Binding { tag } set: { tag = $0; known = false })
                        Button { picking = .tag } label: { Image(icon: .chevronUpDown).font(.footnote.weight(.semibold)).reach() }.buttonStyle(.plain).foregroundStyle(Theme.accent).accessibilityLabel(T.releaseTagPick).room(32, 32)
                    }
                    if !known { Button { picking = .from } label: { TileLabel(T.branchSource, .gitBranch, .pink, value: from ?? T.releaseDefaultBranch).contentShape(.rect) }.foregroundStyle(.primary) }
                } footer: { if !known { Text(T.releaseTagHint) } }
            }
            Section {
                TextField(T.issueTitle, text: $title, prompt: Text(word.isEmpty ? T.issueTitle : word)).font(.headline)
                TextField(T.releaseNotes, text: $text, axis: .vertical).lineLimit(5...16)
            }
            Section {
                Button { picking = .text } label: { Label(T.issueWriteLarge, .edit) }
                Button { Task { await gather() } } label: { HStack { Label(T.releaseFromCommits, .gitCommit); Spacer(); if gathering { ProgressView() } } }.disabled(gathering || logging)
                Button { Task { await log() } } label: { HStack { Label(T.releaseFromChangelog, .journal); Spacer(); if logging { ProgressView() } } }.disabled(gathering || logging || word.isEmpty)
            } footer: { Text(T.releaseChangelogText) }
            Section {
                Button { picking = .milestone } label: { TileLabel(T.mrMilestone, .flag, .red, value: milestones.isEmpty ? T.commonNone : milestones.joined(separator: ", ")).contentShape(.rect) }.foregroundStyle(.primary)
            }
        }
        .interactiveDismissDisabled(release == nil && !(text + title).isEmpty)
        .sheet(item: $picking) { field in
            switch field {
            case .tag:
                Choosing<GitLabAPI.Tag, NamedRow<IconView, EmptyView>>(T.projectTags, isChosen: { $0.name == tag }) { gitlab, words, n in try await gitlab.page(Calls.tags(project, search: words), n) } choose: { tag = $0.name; known = true; return true } row: { t in
                    NamedRow(t.name, t.commit?.title ?? "") { IconView(.tag, size: 24) }
                }
            case .from: BranchPicker(T.branchSource, project: project, chosen: from) { from = $0 }
            case .text: Composer(T.releaseNotes, start: text, place: Whereabouts(project: project.raw), previews: shows) { text = $0; return true }
                .onDisappear { shows = false }
            case .milestone: MilestonePicker(in: .project(project), chosen: milestones.first) { milestones = $0.map { [$0.title] } ?? []; return true }
            }
        }
    }

    /// What was done since the release before, a line for each commit that isn't a merge.
    private func gather() async {
        gathering = true
        defer { gathering = false }
        await work.act {
            let gitlab = session.gitlab
            let to = known || release != nil ? word : from
            let before = try await gitlab.page(Calls.releases(project), 1, size: 20).items.first { $0.tagName != word && $0.upcomingRelease != true }?.tagName
            let last: String = if let to { to } else { try await gitlab.get(Calls.project(project)).defaultBranch ?? "HEAD" }
            let commits = if let before { try await gitlab.get(Calls.compare(project, from: before, to: last)).commits.reversed().map(\.self) } else { try await gitlab.page(Calls.commits(project, ref: last), 1, size: 50).items }
            let lines = commits.map { $0.title ?? "" }.filter { !$0.isEmpty && !$0.hasPrefix("Merge ") }.map { "- " + $0 }
            guard !lines.isEmpty else { work.notice = Notice(T.releaseNoCommits, .gitCommit, .plain); return }
            text += (text.isEmpty ? "" : "\n\n") + lines.joined(separator: "\n")
        }
    }

    /// What the commits say of themselves for the changelog, in the words and the order the project has set. It is shown before anybody else sees it.
    private func log() async {
        logging = true
        defer { logging = false }
        await work.act {
            let number = word.hasPrefix("v") ? String(word.dropFirst()) : word
            let words = try await session.gitlab.get(Calls.changelog(project, version: number, to: known || release != nil ? word : from)).words
            guard !words.isEmpty else { work.notice = Notice(T.releaseNoChangelog, .journal, .plain); return }
            text += (text.isEmpty ? "" : "\n\n") + words
            shows = true
            picking = .text
        }
    }

    private func save() async -> Bool {
        var one: Release?
        var fields: [String: JSON] = ["name": .string(title.isEmpty ? word : title), "description": .string(text)]
        if release == nil ? !milestones.isEmpty : milestones != release?.milestones?.map(\.title) ?? [] { fields["milestones"] = .list(milestones.map(JSON.string)) }
        let ok = await work.act(release == nil ? T.releaseCreated : nil) {
            if release != nil { one = try await session.gitlab.get(Calls.update(project, release: tag, fields)) } else {
                let ref: String? = if known { nil } else if let from { from } else { try await session.gitlab.get(Calls.project(project)).defaultBranch }
                one = try await session.gitlab.get(Calls.createRelease(project, tag: word, from: ref, fields))
            }
        }
        guard ok, let one else { return false }
        session.changes += 1
        done(one)
        return true
    }
}

private struct LinkEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var tag: String
    @State private var name = ""
    @State private var url = ""
    @State private var kind = Release.Link.Kind.other

    var body: some View {
        EditSheet(T.releaseLinkNew, confirm: T.commonCreate, ready: !name.isEmpty && url.asAddress != nil, save: save) {
            Section {
                TextField(T.releaseLinkName, text: $name)
                CodeField(T.commonAddress, "https://", text: $url).keyboardType(.URL)
                Picker(T.releaseLinkKind, selection: $kind) { Text(T.assetOther).tag(Release.Link.Kind.other); Text(T.assetPackage).tag(Release.Link.Kind.package); Text(T.assetImage).tag(Release.Link.Kind.image); Text(T.assetRunbook).tag(Release.Link.Kind.runbook) }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() async -> Bool {
        guard await work.act(nil, { _ = try await session.gitlab.get(Calls.addLink(project, release: tag, name: name, url: url.asAddress ?? url, kind)) }) else { return false }
        session.changes += 1
        return true
    }
}
