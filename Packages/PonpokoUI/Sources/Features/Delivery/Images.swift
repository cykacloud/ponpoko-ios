import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// The container images of a project or a group.
public struct ImagesScreen: View {
    @Environment(Session.self) private var session
    var space: Space
    @State private var pages = Pages<ImageRepository>()

    public init(_ space: Space) { self.space = space }

    public var body: some View {
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { image in
                NavigationLink(value: Place.image(image.projectId.map(ProjectID.init(_:)) ?? space.project ?? ProjectID(0), image.id)) {
                    NamedRow(image.name.flatMap { $0.isEmpty ? nil : $0 } ?? image.path.split(separator: "/").last.map(String.init) ?? image.path, image.isGoing ? T.imageGoing : image.path) { IconTile(.cube, image.isGoing ? .gray : .blue, size: 36) } trail: {
                        if let n = image.tagsCount { Text(T.imageTags(count: n)).font(.subheadline).foregroundStyle(.secondary) }
                    }
                }
                .disabled(image.isGoing).accessibilityElement(children: .combine)
            }
            ListEnd(pages, retry: load) { Blank(.cube, T.imagesEmpty, T.imagesEmptyText) }
        }
        .refreshable { await load() }
        .screen(T.imagesTitle)
        .task(id: session.changes) { await load() }
    }

    private func load() async { let space = space; await pages.load("images \(space.key)", session) { try await Slice($0.page(Calls.images(in: space), Int($1 ?? "1") ?? 1)) } }
}

/// The versions of one image.
public struct ImageScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var id: Int
    @State private var image = Loaded<ImageRepository>()
    @State private var tags = Pages<ImageTag>()
    /// Size and day of a tag come one by one, for those that are seen.
    @State private var details: [String: ImageTag] = [:]
    @State private var dropping: ImageTag?
    @State private var deleting = false

    public init(_ project: ProjectID, _ id: Int) { self.project = project; self.id = id }

    public var body: some View {
        Showing(image, retry: load) { image in
            Grouped(glow: .blue) {
                Section {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 4) { Text(T.imageAddress).font(.footnote).foregroundStyle(.secondary); Text(image.location).font(Mono.body).textSelection(.enabled) }
                        Spacer(minLength: 0)
                        CopyButton(image.location)
                    }
                }
                Part(T.projectTags) {
                    ForEach(tags.items) { row($0) }
                    ListEnd(tags, retry: loadTags) { Text(T.imageNoTags).foregroundStyle(.secondary) }
                }
            }
            .refreshable { details = [:]; await load(); await loadTags() }
        }
        .screen(image.value.map { $0.name.flatMap { $0.isEmpty ? nil : $0 } ?? $0.path.split(separator: "/").last.map(String.init) ?? $0.path } ?? T.imagesTitle)
        .toolbar {
            ToolbarItem {
                Menu {
                    if let url = session.web(.project(project), "container_registry/\(id)") { WebActions(url) }
                    if session.canWrite, image.value != nil { Divider(); Button(role: .destructive) { deleting = true } label: { Label(T.imageDelete, .trash) } }
                } label: { Image(icon: .dots) }
                    .accessibilityLabel(T.commonMore)
            }
        }
        .confirmationDialog(T.imageDeleteAsk, isPresented: $deleting, titleVisibility: .visible) { Button(T.commonDelete, role: .destructive) { Task { await delete() } } } message: { Text(T.imageDeleteText) }
        .confirmationDialog(T.imageTagDeleteAsk(name: dropping?.name ?? ""), isPresented: Binding { dropping != nil } set: { if !$0 { dropping = nil } }, titleVisibility: .visible, presenting: dropping) { t in Button(T.commonDelete, role: .destructive) { Task { await drop(t) } } } message: { _ in Text(T.imageTagDeleteText) }
        .task { await load(); await loadTags() }
    }

    private func row(_ tag: ImageTag) -> some View {
        let more = details[tag.name]
        return HStack(spacing: 8) {
            NamedRow(tag.name, [more?.totalSize.map(bytes), more?.createdAt.map { Ago.words($0) }, more?.digest.map { String($0.replacing("sha256:", with: "").prefix(12)) }].compactMap(\.self).joined(separator: " · ")) { IconView(.tag, size: 22).foregroundStyle(.secondary) }
            CopyButton("docker pull \(tag.location)", label: T.imageCopyPull)
        }
        .contextMenu {
            Button { UIPasteboard.general.string = "docker pull \(tag.location)"; Haptics.tap() } label: { Label(T.imageCopyPull, .terminal) }
            if let digest = more?.digest { Button { UIPasteboard.general.string = digest; Haptics.tap() } label: { Label(T.imageCopyDigest, .hash) } }
            if session.canWrite { Button(role: .destructive) { dropping = tag } label: { Label(T.commonDelete, .trash) } }
        }
        .swipeActions { if session.canWrite { Button { dropping = tag } label: { Label(T.commonDelete, .trash) }.tint(Theme.bad) } }
        .task(id: tag.name) { if details[tag.name] == nil, let found = try? await session.gitlab.get(Calls.tag(project, images: id, tag.name)) { details[tag.name] = found } }
    }

    private func load() async { let id = id; await image.load("image \(id)", session) { try await $0.get(Calls.repository(id)) } }
    private func loadTags() async { let (project, id) = (project, id); await tags.load("image tags \(id)", session) { try await Slice($0.page(Calls.tags(project, images: id), Int($1 ?? "1") ?? 1)) } }

    private func drop(_ tag: ImageTag) async {
        guard await work.act(nil, { try await session.gitlab.run(Calls.delete(project, images: id, tag: tag.name)) }) else { return }
        withAnimation { tags.items.removeAll { $0.name == tag.name } }
        session.changes += 1
    }
    private func delete() async {
        guard await work.act(T.imageDeleted, { try await session.gitlab.run(Calls.delete(project, images: id)) }) else { return }
        dismiss()
        session.changes += 1
    }
}
