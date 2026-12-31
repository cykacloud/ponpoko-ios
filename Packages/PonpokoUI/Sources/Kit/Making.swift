import Design
import GitLabAPI
import QuickLook
import SwiftUI
import Texts

// What the sheets where something is made or changed have in common.

/// A word the server says once: a token, a password.
public struct Secret: Equatable {
    public struct Line: Equatable, Identifiable {
        var title: String
        var text: String
        public var id: String { title }
        public init(_ title: String, _ text: String) { self.title = title; self.text = text }
    }
    var lines: [Line]
    public init(_ lines: Line...) { self.lines = lines }
}

/// A cross, a tick, and at the foot the way to take the thing away. When what was made came with a secret, the sheet shows
/// it and doesn't go by a swipe.
public struct EditSheet<Content: View>: View {
    public struct Removal {
        var title: String
        var ask: String
        var text: String?
        var act: () async -> Bool
        public init(_ title: String, ask: String, _ text: String? = nil, act: @escaping () async -> Bool) { self.title = title; self.ask = ask; self.text = text; self.act = act }
    }
    @Environment(\.dismiss) private var dismiss
    var title: String
    var confirm: String
    var ready: Bool
    var secret: Secret?
    var removal: Removal?
    var save: () async -> Bool
    var content: Content
    @State private var busy = false
    @State private var asks = false

    public init(_ title: String, confirm: String = T.commonSave, ready: Bool = true, secret: Secret? = nil, removal: Removal? = nil, save: @escaping () async -> Bool, @ViewBuilder content: () -> Content) {
        self.title = title
        self.confirm = confirm
        self.ready = ready
        self.secret = secret
        self.removal = removal
        self.save = save
        self.content = content()
    }

    public var body: some View {
        NavigationStack {
            Grouped {
                if let secret { SecretPart(secret: secret) } else {
                    content
                    if let removal {
                        Section {
                            Button(removal.title, role: .destructive) { asks = true }.frame(maxWidth: .infinity)
                                .confirmationDialog(removal.ask, isPresented: $asks, titleVisibility: .visible) { Button(removal.title, role: .destructive) { go(removal.act) } } message: { if let text = removal.text { Text(text) } }
                        }
                    }
                }
            }
            .disabled(busy)
            .screen(title)
            .toolbar {
                if secret == nil {
                    ToolbarItem(placement: .cancellationAction) { CloseButton() }
                    ToolbarItem(placement: .confirmationAction) { ConfirmButton(confirm, busy: busy) { go(save) }.disabled(!ready) }
                } else { ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonDone) { dismiss() } } }
            }
        }
        .interactiveDismissDisabled(secret != nil || busy)
    }

    private func go(_ work: @escaping () async -> Bool) { busy = true; Task { if await work() { dismiss() }; busy = false } }
}

private struct SecretPart: View {
    var secret: Secret
    var body: some View {
        Section {
            ForEach(secret.lines) { line in
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(line.title).font(.footnote).foregroundStyle(.secondary)
                        Text(line.text).font(Mono.body).textSelection(.enabled).privacySensitive()
                    }
                    Spacer(minLength: 0)
                    CopyButton(line.text, label: "\(T.commonCopy): \(line.title)")
                }
                .accessibilityElement(children: .contain)
            }
        } header: {
            VStack(spacing: 12) {
                IconView(.keyCard, size: 40).foregroundStyle(Theme.accent)
                Text(T.secretTitle).font(.title3.weight(.semibold)).foregroundStyle(.primary)
                Text(T.secretText).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .textCase(nil).frame(maxWidth: .infinity).padding(.vertical, 16)
        }
    }
}

/// A day that may be left out, with its calendar.
public struct DayRow: View {
    var title: String
    var icon: Icon
    var color: Color
    var none: String
    @Binding var day: String?
    @State private var picking = false
    public init(_ title: String, _ icon: Icon = .calendar, _ color: Color = .pink, none: String = T.commonNone, day: Binding<String?>) { self.title = title; self.icon = icon; self.color = color; self.none = none; _day = day }
    public var body: some View {
        Button { picking = true } label: { TileLabel(title, icon, color, value: day.map(Day.words) ?? none).contentShape(.rect) }.foregroundStyle(.primary)
            .sheet(isPresented: $picking) { DayPicker(title, chosen: day) { day = $0; return true } }
    }
}

/// One of a few steps of rights.
public struct LevelPicker: View {
    var title: String
    var levels: [Int]
    var words: @MainActor (Int) -> String
    @Binding var level: Int
    public init(_ title: String, _ level: Binding<Int>, of levels: [Int], words: @escaping @MainActor (Int) -> String = Rank.words) { self.title = title; _level = level; self.levels = levels; self.words = words }
    public var body: some View {
        // one that a server has of its own stays among them
        Picker(title, selection: $level) { ForEach(Set(levels + [level]).sorted(), id: \.self) { Text(words($0)).tag($0) } }
    }
}

public extension Access {
    /// What this person can give somebody on this server.
    static func given(on server: Server, by level: Int) -> [Int] { given.filter { $0 != .planner || server.has(.planner) }.map(\.rawValue).filter { $0 <= max(level, 10) } }
}

/// Words where nothing should be corrected: a name for machines, an address, a mask.
public struct CodeField: View {
    var title: String
    var prompt: String
    @Binding var text: String
    var lines: ClosedRange<Int>
    public init(_ title: String, _ prompt: String = "", text: Binding<String>, lines: ClosedRange<Int> = 1...1) { self.title = title; self.prompt = prompt; _text = text; self.lines = lines }
    public var body: some View {
        LabeledContent {
            TextField(title, text: $text, prompt: Text(verbatim: prompt), axis: lines.upperBound > 1 ? .vertical : .horizontal)
                .font(Mono.body).lineLimit(lines).autocorrectionDisabled().textInputAutocapitalization(.never).multilineTextAlignment(lines.upperBound > 1 ? .leading : .trailing)
                .accessibilityLabel(title)
        } label: { Text(title).accessibilityHidden(true) }
            .labeledContentStyle(Stacked(under: lines.upperBound > 1))
    }

    /// A long text stands under its name.
    struct Stacked: LabeledContentStyle {
        @Environment(\.dynamicTypeSize) private var type
        var under: Bool
        func makeBody(configuration: Configuration) -> some View {
            if under || type.isAccessibilitySize { VStack(alignment: .leading, spacing: 4) { configuration.label.font(.subheadline).foregroundStyle(.secondary); configuration.content } } else {
                HStack(spacing: 16) { configuration.label.layoutPriority(1); configuration.content }
            }
        }
    }
}

/// Brings a file from the server and shows it: from there it goes to Files or to another app.
public struct FileRow<Label: View>: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var name: String
    var ask: (GitLab) async throws -> URL
    var label: Label
    @State private var busy = false
    @State private var preview: URL?

    public init(_ name: String, ask: @escaping (GitLab) async throws -> URL, @ViewBuilder label: () -> Label) { self.name = name; self.ask = ask; self.label = label() }

    public var body: some View {
        Button { busy = true; Task { await bring(); busy = false } } label: {
            HStack(spacing: 12) {
                label
                Spacer(minLength: 0)
                if busy { ProgressView() } else { Image(icon: .download).foregroundStyle(Theme.accent).accessibilityHidden(true) }
            }
            .contentShape(.rect)
        }
        .foregroundStyle(.primary)
        .disabled(busy)
        .quickLookPreview($preview)
    }

    private func bring() async {
        await work.act {
            let file = try await ask(session.gitlab)
            let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), place = folder.appending(path: name.replacing("/", with: "-"))
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: file, to: place)
            preview = place
        }
    }
}

public extension Session {
    /// The page of the web, where the project is known by its path.
    func web(_ space: Space, _ rest: String = "") -> URL? { Int(space.raw) == nil ? instance.page(space, rest) : nil }
}

public extension View {
    /// `-sheet name` at the start does this once the view is there: scripts/shots.sh takes pictures of what no address leads to.
    @ViewBuilder func opens(_ name: String, _ act: @escaping () -> Void) -> some View {
        #if DEBUG
        task { if UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["sheet"] as? String == name { act() } }
        #else
        self
        #endif
    }
}
