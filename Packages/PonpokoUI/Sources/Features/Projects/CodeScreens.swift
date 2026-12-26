import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// A folder of the repository.
public struct TreeScreen: View {
    nonisolated struct Whole: Codable, Sendable { var ref: String; var items: [TreeItem] }
    @Environment(Session.self) private var session
    var project: ProjectID
    @State private var ref: String?
    @State private var path: String
    @State private var whole = Loaded<Whole>()
    @State private var search = ""
    @State private var choosing = false

    public init(_ project: ProjectID, ref: String?, path: String) { self.project = project; _ref = State(initialValue: ref); _path = State(initialValue: path) }

    private var shown: [TreeItem] {
        let all = whole.value?.items ?? []
        let found = search.isEmpty ? all : all.filter { $0.name.localizedCaseInsensitiveContains(search) }
        return found.filter(\.isFolder) + found.filter { !$0.isFolder }
    }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            GlassList {
                OldNote(from: self.whole.from, failure: self.whole.failure)
                ForEach(shown) { item in
                    PlaceLink(item.isFolder ? .tree(project, ref: whole.ref, path: item.path) : .file(project, ref: whole.ref, path: item.path, line: nil),
                              web: Int(project.raw) == nil ? session.instance.page(project, "-/\(item.isFolder ? "tree" : "blob")/\(whole.ref)/\(item.path)") : nil) {
                        HStack(spacing: 12) {
                            IconView(item.isFolder ? .folderFilled : item.type == "commit" ? .box : FileKind.icon(item.name), size: 22).foregroundStyle(item.isFolder ? Theme.accent : Theme.text3)
                            Text(item.name).font(Onest.body).foregroundStyle(Theme.text).lineLimit(1).truncationMode(.middle)
                        }
                    }
                }
                if shown.isEmpty { Blank(.folder, search.isEmpty ? T.treeEmpty : T.searchNothing) }
            }
            .refreshable { await load() }
        }
        .searchable(text: $search, prompt: T.treeSearch)
        .screen(path.split(separator: "/").last.map(String.init) ?? T.projectFiles)
        .toolbar {
            ToolbarItem {
                Button { choosing = true } label: { HStack(spacing: 5) { IconView(.gitBranch, size: 17); Text(whole.value?.ref ?? ref ?? "").font(Onest.footnote.weight(.medium)).lineLimit(1).frame(maxWidth: 130) } }
                    .accessibilityLabel(T.projectBranches).accessibilityValue(whole.value?.ref ?? "")
            }
        }
        .sheet(isPresented: $choosing) { BranchPicker(project: project, chosen: whole.value?.ref) { ref = $0 } }
        .task(id: ref) { await load() }
    }

    private func load() async {
        let (project, ref, path) = (project, ref, path)
        await whole.load("tree \(project.raw) \(ref ?? "") \(path)", session) { gitlab in
            let branch = if let ref { ref } else { try await gitlab.get(Calls.project(project)).defaultBranch ?? "main" }
            return Whole(ref: branch, items: try await gitlab.all(Calls.tree(project, path: path, ref: branch), most: 3000))
        }
        guard whole.value == nil, whole.failure == .notFound else { return }
        // a branch with slashes in its name
        for case let .tree(_, ref?, path) in Place.tree(project, ref: ref, path: path).otherReadings where await exists(ref) { (self.ref, self.path) = (ref, path); return }
    }
    private func exists(_ branch: String) async -> Bool { (try? await session.gitlab.get(Endpoint<Branch>(.get, ["projects", project.raw, "repository", "branches", branch]))) != nil }
}

enum FileKind {
    static func icon(_ name: String) -> Icon {
        switch name.lowercased().split(separator: ".").last.map(String.init) ?? "" {
        case "md", "txt", "rst", "adoc": .fileText
        case "png", "jpg", "jpeg", "gif", "webp", "heic", "svg", "ico", "avif": .photo
        case "zip", "gz", "tar", "xz", "7z", "jar": .archive
        case "lock", "pem", "key": .lock
        case "yml", "yaml", "toml", "ini", "conf", "env", "plist": .settings
        case "sh", "bash", "zsh", "fish": .terminal2
        default: name.contains(".") ? .fileCode : .file
        }
    }
    static func isPicture(_ name: String) -> Bool { ["png", "jpg", "jpeg", "gif", "webp", "heic", "ico", "avif", "bmp"].contains(name.lowercased().split(separator: ".").last.map(String.init) ?? "") }
    static func isProse(_ name: String) -> Bool { ["md", "markdown", "mdown"].contains(name.lowercased().split(separator: ".").last.map(String.init) ?? "") }
}

struct BranchPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    var project: ProjectID
    var chosen: String?
    var choose: (String) -> Void
    @State private var pages = Pages<Branch>()
    @State private var search = ""

    var body: some View {
        NavigationStack {
            GlassList {
                ForEach(pages.items) { b in
                    Button { choose(b.name); dismiss() } label: {
                        HStack { Text(b.name).font(Mono.body).foregroundStyle(Theme.text).lineLimit(2); Spacer(); if b.name == chosen { IconView(.check, size: 18).foregroundStyle(Theme.accent) } }
                    }
                }
                ListEnd(pages, retry: load) { Blank(.gitBranch, T.searchNothing) }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always))
            .screen(T.projectBranches)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
        .presentationDetents([.medium, .large])
        .task(id: search) { if !search.isEmpty { guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return } }; await load() }
    }
    private func load() async {
        let (project, search) = (project, search)
        await pages.load(nil, session) { try await Slice($0.page(Calls.branches(project, search: search.isEmpty ? nil : search), Int($1 ?? "1") ?? 1)) }
    }
}

/// One file: code by colours, Markdown as a page, a picture as a picture.
public struct FileScreen: View {
    nonisolated struct Whole: Codable, Sendable { var file: RepositoryFile; var ref: String }
    @Environment(Session.self) private var session
    var place: Place
    @State private var whole = Loaded<Whole>()
    @State private var raw = false
    @State private var wraps = Look.shared.codeWraps
    @State private var project: ProjectID

    public init(_ project: ProjectID, ref: String, path: String, line: Int?) { place = .file(project, ref: ref, path: path, line: line); _project = State(initialValue: project) }

    private var line: Int? { if case let .file(_, _, _, line) = place { line } else { nil } }
    private var name: String { if case let .file(_, _, path, _) = place { path.split(separator: "/").last.map(String.init) ?? path } else { "" } }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            if FileKind.isPicture(whole.file.fileName), let image = whole.file.data.flatMap(UIImage.init(data:)) {
                ScrollView { Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: image.size.width).clipShape(.rect(cornerRadius: 14)).padding(20).page() }.background { Backdrop() }
            } else if let data = whole.file.data, !data.prefix(8000).contains(0), let text = String(data: data, encoding: .utf8) {
                if FileKind.isProse(whole.file.fileName), !raw, line == nil {
                    ScrollView { ProseView(text, in: Whereabouts(project: project.raw, ref: whole.ref, folder: whole.file.filePath.split(separator: "/").dropLast().joined(separator: "/"))).padding(18).page() }.background { Backdrop() }
                } else { CodeFileView(text, path: whole.file.filePath, line: line, wraps: wraps) }
            } else {
                ScrollView { Blank(.file, T.fileBinary, bytes(whole.file.size)).padding(.top, 80) }.background { Backdrop() }
            }
        }
        .screen(name)
        .toolbar { ToolbarItem { if let whole = whole.value { menu(whole) } } }
        .task { await load() }
    }

    private func menu(_ whole: Whole) -> some View {
        Menu {
            if FileKind.isProse(name) { Button { raw.toggle() } label: { MenuLabel(raw ? T.filePage : T.fileSource, raw ? .eye : .code) } }
            Button { wraps.toggle() } label: { MenuLabel(wraps ? T.fileNoWrap : T.fileWrap, .menu2) }
            if let data = whole.file.data {
                if let text = String(data: data, encoding: .utf8) { Button { UIPasteboard.general.string = text; Haptics.tap() } label: { MenuLabel(T.fileCopy, .copy) } }
                ShareLink(item: SharedFile(name: whole.file.fileName, data: data), preview: SharePreview(whole.file.fileName)) { MenuLabel(T.fileShare, .share) }
            }
            NavigationLink(value: Place.commits(project, ref: whole.ref + "/" + whole.file.filePath)) { MenuLabel(T.fileHistory, .history) }
            if Int(project.raw) == nil { Button { UIApplication.shared.open(session.instance.page(project, "-/blob/\(whole.ref)/\(whole.file.filePath)")) } label: { MenuLabel(T.commonBrowser, .externalLink) } }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    private func load() async {
        let place = place
        guard case let .file(project, ref, path, _) = place else { return }
        await whole.load("file \(project.raw) \(ref) \(path)", session) { gitlab in
            do { return Whole(file: try await gitlab.get(Calls.file(project, path, ref: ref)), ref: ref) } catch Failure.notFound {
                for case let .file(_, ref, path, _) in place.otherReadings {
                    if let file = try? await gitlab.get(Calls.file(project, path, ref: ref)) { return Whole(file: file, ref: ref) }
                }
                throw Failure.notFound
            }
        }
    }
}

nonisolated struct SharedFile: Transferable {
    var name: String
    var data: Data
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .data) { $0.data }.suggestedFileName { $0.name }
    }
}

public struct CommitsScreen: View {
    @Environment(Session.self) private var session
    var project: ProjectID
    var ref: String?
    @State private var pages = Pages<Commit>()

    /// `ref` may be followed by a file: then only its commits.
    public init(_ project: ProjectID, ref: String?) { self.project = project; self.ref = ref }

    public var body: some View {
        GlassList {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(days, id: \.0) { day, commits in Part(day) { ForEach(commits) { CommitRow($0, project: project) } } }
            ListEnd(pages, retry: load) { Blank(.gitCommit, T.commitsEmpty) }
        }
        .refreshable { await load() }
        .screen(T.projectCommits)
        .task { await load() }
    }

    private var days: [(String, [Commit])] {
        var out: [(String, [Commit])] = []
        for c in pages.items {
            let day = (c.authoredDate ?? c.createdAt)?.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(T.locale)) ?? ""
            if out.last?.0 == day { out[out.count - 1].1.append(c) } else { out.append((day, [c])) }
        }
        return out
    }

    private func load() async {
        let (project, ref) = (project, ref)
        await pages.load("commits \(project.raw) \(ref ?? "")", session) { gitlab, page in
            let n = Int(page ?? "1") ?? 1
            do { return try await Slice(gitlab.page(Calls.commits(project, ref: ref), n)) } catch Failure.notFound {
                let words = (ref ?? "").split(separator: "/").map(String.init)
                for i in stride(from: words.count - 1, to: 0, by: -1) {
                    let found = try? await gitlab.page(Calls.commits(project, ref: words[..<i].joined(separator: "/"), path: words[i...].joined(separator: "/")), n)
                    if let found, !found.items.isEmpty { return Slice(found) }
                }
                throw Failure.notFound
            }
        }
    }
}

public struct CommitScreen: View {
    nonisolated struct Whole: Codable, Sendable { var commit: Commit; var files: [DiffFile] }
    @Environment(Session.self) private var session
    var project: ProjectID
    var sha: String
    @State private var whole = Loaded<Whole>()

    public init(_ project: ProjectID, _ sha: String) { self.project = project; self.sha = sha }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(whole.commit.title ?? "").font(Onest.title3.weight(.bold)).textSelection(.enabled).accessibilityAddTraits(.isHeader)
                        let rest = (whole.commit.message ?? "").split(separator: "\n", omittingEmptySubsequences: false).dropFirst().joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                        if !rest.isEmpty { Text(rest).font(Onest.subheadline).foregroundStyle(Theme.text2).textSelection(.enabled) }
                        HStack(spacing: 9) {
                            Avatar(whole.commit.authorName ?? "?", nil, size: 28)
                            Text(whole.commit.authorName ?? "").font(Onest.subheadline.weight(.semibold))
                            if let date = whole.commit.authoredDate { Text(Ago.full(date)).font(Onest.footnote).foregroundStyle(Theme.text2) }
                        }
                        .accessibilityElement(children: .combine)
                        HStack(spacing: 10) {
                            Text(whole.commit.shortId ?? String(sha.prefix(8))).font(Mono.footnote).foregroundStyle(Theme.text2)
                            CopyButton(whole.commit.id, label: T.commitCopy)
                            Spacer()
                            if let s = whole.commit.stats { Changes(s.additions, s.deletions) }
                        }
                    }
                    .padding(18)
                    DiffList(whole.files)
                }
                .padding(.bottom, 24)
                .page(1100)
            }
            .refreshable { await load() }
            .background { Backdrop() }
        }
        .screen(String(sha.prefix(8)))
        .toolbar { if let url = whole.value?.commit.webUrl.flatMap(URL.init(string:)) { ToolbarItem { Menu { WebActions(url) } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } } }
        .task { await load() }
    }

    private func load() async {
        let (project, sha) = (project, sha)
        await whole.load("commit \(project.raw) \(sha)", session) { gitlab in
            async let files = gitlab.all(Calls.diff(project, commit: sha))
            return Whole(commit: try await gitlab.get(Calls.commit(project, sha)), files: try await files)
        }
    }
}

public struct BranchesScreen: View {
    @Environment(Session.self) private var session
    var project: ProjectID
    @State private var pages = Pages<Branch>()
    @State private var search = ""
    public init(_ project: ProjectID) { self.project = project }

    public var body: some View {
        GlassList {
            ForEach(pages.items) { b in
                PlaceLink(.tree(project, ref: b.name, path: "")) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 7) {
                            Text(b.name).font(Mono.body.weight(.medium)).foregroundStyle(Theme.text).lineLimit(2)
                            if b.protected == true { IconView(.shieldLock, size: 16).foregroundStyle(Theme.warn).accessibilityHidden(false).accessibilityLabel(T.branchProtected) }
                            if b.default == true { Pill(T.branchDefault, color: Theme.accent) } else if b.merged == true { Pill(T.stateMerged, .gitMerge, color: Theme.merged) }
                        }
                        if let c = b.commit { Text("\(c.title ?? "") · \(c.authoredDate.map { Ago.words($0) } ?? "")").font(Onest.caption).foregroundStyle(Theme.text2).lineLimit(1) }
                    }
                    .padding(.vertical, 2)
                }
                .accessibilityElement(children: .combine)
            }
            ListEnd(pages, retry: load) { Blank(.gitBranch, T.searchNothing) }
        }
        .refreshable { await load() }
        .searchable(text: $search)
        .screen(T.projectBranches)
        .task(id: search) { if !search.isEmpty { guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return } }; await load() }
    }
    private func load() async {
        let (project, search) = (project, search)
        await pages.load(search.isEmpty ? "branches \(project.raw)" : nil, session) { try await Slice($0.page(Calls.branches(project, search: search.isEmpty ? nil : search), Int($1 ?? "1") ?? 1)) }
    }
}
