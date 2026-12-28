import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts
import Vault

/// A folder of the repository, with what is changed here already in it.
public struct TreeScreen: View {
    nonisolated struct Whole: Codable, Sendable { var project: String; var ref: String; var items: [TreeItem]; var away = false }
    private enum Scope: Hashable { case folder, everywhere }
    private enum Asking: Identifiable { case file, move(TreeItem); var id: String { if case let .move(i) = self { i.path } else { "" } } }

    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(Router.self) private var router
    @Environment(\.openURL) private var openURL
    var project: ProjectID
    @State private var ref: String?
    @State private var path: String
    @State private var whole = Loaded<Whole>()
    @State private var search = ""
    @State private var scope = Scope.folder
    @State private var every: [TreeItem]?
    @State private var code: [FoundCode] = []
    @State private var choosing = false
    @State private var asking: Asking?
    @State private var name = ""
    @State private var showsChanges = false

    public init(_ project: ProjectID, ref: String?, path: String) { self.project = project; _ref = State(initialValue: ref); _path = State(initialValue: path) }

    private var set: ChangeSet? { whole.value.map { session.desk.set($0.project, $0.ref) } }

    private var shown: [TreeItem] {
        guard let whole = whole.value, let set else { return [] }
        if !search.isEmpty, scope == .everywhere {
            let words = search.lowercased()
            // a name that starts with what is typed comes before a path that only has it somewhere
            return (every ?? []).filter { $0.path.lowercased().contains(words) }.sorted { rank($0, words) < rank($1, words) }.prefix(200).map(\.self)
        }
        let all = set.applied(to: whole.items, in: path).filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
        func order(_ list: [TreeItem]) -> [TreeItem] { list.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } }
        return order(all.filter(\.isFolder)) + order(all.filter { !$0.isFolder })
    }
    private func rank(_ item: TreeItem, _ words: String) -> Int { (item.name.lowercased().hasPrefix(words) ? 0 : item.name.lowercased().contains(words) ? 1000 : 2000) + item.path.count }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            Grouped {
                OldNote(from: self.whole.from, failure: self.whole.failure)
                if whole.away, let copy = session.offline.copy(of: whole.project) { AwayNote(copy) }
                ForEach(shown) { row($0, whole) }
                if !code.isEmpty { Part(T.treeInCode) { ForEach(code) { FoundRow($0, project: project) } } }
                if shown.isEmpty, code.isEmpty {
                    if !search.isEmpty, scope == .everywhere, every == nil { ProgressView().frame(maxWidth: .infinity).listRowBackground(Color.clear) } else { Blank(search.isEmpty ? .folder : .search, search.isEmpty ? T.treeEmpty : T.searchNothing) }
                }
            }
            .refreshable { await load() }
        }
        .finds($search, T.treeSearch)
        // the system's own scopes lie unseen under the field and take the touches of the first row
        .topBar { if !search.isEmpty { Segments($scope, [(.folder, T.treeHere), (.everywhere, T.treeEverywhere)]) } }
        .screen(path.split(separator: "/").last.map(String.init) ?? T.projectFiles)
        .navigationSubtitle(whole.value?.ref ?? ref ?? "")
        .toolbarTitleMenu { above }
        .toolbar { bar }
        .sheet(isPresented: $choosing) { BranchPicker(project: project, chosen: whole.value?.ref, withTags: true) { ref = $0; every = nil } }
        .sheet(isPresented: $showsChanges) { if let set { ChangesSheet(set) } }
        .alert(asks, isPresented: Binding { asking != nil } set: { if !$0 { asking = nil } }, presenting: asking) { what in
            TextField(T.treePath, text: $name).textInputAutocapitalization(.never).autocorrectionDisabled()
            Button(T.commonCancel, role: .cancel) {}
            Button(T.commonDone) { answer(what) }
        } message: { _ in Text(T.treePathHint) }
        .task(id: Key(ref: ref, changes: session.changes)) { await load() }
        .task(id: scope == .everywhere ? search : "") { await findCode() }
        .task(id: scope == .everywhere && !search.isEmpty) { if scope == .everywhere, !search.isEmpty, every == nil { await loadEvery() } }
    }

    private struct Key: Hashable { var ref: String?; var changes: Int }
    private var asks: String { if case .move = asking { T.treeMove } else { T.treeNewFile } }

    // MARK: a row

    private func row(_ item: TreeItem, _ whole: Whole) -> some View {
        let web = Int(project.raw) == nil ? session.instance.page(project, "-/\(item.isFolder ? "tree" : "blob")/\(whole.ref)/\(item.path)") : nil
        let change = set?[item.path], touched = item.isFolder && set?.files.contains { $0.path.hasPrefix(item.path + "/") || $0.was?.hasPrefix(item.path + "/") == true } == true
        let place = item.isFolder ? Place.tree(project, ref: whole.ref, path: item.path) : .file(project, ref: whole.ref, path: item.path, line: nil)
        return NavigationLink(value: place) {
            HStack(spacing: 16) {
                Image(icon: item.isFolder ? .folderFilled : item.type == "commit" ? .box : FileKind.icon(item.name)).font(.title3).foregroundStyle(item.isFolder ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.secondary)).frame(width: 28).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name).lineLimit(1).truncationMode(.middle)
                    if !search.isEmpty, scope == .everywhere, item.path != item.name { Text(item.path.dropLast(item.name.count + 1)).font(.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head) }
                }
                Spacer(minLength: 0)
                if let change { ChangeMark(change.kind) } else if touched { Circle().fill(Theme.accent).frame(width: 8, height: 8).accessibilityLabel(T.changesTitle) }
            }
        }
        .contextMenu {
            if let web { WebActions(web) }
            if !item.isFolder, session.canWrite, item.type != "commit" {
                Divider()
                Button { name = item.path; asking = .move(item) } label: { Label(T.treeMove, .rename) }
                Button(role: .destructive) { delete(item, whole) } label: { Label(T.commonDelete, .trash) }
            }
        }
        .swipeActions {
            if !item.isFolder, session.canWrite, item.type != "commit" {
                Button(role: .destructive) { delete(item, whole) } label: { Label(T.commonDelete, .trash) }
                Button { name = item.path; asking = .move(item) } label: { Label(T.treeMove, .rename) }.tint(.indigo)
            }
        }
    }

    // MARK: the bars

    /// The folders this one lies in, as in Files.
    @ViewBuilder private var above: some View {
        let words = path.split(separator: "/").map(String.init), ref = whole.value?.ref
        ForEach(words.indices.reversed().dropFirst(0), id: \.self) { i in
            if i > 0 { Button { router.open(.tree(project, ref: ref, path: words[..<i].joined(separator: "/"))) } label: { Label(words[i - 1], .folder) } }
        }
        if !words.isEmpty { Button { router.open(.tree(project, ref: ref, path: "")) } label: { Label(whole.value?.project.split(separator: "/").last.map(String.init) ?? "", .box) } }
    }

    @ToolbarContentBuilder private var bar: some ToolbarContent {
        ToolbarItem { Button { choosing = true } label: { Image(icon: .gitBranch) }.accessibilityLabel(T.projectBranches).accessibilityValue(whole.value?.ref ?? "") }
        ToolbarSpacer(.fixed)
        ToolbarItem {
            Menu {
                if let set, !set.isEmpty { Button { showsChanges = true } label: { Label(T.changesTitle, .fileDiff); Text(T.changesCount(count: set.files.count)) } }
                if let whole = whole.value {
                    if session.canWrite { Button { name = path.isEmpty ? "" : path + "/"; asking = .file } label: { Label(T.treeNewFile, .filePlus) } }
                    Button { router.open(.commits(project, ref: path.isEmpty ? whole.ref : whole.ref + "/" + path)) } label: { Label(T.projectCommits, .history) }
                    Button { router.open(.compare(project, from: nil, to: whole.ref)) } label: { Label(T.compareTitle, .compare) }
                    offline(whole)
                    if Int(project.raw) == nil { Button { UIApplication.shared.open(session.instance.page(project, "-/tree/\(whole.ref)/\(path)")) } label: { Label(T.commonBrowser, .externalLink) } }
                }
            } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore)
        }
    }

    @ViewBuilder private func offline(_ whole: Whole) -> some View {
        if session.offline.coming.contains(whole.project) { Label(T.offlineComing, .download) } else {
            let copy = session.offline.copy(of: whole.project)
            Button { Task { await work.act(T.offlineTaken) { try await session.offline.take(whole.project, ref: whole.ref) } } } label: {
                Label(copy == nil ? T.offlineTake : T.offlineRenew, copy == nil ? .download : .refresh)
                if let copy { Text(T.offlineFrom(time: Ago.words(copy.at))) }
            }
            if let copy { Button(role: .destructive) { session.offline.remove(copy) } label: { Label(T.offlineRemove, .trash) } }
        }
    }

    // MARK: changing

    private func answer(_ what: Asking) {
        guard let whole = whole.value else { return }
        let new = name.split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: "/")
        guard !new.isEmpty else { return }
        switch what {
        case .file:
            guard !shown.contains(where: { $0.path == new }) else { work.notice = Notice(T.treeTaken, .alertTriangle, .bad); return }
            session.desk.change(whole.project, whole.ref) { $0.create(new) }
            router.open(.file(project, ref: whole.ref, path: new, line: nil))
        case let .move(item):
            Task {
                let before = await before(item, whole)
                let done = session.desk.change(whole.project, whole.ref) { $0.move(item.path, to: new, before: before.0, seen: before.1) }
                if done { Haptics.done() } else { work.notice = Notice(T.treeTaken, .alertTriangle, .bad) }
            }
        }
    }

    private func delete(_ item: TreeItem, _ whole: Whole) {
        Haptics.tap()
        Task {
            let before = await before(item, whole)
            withAnimation { session.desk.change(whole.project, whole.ref) { $0.delete(item.path, before: before.0, seen: before.1) } }
        }
    }

    /// The text the server has, so that the change can be looked at before it is committed.
    private func before(_ item: TreeItem, _ whole: Whole) async -> (String?, String?) {
        guard set?[item.path] == nil, let file = try? await session.gitlab.get(Calls.file(project, item.path, ref: whole.ref)) else { return (nil, nil) }
        return (file.data.flatMap { String(data: $0, encoding: .utf8) }, file.lastCommitId)
    }

    // MARK: loading

    private func load() async {
        let (project, ref, path, offline, session) = (project, ref, path, session.offline, session)
        await whole.load("tree \(project.raw) \(ref ?? "") \(path)", session) { gitlab in
            let name = (try? await session.path(of: project)) ?? project.raw
            do {
                let branch = if let ref { ref } else { try await gitlab.get(Calls.project(project)).defaultBranch ?? "main" }
                do { return Whole(project: name, ref: branch, items: try await gitlab.all(Calls.tree(project, path: path, ref: branch), most: 3000)) } catch Failure.notFound where session.desk.set(name, branch).files.contains(where: { $0.path.hasPrefix(path + "/") }) {
                    // a folder that is only here so far
                    return Whole(project: name, ref: branch, items: [])
                }
            } catch Failure.offline {
                guard let (copy, archive) = offline.archive(name, ref: ref) else { throw Failure.offline }
                return Whole(project: name, ref: copy.ref, items: archive.list(path).map(TreeItem.init), away: true)
            }
        }
        guard whole.value == nil, whole.failure == .notFound else { return }
        // a branch with slashes in its name
        for case let .tree(_, ref?, path) in Place.tree(project, ref: ref, path: path).otherReadings where await exists(ref) { (self.ref, self.path) = (ref, path); return }
    }
    private func exists(_ branch: String) async -> Bool { (try? await session.gitlab.get(Calls.branch(project, branch))) != nil }

    /// Words inside files: the server looks for three letters at least, the copy on the device for any.
    private func findCode() async {
        let words = search.trimmingCharacters(in: .whitespaces)
        guard scope == .everywhere, words.count > 2, let whole = whole.value, (try? await Task.sleep(for: .milliseconds(400))) != nil else { code = []; return }
        if let (_, archive) = session.offline.archive(whole.project, ref: whole.ref), whole.away || !Reach.shared.online {
            let found = await Self.look(archive, words)
            if !Task.isCancelled { code = found.map { FoundCode($0, ref: whole.ref) } }
            return
        }
        let found: [FoundCode]? = try? await session.gitlab.page(Calls.search(words, scope: "blobs", in: project).with(["ref": whole.ref]), 1, size: 40).items
        if let found { code = found }
    }
    @concurrent private static func look(_ archive: Archive, _ words: String) async -> [Archive.Found] { archive.search(words) }

    private func loadEvery() async {
        guard let whole = whole.value else { return }
        if let (_, archive) = session.offline.archive(whole.project, ref: whole.ref), whole.away { every = archive.entries.filter { !$0.isFolder }.map(TreeItem.init); return }
        every = (try? await session.gitlab.all(Calls.tree(project, path: "", ref: whole.ref).with(["recursive": "true"]), most: 8000))?.filter { !$0.isFolder } ?? []
    }
}

extension TreeItem {
    init(_ entry: Archive.Entry) { self.init(id: entry.path, name: entry.path.split(separator: "/").last.map(String.init) ?? entry.path, type: entry.isFolder ? "tree" : "blob", path: entry.path) }
}

extension FoundCode {
    init(_ found: Archive.Found, ref: String) { self.init(path: found.path, ref: ref, startline: found.line, data: found.text) }
}

/// Said over what comes from the copy on this device.
struct AwayNote: View {
    var copy: Library.Copy
    init(_ copy: Library.Copy) { self.copy = copy }
    var body: some View {
        Label(T.offlineShown(time: Ago.words(copy.at)), .offline).font(.subheadline).foregroundStyle(.secondary)
    }
}

/// The letter of a changed file, as every editor writes it.
struct ChangeMark: View {
    var kind: FileChange.Kind
    init(_ kind: FileChange.Kind) { self.kind = kind }
    var body: some View {
        let (letter, color, word) = switch kind {
        case .added: ("A", Theme.ok, T.changeAdded)
        case .edited: ("M", Theme.warn, T.changeEdited)
        case .moved: ("R", Theme.run, T.changeMoved)
        case .deleted: ("D", Theme.bad, T.changeDeleted)
        }
        Text(letter).font(.system(.footnote, design: .monospaced, weight: .bold)).foregroundStyle(color.ink).frame(width: 20).accessibilityLabel(word)
    }
}

enum FileKind {
    private static func end(_ name: String) -> String { name.lowercased().split(separator: ".").last.map(String.init) ?? "" }
    static func icon(_ name: String) -> Icon {
        switch end(name) {
        case "md", "txt", "rst", "adoc", "license": .fileText
        case "png", "jpg", "jpeg", "gif", "webp", "heic", "svg", "ico", "avif": .photo
        case "zip", "gz", "tar", "xz", "7z", "jar": .archive
        case "lock", "pem", "key": .lock
        case "yml", "yaml", "toml", "ini", "conf", "env", "plist": .settings
        case "sh", "bash", "zsh", "fish", "makefile", "dockerfile": .terminal2
        default: name.contains(".") ? .fileCode : .file
        }
    }
    static func isPicture(_ name: String) -> Bool { ["png", "jpg", "jpeg", "gif", "webp", "heic", "ico", "avif", "bmp"].contains(end(name)) }
    static func isProse(_ name: String) -> Bool { ["md", "markdown", "mdown"].contains(end(name)) }
}
