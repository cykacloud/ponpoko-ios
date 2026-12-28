import Design
import GitLabAPI
import PhotosUI
import Rounds
import SwiftUI
import Texts
import UniformTypeIdentifiers

/// Markdown being written: buttons over the keyboard, and a look at the result.
public struct Scribe<Foot: View>: View {
    @Binding var text: String
    var preview: Bool
    var place: Whereabouts
    var focuses: Bool
    /// The talk it is written for: it knows who is in it, and commands are of what is talked about.
    var talk: Talk?
    var foot: Foot
    @State private var pen = Pen()
    @State private var hinter = Hinter()
    @State private var looked = false
    @State private var photos: [PhotosPickerItem] = []
    @State private var picksPhotos = false
    @State private var picksFiles = false
    @State private var sending = false
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work

    /// `foot` stands over the buttons.
    public init(_ text: Binding<String>, preview: Bool, place: Whereabouts, focuses: Bool = true, talk: Talk? = nil, @ViewBuilder foot: () -> Foot = { EmptyView() }) {
        _text = text
        self.preview = preview
        self.place = place
        self.focuses = focuses
        self.talk = talk
        self.foot = foot()
    }

    public var body: some View {
        SwiftUI.Group {
            if preview {
                ScrollView { ProseView(text, in: place).padding(20).page() }
            } else {
                Paper(text: $text, pen: pen, focuses: focuses || looked, label: T.talkPlaceholder)
                    .overlay(alignment: .topLeading) { if text.isEmpty { Text(T.talkPlaceholder).font(.body).foregroundStyle(Theme.text3).padding(.horizontal, 16).padding(.top, 8).allowsHitTesting(false).accessibilityHidden(true) } }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.bg)
        .safeAreaBar(edge: .bottom) {
            VStack(spacing: 12) {
                let hints = !preview && !hinter.hints.isEmpty
                // limited from outside, so that the height of a row is measured with the same letters
                if hints { HintList(hinter: hinter, take: take).dynamicTypeSize(...DynamicTypeSize.accessibility1) } else { foot }
                if !preview, pen.writes || focuses { tools }
            }
            .padding(.bottom, 8)
        }
        .task {
            pen.view.steers = steer
            await hinter.learn(talk, session)
            pen.actions = hinter.actions
        }
        .task(id: pen.begun) { await hinter.look(for: pen.begun, in: place, talk, session) }
        .onChange(of: preview) { looked = true }
        .photosPicker(isPresented: $picksPhotos, selection: $photos, maxSelectionCount: 10, matching: .any(of: [.images, .videos]))
        .onChange(of: photos) { let chosen = photos; if !chosen.isEmpty { photos = []; Task { await attach(chosen) } } }
        .fileImporter(isPresented: $picksFiles, allowedContentTypes: [.item], allowsMultipleSelection: true) { if case let .success(urls) = $0 { Task { await attach(urls) } } }
    }

    private func take(_ hint: Hint) {
        guard let begun = pen.begun else { return }
        Haptics.tap()
        pen.finish(begun, hint.text)
    }

    private func steer(_ key: UIKeyboardHIDUsage) -> Bool {
        guard !hinter.hints.isEmpty else { return false }
        switch key {
        case .keyboardDownArrow: hinter.step(1)
        case .keyboardUpArrow: hinter.step(-1)
        case .keyboardTab: take(hinter.hints[hinter.picked ?? 0])
        case .keyboardReturnOrEnter:
            guard let n = hinter.picked else { return false }
            take(hinter.hints[n])
        default: return false
        }
        return true
    }

    private var tools: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                tool("**B**", T.talkBold) { pen.wrap("**") }
                tool("*I*", T.talkItalic) { pen.wrap("*") }
                icon(.code, T.commonCode) { pen.wrap("`") }
                icon(.link, T.talkLink) { pen.wrap("[", "](https://)") }
                // a file belongs to a project: a text of a group has nowhere to keep it
                if place.project != nil {
                    Menu {
                        Button { picksPhotos = true } label: { Label(T.talkAttachPhoto, .photo) }
                        Button { picksFiles = true } label: { Label(T.talkAttachFile, .file) }
                    } label: { SwiftUI.Group { if sending { ProgressView() } else { IconView(.photo, size: 19) } }.reach() }
                        .buttonStyle(.plain).disabled(sending).accessibilityLabel(T.talkAttach)
                }
                icon(.list, T.talkList) { pen.prefix("- ") }
                icon(.checkbox, T.commonTask) { pen.prefix("- [ ] ") }
                icon(.message2, T.talkQuote) { pen.prefix("> ") }
                icon(.at, T.talkMention) { pen.wrap("@", "") }
                icon(.wand, T.talkSuggestion) { pen.wrap("```suggestion:-0+0\n", "\n```") }
            }
            .padding(.horizontal, 6)
        }
        // the signs stay as large as a finger, and a long press shows each in full
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 16)
    }
    private func tool(_ label: LocalizedStringKey, _ name: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Text(label).font(.body).reach() }.buttonStyle(.plain).accessibilityLabel(name).accessibilityShowsLargeContentViewer { Text(name) }
    }
    private func icon(_ icon: Icon, _ name: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { IconView(icon, size: 19).reach() }.buttonStyle(.plain).accessibilityLabel(name).accessibilityShowsLargeContentViewer { Label(name, icon) }
    }

    private func attach(_ items: [PhotosPickerItem]) async {
        await sending(items) { item in
            guard let data = try await item.loadTransferable(type: Data.self) else { throw Failure.notFound }
            let type = item.supportedContentTypes.first ?? .image
            if type.conforms(to: .image), type != .gif {
                let png = type == .png
                guard let small = Shrink.picture(data, png: png) else { throw Failure.notFound }
                return (small, png ? "image.png" : "photo.jpg", png ? "image/png" : "image/jpeg")
            }
            return (data, "\(type.conforms(to: .image) ? "image" : "video").\(type.preferredFilenameExtension ?? "mov")", type.preferredMIMEType ?? "application/octet-stream")
        }
    }

    private func attach(_ urls: [URL]) async {
        await sending(urls) { url in
            let open = url.startAccessingSecurityScopedResource()
            defer { if open { url.stopAccessingSecurityScopedResource() } }
            return try (Data(contentsOf: url), url.lastPathComponent, UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream")
        }
    }

    /// Each goes into the text as soon as the server has it.
    private func sending<I>(_ items: [I], _ read: (I) async throws -> (Data, String, String)) async {
        guard let project = place.project else { return }
        sending = true
        defer { sending = false }
        for item in items {
            await work.act(nil) {
                let (data, name, type) = try await read(item)
                let made = try await session.gitlab.upload(data, name: name, type: type, to: ProjectID(path: project))
                pen.wrap(made.markdown + "\n", "")
            }
        }
    }
}
