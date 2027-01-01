import Design
import Editor
import GitLabAPI
import Kit
import Markup
import QuickLook
import SwiftUI
import Texts
import Vault

/// One file: code in the editor, Markdown as a page, a picture as a picture. Editing happens right here, and what is
/// written goes into the branch's changes by itself.
public struct FileScreen: View {
    nonisolated struct Whole: Codable, Sendable { var file: RepositoryFile; var project: String; var ref: String; var away = false }
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(Router.self) private var router
    var project: ProjectID
    var place: Place
    @State private var whole = Loaded<Whole>()
    @State private var source: Source?
    @State private var raw = false
    @State private var preview: URL?
    @State private var asksLine = false
    @State private var asksRevert = false
    @State private var number = ""
    @State private var showsChanges = false
    @State private var checks = false
    @State private var travels = false
    @State private var spots = Spots()
    @State private var headings: [Prose.Heading] = []

    public init(_ project: ProjectID, ref: String, path: String, line: Int?) { place = .file(project, ref: ref, path: path, line: line); self.project = project }

    private var asked: (ref: String, path: String, line: Int?) { if case let .file(_, ref, path, line) = place { (ref, path, line) } else { ("", "", nil) } }
    private var name: String { asked.path.split(separator: "/").last.map(String.init) ?? asked.path }
    private var change: FileChange? { whole.value.flatMap { session.desk.set($0.project, $0.ref)[$0.file.filePath] } }
    private var editing: Bool { source?.isEditable == true }
    private var original: String? { whole.value?.file.data.flatMap { $0.prefix(8000).contains(0) ? nil : String(data: $0, encoding: .utf8) } }
    private var text: String? { change?.after ?? original }
    private var show: FileKind.Show? { FileKind.show(name) }
    /// Both a text and something to look at: the menu turns from one to the other.
    private var hasTwoSides: Bool { switch show { case .drawing, .sheet, .notebook, .prose: text != nil; default: false } }
    private var showsPage: Bool { hasTwoSides && !raw && !editing && asked.line == nil }
    /// A commit's own number instead of a branch: nothing can be written there.
    private var fixed: Bool { (whole.value?.ref ?? asked.ref).wholeMatch(of: /[0-9a-f]{40}/) != nil }

    public var body: some View {
        Showing(whole, retry: load) { whole in content(whole) }
            .screen(name)
            .visited(whole.value.map { .file(ProjectID(path: $0.project), ref: $0.ref, path: $0.file.filePath, line: nil) } ?? place, whole.value == nil ? nil : name)
            .navigationSubtitle(change == nil ? whole.value?.ref ?? "" : T.fileEdited)
            .navigationBarBackButtonHidden(editing && source?.isTyping == true)
            .toolbar { bar }
            .quickLookPreview($preview)
            .sheet(isPresented: $showsChanges) { if let whole = whole.value { ChangesSheet(session.desk.set(whole.project, whole.ref)) } }
            .sheet(isPresented: $checks) { ConfigCheck(project: project, branch: whole.value?.ref ?? asked.ref, text: source?.text ?? text ?? "") { source?.go(to: $0) } }
            .navigationDestination(isPresented: $travels) { if let whole = whole.value { TimeMachine(project: project, ref: whole.ref, path: whole.file.filePath, restore: session.canWrite && !fixed ? { bring(back: $0) } : nil) } }
            .alert(T.editorLine, isPresented: $asksLine) {
                TextField("1", text: $number).keyboardType(.numberPad)
                Button(T.commonCancel, role: .cancel) {}
                Button(T.editorGo) { if let n = Int(number) { source?.go(to: n) } }
            }
            .confirmationDialog(T.fileRevertAsk, isPresented: $asksRevert, titleVisibility: .visible) { Button(T.fileRevert, role: .destructive, action: revert) }
            .task(id: session.changes) { await load() }
            .onDisappear { source?.say() }
    }

    @ViewBuilder private func content(_ whole: Whole) -> some View {
        let here = Whereabouts(project: project.raw, ref: whole.ref, folder: whole.file.filePath.split(separator: "/").dropLast().joined(separator: "/"))
        if show == .picture, let data = whole.file.data, let image = UIImage(data: data) {
            PictureFile(image: image, data: data)
        } else if show == .paper, let data = whole.file.data, !data.isEmpty {
            PaperFile(data: data).ignoresSafeArea(edges: .bottom)
        } else if show == .film || show == .sound, let url = here.picture("/" + whole.file.filePath, on: session.instance) {
            ScrollView { Clip(name: name, at: url, sound: show == .sound).padding(20).page() }.background { Backdrop() }
        } else if let text, showsPage {
            switch show {
            case .drawing: DrawingFile(text: text)
            case .sheet: SheetFile(text: text, tabs: name.lowercased().hasSuffix(".tsv"))
            case .notebook: NotebookFile(text: text, place: here)
            default: ScrollView { ProseView(text, in: here, spots: spots) { headings = $0 }.padding(20).page() }.background(Color(uiColor: .systemBackground))
            }
        } else if text != nil {
            if let source, source.grammar.colours || editing {
                SourceView(source)
                    .underBar()
                    .overlay { if !source.ready { ProgressView().controlSize(.large) } }
                    .safeAreaInset(edge: .bottom, spacing: 0) { if editing, source.isTyping { KeyRow(source).transition(.move(edge: .bottom).combined(with: .opacity)) } }
                    .animation(.snappy, value: source.isTyping)
                    .onChange(of: look) { source.dress() }
            } else { CodeFileView(text ?? "", path: whole.file.filePath, line: asked.line) }
        } else {
            ScrollView {
                Blank(.file, T.fileBinary, whole.file.size.formatted(.byteCount(style: .file).locale(T.locale))) { Button(T.fileOpen) { open(whole) }.softButton() }.padding(.top, 80)
            }
            .background { Backdrop() }
        }
    }

    private var look: [String] { let l = Look.shared; return [l.code.key, "\(l.invisibles) \(l.numbers)", l.codeFace.rawValue, "\(l.codeSize)", "\(l.codeWraps)", l.accent.id] }

    // MARK: the bar

    @ToolbarContentBuilder private var bar: some ToolbarContent {
        if let source, editing {
            ToolbarItemGroup {
                Button { source.undo() } label: { Image(icon: .undo) }.disabled(!source.canUndo).accessibilityLabel(T.editorUndo)
                Button { source.redo() } label: { Image(icon: .redo) }.disabled(!source.canRedo).accessibilityLabel(T.editorRedo)
            }
            ToolbarSpacer(.fixed)
            ToolbarItem { more }
            ToolbarSpacer(.fixed)
            ToolbarItem { Button(role: .confirm, action: finish) { Image(icon: .check) }.tint(Theme.accent).accessibilityLabel(T.commonDone) }
        } else {
            if text != nil, session.canWrite, !fixed { ToolbarItem { Button(T.commonEdit, action: edit) } }
            ToolbarSpacer(.fixed)
            if showsPage, headings.count > 2 {
                ToolbarItem { ContentsMenu(headings, spots) }
            }
            ToolbarItem { more }
        }
    }

    private var more: some View {
        Menu {
            if let whole = whole.value {
                // the first one: with the keyboard up a long menu shows only its beginning
                if name.hasSuffix(".gitlab-ci.yml"), text != nil {
                    Button { source?.say(); checks = true } label: { Label(T.configTitle, .circleCheck) }
                    Divider()
                }
                if let source, !showsPage {
                    if editing { EditorCommands(source); Divider() }
                    if source.grammar.colours || editing {
                        Button { source.find() } label: { Label(T.editorFind, .search) }.keyboardShortcut("f")
                        if editing { Button { source.find(replacing: true) } label: { Label(T.editorReplace, .replace) }.keyboardShortcut("f", modifiers: [.command, .option]) }
                        Button { number = ""; asksLine = true } label: { Label(T.editorLine, .goto) }.keyboardShortcut("l")
                    }
                    if source.folds, source.grammar.colours || editing {
                        ControlGroup {
                            Button { source.foldAll() } label: { Label(T.editorFoldAll, .fold) }.keyboardShortcut(.leftArrow, modifiers: [.command, .option, .shift])
                            Button { source.unfoldAll() } label: { Label(T.editorUnfoldAll, .unfold) }.keyboardShortcut(.rightArrow, modifiers: [.command, .option, .shift])
                        }
                    }
                }
                if hasTwoSides, !editing { Button { raw.toggle() } label: { Label(raw ? T.filePage : T.fileSource, raw ? .eye : .code) } }
                if text != nil, !showsPage { Toggle(isOn: Bindable(work).preferences.codeWraps) { Label(T.fileWrap, .wrap) } }
                Divider()
                if !editing {
                    if let text { Button { UIPasteboard.general.string = text; Haptics.tap() } label: { Label(T.fileCopy, .copy) } }
                    if let data = text.map({ Data($0.utf8) }) ?? whole.file.data { ShareLink(item: SharedFile(name: whole.file.fileName, data: data), preview: SharePreview(whole.file.fileName)) { Label(T.fileShare, .share) } }
                    if change?.kind != .added {
                        Button { router.open(.commits(project, ref: whole.ref + "/" + whole.file.filePath)) } label: { Label(T.fileHistory, .history) }
                        if original != nil { Button { travels = true } label: { Label(T.machineTitle, .clockBack) } }
                        if original != nil { Button { router.open(.blame(project, ref: whole.ref, path: whole.file.filePath)) } label: { Label(T.fileBlame, .blame) } }
                        if Int(project.raw) == nil { Button { UIApplication.shared.open(session.instance.page(project, "-/blob/\(whole.ref)/\(whole.file.filePath)")) } label: { Label(T.commonBrowser, .externalLink) } }
                    }
                }
                if change != nil {
                    Divider()
                    Button { source?.say(); showsChanges = true } label: { Label(T.changesTitle, .fileDiff) }
                    Button(role: .destructive) { asksRevert = true } label: { Label(T.fileRevert, .undo) }
                }
            }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    // MARK: writing

    private func edit() {
        guard let whole = whole.value else { return }
        Task {
            // a tag looks like a branch in an address
            if !whole.away, change == nil, let failure = await missing(whole.ref) { if failure == .notFound { work.notice = Notice(T.fileNotBranch, .tag, .plain) } else if failure != .offline { work.notice = Notice(failure.words, .alertTriangle, .bad) }; if failure != .offline { return } }
            if source == nil { build() }
            withAnimation(.snappy) { source?.write() }
        }
    }
    private func missing(_ ref: String) async -> Failure? { do { _ = try await session.gitlab.get(Calls.branch(project, ref)); return nil } catch { return error as? Failure } }

    private func finish() {
        source?.say()
        withAnimation(.snappy) { source?.isEditable = false }
        Haptics.tap()
    }

    private func revert() {
        guard let whole = whole.value, let change else { return }
        let new = change.was == nil
        session.desk.change(whole.project, whole.ref) { $0.drop(change) }
        source = nil
        if new { router.back() } else { build() }
    }

    /// An old version's text becomes a change of the branch, to be committed or dropped like any other.
    private func bring(back text: String) {
        guard let whole = whole.value else { return }
        let seen = whole.file.lastCommitId, original = original ?? ""
        session.desk.change(whole.project, whole.ref) { $0.write(text, to: whole.file.filePath, before: original, seen: seen.isEmpty ? nil : seen) }
        travels = false
        source = nil
        build()
        work.notice = Notice(T.machineRestored, .check, .good)
    }

    private func build() {
        guard let whole = whole.value, let text else { return }
        let new = Source(text, path: whole.file.filePath, line: asked.line)
        let (project, ref, file, before, seen, desk) = (whole.project, whole.ref, whole.file.filePath, original ?? "", whole.file.lastCommitId, session.desk)
        new.changed = { text in
            let known = desk.set(project, ref)[file]
            // a file that is only here is written over; one from the server is compared with what it was
            guard known?.after != text, known != nil || text != before else { return }
            desk.change(project, ref) { if known?.was == nil, known != nil { $0.create(file, text: text) } else { $0.write(text, to: file, before: before, seen: seen.isEmpty ? nil : seen) } }
        }
        source = new
    }

    private func open(_ whole: Whole) {
        guard let data = whole.file.data else { return }
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), file = folder.appending(path: whole.file.fileName)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if (try? data.write(to: file, options: .completeFileProtection)) != nil { preview = file }
    }

    // MARK: loading

    private func load() async {
        guard source?.isEditable != true else { return }
        let (project, place, session) = (project, place, session), (ref, path, _) = asked
        await whole.load("file \(project.raw) \(ref) \(path)", session) { gitlab in
            let name = (try? await session.path(of: project)) ?? project.raw
            let change = session.desk.set(name, ref)[path]
            // a film is fetched when it is started, and never as a text inside JSON
            if FileKind.show(path) == .film || FileKind.show(path) == .sound, change == nil { return Whole(file: RepositoryFile(path: path, data: Data([0]), ref: ref), project: name, ref: ref) }
            if let change, change.was == nil { return Whole(file: RepositoryFile(path: path, data: Data((change.after ?? "").utf8), ref: ref), project: name, ref: ref) }
            do {
                do {
                    var file = try await gitlab.get(Calls.file(project, change?.was ?? path, ref: ref))
                    file.filePath = path
                    return Whole(file: file, project: name, ref: ref)
                } catch Failure.notFound {
                    for case let .file(_, ref, path, _) in place.otherReadings {
                        if let file = try? await gitlab.get(Calls.file(project, path, ref: ref)) { return Whole(file: file, project: name, ref: ref) }
                    }
                    throw Failure.notFound
                }
            } catch Failure.offline {
                guard let (copy, archive) = session.offline.archive(name, ref: ref), let data = archive.read(change?.was ?? path) else { throw Failure.offline }
                return Whole(file: RepositoryFile(path: path, data: data, ref: copy.ref), project: name, ref: ref, away: true)
            }
        }
        guard whole.value != nil, text != nil else { return }
        if source == nil || source?.text != text { build() }
        // a file just made is there to be written
        if change?.kind == .added, change?.after == "" { source?.write() }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-edit") { edit() }
        if UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["sheet"] as? String == "machine" { travels = true }
        #endif
    }
}

nonisolated struct SharedFile: Transferable {
    var name: String
    var data: Data
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .data) { $0.data }.suggestedFileName { $0.name }
    }
}

/// A picture as in Photos: two fingers and a double tap.
struct ZoomPicture: UIViewRepresentable {
    var image: UIImage

    final class Holder: UIScrollView, UIScrollViewDelegate {
        let picture = UIImageView()
        override func layoutSubviews() {
            super.layoutSubviews()
            guard let size = picture.image?.size, size.width > 0, bounds.width > 0 else { return }
            if picture.bounds.size != size { picture.frame = CGRect(origin: .zero, size: size); contentSize = size }
            let room = bounds.inset(by: safeAreaInsets).size
            let fit = min(room.width / size.width, room.height / size.height, 1)
            if minimumZoomScale != fit { let first = minimumZoomScale == 1 && zoomScale == 1; minimumZoomScale = fit; maximumZoomScale = max(8, fit * 8); if first { zoomScale = fit } }
            let x = max(0, (room.width - contentSize.width) / 2), y = max(0, (room.height - contentSize.height) / 2)
            contentInset = UIEdgeInsets(top: y, left: x, bottom: y, right: x)
        }
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { picture }
        func scrollViewDidZoom(_ scrollView: UIScrollView) { setNeedsLayout() }
        @objc func twice(_ tap: UITapGestureRecognizer) {
            if zoomScale > minimumZoomScale * 1.01 { setZoomScale(minimumZoomScale, animated: true) } else {
                let p = tap.location(in: picture), w = bounds.width / (minimumZoomScale * 3), h = bounds.height / (minimumZoomScale * 3)
                zoom(to: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), animated: true)
            }
        }
    }

    func makeUIView(context: Context) -> Holder {
        let v = Holder()
        v.delegate = v
        v.picture.image = image
        v.picture.isAccessibilityElement = true
        v.picture.accessibilityTraits = .image
        v.addSubview(v.picture)
        v.showsHorizontalScrollIndicator = false
        v.showsVerticalScrollIndicator = false
        let tap = UITapGestureRecognizer(target: v, action: #selector(Holder.twice))
        tap.numberOfTapsRequired = 2
        v.addGestureRecognizer(tap)
        return v
    }
    func updateUIView(_ v: Holder, context: Context) { v.picture.image = image }
}
