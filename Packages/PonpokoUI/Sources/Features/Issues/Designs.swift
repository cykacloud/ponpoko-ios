import Design
import GitLabAPI
import Kit
import Markup
import PhotosUI
import Rounds
import SwiftUI
import Texts
import UniformTypeIdentifiers

/// How an issue's designs come and go. The issue's page and its menu share one.
@Observable
final class Easel {
    struct Shown: Identifiable { var id: String }
    let project: ProjectID
    let iid: Int
    private(set) var path = ""
    let shelf = Loaded<DesignShelf?>()
    var shown: Shown?
    var picksPhotos = false
    var picksFiles = false
    private(set) var sending = false

    init(_ project: ProjectID, _ iid: Int) { self.project = project; self.iid = iid }

    var designs: [Design] { shelf.value??.designs ?? [] }
    var mayAdd: Bool { shelf.value??.mayAdd == true }

    func load(_ session: Session) async {
        guard let path = try? await session.path(of: project) else { return }
        self.path = path
        await shelf.load("designs \(project.raw)#\(iid)", session) { [iid] in try await $0.designs(path, issue: iid) }
    }

    /// Photos have no names of their own, and a name that is on the shelf would put them over what is there.
    func add(_ items: [PhotosPickerItem], _ session: Session, _ work: Workspace) async {
        let stamp = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)).replacing(":", with: "-")
        await add(Array(items.enumerated()), session, work) { n, item in
            guard let data = try await item.loadTransferable(type: Data.self) else { throw Failure.notFound }
            let png = item.supportedContentTypes.first == .png
            guard let picture = Shrink.picture(data, side: 4096, png: png) else { throw Failure.notFound }
            return (picture, "\(stamp)-\(n + 1).\(png ? "png" : "jpg")", png ? "image/png" : "image/jpeg")
        }
    }
    func add(_ files: [URL], _ session: Session, _ work: Workspace) async {
        await add(files, session, work) { url in
            let open = url.startAccessingSecurityScopedResource()
            defer { if open { url.stopAccessingSecurityScopedResource() } }
            return try (Data(contentsOf: url), url.lastPathComponent, UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "image/png")
        }
    }
    private func add<I>(_ items: [I], _ session: Session, _ work: Workspace, _ read: (I) async throws -> (Data, String, String)) async {
        sending = true
        defer { sending = false }
        for item in items {
            await work.act(nil) {
                let (data, name, type) = try await read(item)
                try await session.gitlab.add(design: data, name: name, type: type, project: path, issue: iid)
            }
        }
        await load(session)
    }
}

/// The two places a design can come from.
struct AddDesignButtons: View {
    var easel: Easel
    var body: some View {
        Button { easel.picksPhotos = true } label: { Label(T.talkAttachPhoto, .photo) }
        Button { easel.picksFiles = true } label: { Label(T.talkAttachFile, .file) }
    }
}

/// The designs of an issue in a row.
struct DesignsPart: View {
    @Environment(Session.self) private var session
    var easel: Easel

    var body: some View {
        if !easel.designs.isEmpty || easel.sending {
            Part(T.designTitle) {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(easel.designs) { design in Button { if drawn { easel.shown = .init(id: design.id) } else { UIApplication.shared.open(page(design)) } } label: { Thumb(design: design) }.buttonStyle(.plain) }
                        if easel.mayAdd, session.canWrite {
                            Menu { AddDesignButtons(easel: easel) } label: {
                                SwiftUI.Group { if easel.sending { ProgressView() } else { Image(icon: .plus).font(.title2).foregroundStyle(Theme.accent) } }
                                    .frame(width: 88, height: 160).background(Theme.text.opacity(0.05), in: .rect(cornerRadius: 12, style: .continuous))
                            }
                            .disabled(easel.sending).accessibilityLabel(T.designAdd)
                        }
                    }
                    .padding(16)
                }
                .listRowInsets(.init())
                if !drawn { Text(T.designElsewhere).font(.footnote).foregroundStyle(.secondary) }
            }
        }
    }

    private var drawn: Bool { session.server.has(.designs) }
    private func page(_ design: Design) -> URL { session.instance.page(ProjectID(path: easel.path)).appending(path: "-/issues/\(easel.iid)/designs/\(design.filename)") }
}

private struct Thumb: View {
    @Environment(Session.self) private var session
    @Environment(\.colorScheme) private var scheme
    var design: Design
    @State private var image: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SwiftUI.Group {
                if let image { Image(uiImage: image).resizable().scaledToFill().frame(width: min(256, max(76, 160 * image.size.width / max(image.size.height, 1))), height: 160) } else { Rectangle().fill(Theme.text.opacity(0.05)).frame(width: 120, height: 160).overlay { if !session.server.has(.designs) { Image(icon: .photo).font(.title2).foregroundStyle(.secondary) } } }
            }
            .clipShape(.rect(cornerRadius: 12, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.text.opacity(0.1), lineWidth: 0.5) }
            .overlay(alignment: .topTrailing) {
                if design.notesCount > 0 { Text(String(design.notesCount)).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(.white).padding(.horizontal, 8).frame(minWidth: 24, minHeight: 24).background(Theme.accent.deep, in: .capsule).padding(8) }
            }
            Text(design.filename).font(.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).frame(maxWidth: image.map { min(256, max(76, 160 * $0.size.width / max($0.size.height, 1))) } ?? 120, alignment: .leading)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore).accessibilityLabel(design.filename).accessibilityValue(design.notesCount > 0 ? T.designRemarks(count: design.notesCount) : "").accessibilityAddTraits(.isButton)
        .task(id: design.image) { if session.server.has(.designs), let url = session.instance.resolve(design.image) { image = await Pictures.shared.picture(url, side: 256, dark: scheme == .dark, gitlab: session.gitlab) } }
    }
}

/// A design from edge to edge, with what people say about its places standing on them.
struct DesignScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.horizontalSizeClass) private var width
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var easel: Easel
    @State var id: String
    @State private var image: UIImage?
    @State private var failed = false
    @State private var remarks = Loaded<[Remark]>()
    @State private var placing = false
    @State private var place: Place?
    @State private var chosen: String?
    @State private var lists = false
    @State private var showsDone = false
    @State private var deleting = false
    private struct Place: Identifiable { var spot: Remark.Spot; var id: String { "\(spot.x) \(spot.y)" } }

    private var at: Int { easel.designs.firstIndex { $0.id == id } ?? 0 }
    private var design: Design? { easel.designs.first { $0.id == id } }
    private var all: [(Int, Remark)] { (remarks.value ?? []).enumerated().filter { showsDone || !$1.resolved }.map { ($0 + 1, $1) } }
    private var wide: Bool { width == .regular }

    var body: some View {
        NavigationStack {
            HStack(spacing: 0) {
                picture.safeAreaBar(edge: .bottom) { bar }
                if wide { Divider().ignoresSafeArea(); list.frame(width: 360) }
            }
            .background(Theme.bg)
            .navigationTitle(design?.filename ?? "").navigationBarTitleDisplayMode(.inline)
            .navigationSubtitle(easel.designs.count > 1 ? T.designOf(all: String(easel.designs.count), n: String(at + 1)) : "")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                if easel.designs.count > 1 {
                    ToolbarItemGroup {
                        Button { step(-1) } label: { Image(icon: .chevronLeft) }.disabled(at == 0).accessibilityLabel(T.designBefore)
                        Button { step(1) } label: { Image(icon: .chevronRight) }.disabled(at == easel.designs.count - 1).accessibilityLabel(T.designNext)
                    }
                    ToolbarSpacer(.fixed)
                }
                ToolbarItem { menu }
            }
        }
        .task(id: id) { await open() }
        .sheet(item: $place) { place in
            Composer(T.designComment, key: "design \(id)", place: Whereabouts(project: easel.path)) { text in
                guard let design, let image else { return false }
                let size = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
                return await change { try await session.gitlab.remark(text, on: design, at: place.spot, of: size) }
            }
        }
        .sheet(isPresented: $lists) { NavigationStack { list.screen(T.designTalk).toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } } }.presentationDetents([.medium, .large]) }
        .confirmationDialog(T.designDeleteAsk, isPresented: $deleting, titleVisibility: .visible) { Button(T.commonDelete, role: .destructive) { Task { await delete() } } }
    }

    private func step(_ by: Int) { guard easel.designs.indices.contains(at + by) else { return }; id = easel.designs[at + by].id }

    @ViewBuilder private var picture: some View {
        if let image {
            ZoomView(image, whole: true, touched: placing ? { point in placing = false; Haptics.tap(); place = Place(spot: .init(x: point.x, y: point.y)) } : nil) { size in
                ZStack(alignment: .topLeading) {
                    ForEach(all, id: \.1.id) { n, remark in
                        if let spot = remark.spot {
                            Button { chosen = remark.id; if !wide { lists = true } } label: { Pin(text: String(n), done: remark.resolved, chosen: chosen == remark.id) }
                                .buttonStyle(.plain).accessibilityLabel(T.designRemark(n: String(n))).accessibilityValue(remark.words.first?.body ?? "")
                                .position(x: spot.x * size.width, y: spot.y * size.height)
                        }
                    }
                    if let spot = place?.spot { Pin(text: "+", done: false, chosen: true).position(x: spot.x * size.width, y: spot.y * size.height) }
                }
            }
            .accessibilityLabel(design?.filename ?? "")
        } else if failed { Trouble(.notFound, retry: open).frame(maxWidth: .infinity, maxHeight: .infinity) } else { ProgressView().controlSize(.large).frame(maxWidth: .infinity, maxHeight: .infinity) }
    }

    @ViewBuilder private var bar: some View {
        if image != nil {
            HStack(spacing: 8) {
                if placing {
                    Text(T.designPlace).font(.subheadline.weight(.medium)).padding(.horizontal, 20).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).glassEffect(.regular.tint(Theme.accent.opacity(0.25)), in: .capsule)
                    Button { placing = false } label: { Text(T.commonCancel) }.buttonStyle(.glass).controlSize(.large)
                } else {
                    if session.canWrite { Button { withAnimation(.snappy) { placing = true } } label: { Label(T.designComment, .mapPin) }.buttonStyle(.glass).controlSize(.large) }
                    if !wide, !all.isEmpty { Button { chosen = nil; lists = true } label: { Label(String(all.count), .message) }.buttonStyle(.glass).controlSize(.large).accessibilityLabel(T.designRemarks(count: all.count)) }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
    }

    private func row(_ n: Int, _ remark: Remark) -> some View {
        RemarkRow(n: n, remark: remark, project: easel.path) { text in
            guard let design else { return false }
            return await change { try await session.gitlab.answer(text, to: remark, on: design) }
        } resolve: {
            await change { try await session.gitlab.resolve(remark, !remark.resolved) }
        } delete: { word in
            await change { try await session.gitlab.delete(word) }
        }
    }

    private var list: some View {
        ScrollViewReader { page in
            Grouped {
                if let failure = remarks.failure, remarks.value == nil { Trouble(failure, retry: load) }
                ForEach(all, id: \.1.id) { n, remark in
                    Section { row(n, remark) }.id(remark.id)
                }
                if remarks.value != nil, all.isEmpty { Blank(.message, T.designQuiet, session.canWrite ? T.designQuietAbout : nil) }
            }
            .onChange(of: chosen) { if let chosen { withAnimation { page.scrollTo(chosen, anchor: .top) } } }
            .task { if let chosen { try? await Task.sleep(for: .milliseconds(50)); page.scrollTo(chosen, anchor: .top) } }
        }
    }

    private var menu: some View {
        Menu {
            if let image, let design { ShareLink(item: Image(uiImage: image), preview: SharePreview(design.filename, image: Image(uiImage: image))) }
            if remarks.value?.contains(where: \.resolved) == true { Toggle(isOn: $showsDone.animation(.snappy)) { Label(T.designDone, .circleCheck) } }
            if easel.shelf.value??.mayRemove == true, session.canWrite { Divider(); Button(role: .destructive) { deleting = true } label: { Label(T.commonDelete, .trash) } }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    // MARK: asking the server

    private func open() async {
        guard let design, let url = session.instance.resolve(design.image) else { failed = true; return }
        (image, failed, remarks, placing, chosen) = (Pictures.shared.ready(url, dark: scheme == .dark), false, Loaded(), false, nil)
        async let talk: Void = load()
        let found = await Pictures.shared.picture(url, side: 1400, dark: scheme == .dark, asked: true, gitlab: session.gitlab)
        if let found { image = found } else if image == nil { failed = true }
        await talk
    }
    private func load() async {
        guard let design else { return }
        await remarks.load("remarks \(design.id)", session) { [path = easel.path, iid = easel.iid] in try await $0.remarks(on: design, project: path, issue: iid) }
    }
    @discardableResult private func change(_ what: () async throws -> Void) async -> Bool {
        let ok = await work.act(nil, what)
        if ok { await load(); await easel.load(session) }
        return ok
    }
    private func delete() async {
        guard let design, await work.act(T.designDeleted, { try await session.gitlab.delete(design, project: easel.path, issue: easel.iid) }) else { return }
        dismiss()
        await easel.load(session)
    }
}

private struct Pin: View {
    var text: String
    var done: Bool
    var chosen: Bool
    var body: some View {
        Text(text).font(.footnote.weight(.bold)).monospacedDigit().foregroundStyle(.white)
            .frame(minWidth: 28, minHeight: 28)
            .background(done ? Color(.systemGray) : Theme.accent.deep, in: .circle)
            .overlay { Circle().strokeBorder(.white, lineWidth: 2) }
            .shadow(color: .black.opacity(0.3), radius: 4, y: 1)
            .scaleEffect(chosen ? 1.25 : 1)
            .frame(width: 44, height: 44).contentShape(.circle)
            .animation(.snappy, value: chosen)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// What was said about one place, and what can be answered.
private struct RemarkRow: View {
    @Environment(Session.self) private var session
    var n: Int
    var remark: Remark
    var project: String
    var answer: (String) async -> Bool
    var resolve: () async -> Void
    var delete: (Remark.Word) async -> Void
    @State private var replying = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(remark.words) { word in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Avatar(word.author?.name ?? "?", word.author?.avatarUrl, size: 28)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(word.author?.name ?? "").font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text(Ago.words(word.createdAt)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        if word.id == remark.words.first?.id {
                            Text(String(n)).font(.footnote.weight(.bold)).monospacedDigit().foregroundStyle(.white).frame(minWidth: 24, minHeight: 24).background(remark.resolved ? Color(.systemGray) : Theme.accent.deep, in: .circle).accessibilityHidden(true)
                        }
                    }
                    ProseView(word.body, in: Whereabouts(project: project))
                }
                .contextMenu {
                    Button { UIPasteboard.general.string = word.body } label: { Label(T.commonCopy, .copy) }
                    if word.mine, session.canWrite { Button(role: .destructive) { Task { await delete(word) } } label: { Label(T.commonDelete, .trash) } }
                }
            }
            if session.canWrite {
                Flow(spacing: 8) {
                    Button { replying = true } label: { Label(T.talkReply, .arrowBackUp) }.softButton(.small)
                    Button { Task { await resolve() } } label: { Label(remark.resolved ? T.talkReopen : T.talkResolve, remark.resolved ? .history : .check) }.softButton(.small)
                }
            }
        }
        .padding(.vertical, 4)
        .sheet(isPresented: $replying) { Composer(T.talkReply, key: "answer \(remark.id)", place: Whereabouts(project: project), send: answer) }
    }
}

extension View {
    /// What an issue's page needs to have designs: the pickers, and the screen a design opens in.
    func designs(_ easel: Easel, _ session: Session, _ work: Workspace) -> some View { modifier(Easels(easel: easel, session: session, work: work)) }
}

private struct Easels: ViewModifier {
    @Bindable var easel: Easel
    var session: Session
    var work: Workspace
    @State private var photos: [PhotosPickerItem] = []

    func body(content: Content) -> some View {
        content
            .photosPicker(isPresented: $easel.picksPhotos, selection: $photos, maxSelectionCount: 10, matching: .images)
            .onChange(of: photos) { let chosen = photos; if !chosen.isEmpty { photos = []; Task { await easel.add(chosen, session, work) } } }
            .fileImporter(isPresented: $easel.picksFiles, allowedContentTypes: [.image], allowsMultipleSelection: true) { if case let .success(urls) = $0 { Task { await easel.add(urls, session, work) } } }
            .fullScreenCover(item: $easel.shown) { DesignScreen(easel: easel, id: $0.id) }
    }
}
