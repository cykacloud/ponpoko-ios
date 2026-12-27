import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// The names of registries are the same in every language.
enum Registry {
    static let all = ["npm", "maven", "nuget", "pypi", "generic", "composer", "conan", "debian", "golang", "helm", "terraform_module"]
    static func words(_ raw: String) -> String {
        switch raw { case "npm": "npm"; case "maven": "Maven"; case "nuget": "NuGet"; case "pypi": "PyPI"; case "generic": T.packageGeneric; case "composer": "Composer"; case "conan": "Conan"; case "debian": "Debian"; case "golang": "Go"; case "helm": "Helm"; case "terraform_module": "Terraform"; default: raw }
    }
    static func color(_ raw: String) -> Color { switch raw { case "npm": .red; case "maven": .orange; case "nuget": .indigo; case "pypi": .blue; case "helm": .cyan; case "golang": .teal; case "composer": .brown; case "terraform_module": .purple; default: .gray } }
}

/// What a project or a group has published for others to build on.
public struct PackagesScreen: View {
    @Environment(Session.self) private var session
    var space: Space
    @State private var pages = Pages<Package>()
    @State private var type: String?
    @State private var search = ""
    @State private var asked = ""

    public init(_ space: Space) { self.space = space }
    private struct Key: Hashable { var type: String?; var asked: String }

    public var body: some View {
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { PackageRow(package: $0, space: space) }
            ListEnd(pages, retry: load) { if asked.isEmpty, type == nil { Blank(.box, T.packagesEmpty, T.packagesEmptyText) } else { Blank(.box, T.searchNothing) } }
        }
        .refreshable { await load() }
        .looks(for: $search, prompt: T.packagesSearch, $asked)
        .screen(T.packagesTitle)
        .toolbar {
            ToolbarItem {
                Menu {
                    Picker(T.packageType, selection: $type) { Text(T.commonAll).tag(String?.none); ForEach(Registry.all, id: \.self) { Text(Registry.words($0)).tag(Optional($0)) } }.pickerStyle(.inline)
                } label: { Image(icon: .filter).foregroundStyle(type == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(Theme.accent)) }
                    .accessibilityLabel(T.packageType).accessibilityValue(type.map(Registry.words) ?? T.commonAll)
            }
        }
        .task(id: Key(type: type, asked: asked)) { pages.clear(); await load() }
        .onChange(of: session.changes) { Task { await load() } }
    }

    private func load() async {
        let (space, type, asked) = (space, type, asked)
        await pages.load(asked.isEmpty && type == nil ? "packages \(space.key)" : nil, session) { try await Slice($0.page(Calls.packages(in: space, search: asked.isEmpty ? nil : asked, type: type), Int($1 ?? "1") ?? 1)) }
    }
}

private struct PackageRow: View {
    @Environment(Session.self) private var session
    var package: Package
    var space: Space

    var body: some View {
        // a group's list says which project each lives in
        let home = package.projectPath.map(ProjectID.init(path:)) ?? package.projectId.map(ProjectID.init(_:)) ?? space.project ?? ProjectID(0)
        PlaceLink(.package(home, package.id), web: session.web(.project(home), "-/packages/\(package.id)")) {
            FeedRow(package.name, over: [Registry.words(package.packageType), space.isGroup ? package.projectPath?.split(separator: "/").last.map(String.init) : nil].compactMap(\.self).joined(separator: " · "), date: package.createdAt, dim: package.status == "deprecated") {
                IconTile(.box, Registry.color(package.packageType))
            } foot: {
                Flow(spacing: 10) {
                    if let version = package.version { Meta(version, .versions) }
                    ForEach(package.tags ?? [], id: \.name) { Meta($0.name, .tag) }
                    if package.status == "error" { Mark(T.packageBroken, .alertTriangle, Theme.bad) }
                    if package.status == "deprecated" { Mark(T.packageDeprecated, .alertTriangle, Theme.warn) }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One version of a package, with its files.
public struct PackageScreen: View {
    nonisolated struct Whole: Codable, Sendable { var package: Package; var files: [Package.File] }
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var id: Int
    @State private var whole = Loaded<Whole>()
    @State private var deleting = false
    @State private var dropping: Package.File?

    public init(_ project: ProjectID, _ id: Int) { self.project = project; self.id = id }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            let p = whole.package
            Grouped(glow: Registry.color(p.packageType)) {
                Section {
                    OldNote(from: self.whole.from, failure: self.whole.failure)
                    VStack(alignment: .leading, spacing: 12) {
                        Flow(spacing: 8) {
                            StatePill(Registry.words(p.packageType), .box, Registry.color(p.packageType))
                            if p.status == "deprecated" { StatePill(T.packageDeprecated, .alertTriangle, Theme.warn) }
                        }
                        Text(p.name).font(.title.weight(.bold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        if let date = p.createdAt { Meta(Ago.words(date), .clock) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .pageHead()
                Section {
                    if let version = p.version { LabeledContent(T.packageVersion) { HStack(spacing: 4) { Text(version).font(Mono.body); CopyButton("\(p.name)@\(version)") } } }
                    if let tags = p.tags, !tags.isEmpty { ValueRow(T.projectTags, tags.map(\.name).joined(separator: ", ")) }
                    if let date = p.lastDownloadedAt { ValueRow(T.packageTaken, Ago.words(date)) }
                }
                if let run = p.pipeline { Section { PipelineRow(run, project: project.raw) } }
                Part(T.packageFiles) {
                    ForEach(whole.files) { file(p, $0) }
                    if whole.files.isEmpty { Text(T.packageNoFiles).foregroundStyle(.secondary) }
                }
            }
            .refreshable { await load() }
        }
        .screen(whole.value?.package.version ?? T.packagesTitle)
        .toolbar {
            ToolbarItem {
                Menu {
                    if let url = session.web(.project(project), "-/packages/\(id)") { WebActions(url) }
                    if session.canWrite, whole.value != nil { Divider(); Button(role: .destructive) { deleting = true } label: { Label(T.packageDelete, .trash) } }
                } label: { Image(icon: .dots) }
                    .accessibilityLabel(T.commonMore)
            }
        }
        .confirmationDialog(T.packageDeleteAsk, isPresented: $deleting, titleVisibility: .visible) { Button(T.commonDelete, role: .destructive) { Task { await delete() } } } message: { Text(T.packageDeleteText) }
        .confirmationDialog(T.packageFileDeleteAsk(name: dropping?.fileName ?? ""), isPresented: Binding { dropping != nil } set: { if !$0 { dropping = nil } }, titleVisibility: .visible, presenting: dropping) { f in Button(T.commonDelete, role: .destructive) { Task { await drop(f) } } } message: { _ in Text(T.commonNoReturn) }
        .task(id: session.changes) { await load() }
    }

    @ViewBuilder private func file(_ p: Package, _ f: Package.File) -> some View {
        let text = [f.size.map(bytes), f.createdAt.map { Ago.words($0) }].compactMap(\.self).joined(separator: " · ")
        SwiftUI.Group {
            if let call = Calls.download(project, p, f) { FileRow(f.fileName) { try await $0.file(call) } label: { NamedRow(f.fileName, text) { IconView(.file, size: 24).foregroundStyle(.secondary) } } } else {
                NamedRow(f.fileName, text) { IconView(.file, size: 24).foregroundStyle(.secondary) }
            }
        }
        .contextMenu {
            if let sum = f.fileSha256 { Button { UIPasteboard.general.string = sum; Haptics.tap() } label: { Label(T.packageSum, .hash) } }
            if session.canWrite { Button(role: .destructive) { dropping = f } label: { Label(T.commonDelete, .trash) } }
        }
        .swipeActions { if session.canWrite { Button { dropping = f } label: { Label(T.commonDelete, .trash) }.tint(Theme.bad) } }
    }

    private func load() async {
        let (project, id) = (project, id)
        await whole.load("package \(project.raw) \(id)", session) { gitlab in
            async let package = gitlab.get(Calls.package(project, id))
            async let files = gitlab.all(Calls.files(project, package: id), most: 300)
            return try await Whole(package: package, files: files)
        }
    }

    private func drop(_ file: Package.File) async { if await work.act(nil, { try await session.gitlab.run(Calls.delete(project, package: id, file: file.id)) }) { session.changes += 1 } }
    private func delete() async {
        guard await work.act(T.packageDeleted, { try await session.gitlab.run(Calls.delete(project, package: id)) }) else { return }
        dismiss()
        session.changes += 1
    }
}
