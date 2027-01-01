import Design
import GitLabAPI
import Markup
import PhotosUI
import Rounds
import SwiftUI
import Texts

/// What somebody says of themselves, in a line under their name.
public struct MoodLine: View {
    var mood: Mood
    public init(_ mood: Mood) { self.mood = mood }
    public var body: some View {
        if !mood.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let face = mood.emoji.flatMap(Emoji.named), mood.emoji != "speech_balloon" || mood.words != nil { Text(face) }
                if let words = mood.words { Text(Emoji.said(words)).lineLimit(3) }
                if mood.isBusy { Mark(T.moodBusy, .clock, Theme.warn) }
            }
            .font(.subheadline).multilineTextAlignment(.leading)
            .accessibilityElement(children: .combine)
        }
    }
}

public extension Emoji {
    /// `:tada:` inside a line of plain words.
    static func said(_ text: String) -> String { text.replacing(/:([a-z0-9_+\-]+):/) { named(String($0.output.1)) ?? String($0.output.0) } }
}

/// The person's own status: a word, an emoji, whether they are busy and until when.
public struct MoodSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var mood: Mood
    @State private var span: Mood.Span?
    @State private var picking = false
    @FocusState private var writing: Bool
    private let old: Mood
    private let done: (Mood) -> Void
    public init(_ mood: Mood, done: @escaping (Mood) -> Void) { old = mood; self.done = done; _mood = State(initialValue: mood) }

    public var body: some View {
        EditSheet(T.moodTitle, ready: mood != old || span != nil, save: { await save(mood, span) }) {
            Section {
                HStack(spacing: 12) {
                    Button { writing = false; picking = true } label: { Text(mood.emoji.flatMap(Emoji.named) ?? "💬").font(.title2).frame(width: 40, height: 40).background(Color(uiColor: .tertiarySystemFill), in: .circle) }
                        .buttonStyle(Pressed()).accessibilityLabel(T.talkReact).accessibilityValue(mood.emoji ?? "")
                        .popover(isPresented: $picking) { EmojiPicker(own: false) { mood.emoji = $0; picking = false }.presentationCompactAdaptation(.popover) }
                    // GitLab takes a hundred letters
                    TextField(T.moodMessage, text: Binding { mood.message ?? "" } set: { mood.message = String($0.prefix(100)) }, axis: .vertical).lineLimit(1...3).focused($writing).submitLabel(.done)
                }
            }
            Section { Toggle(isOn: Binding { mood.isBusy } set: { mood.availability = $0 ? "busy" : "not_set" }) { TileLabel(T.moodBusy, .clock, .orange) } } footer: { Text(T.moodBusyAbout) }
            Section {
                Picker(selection: $span) {
                    Text(old.clearStatusAt.map { T.moodKeep(time: Ago.exact($0)) } ?? T.moodNever).tag(Mood.Span?.none)
                    ForEach(Mood.Span.allCases, id: \.self) { Text($0.words).tag(Optional($0)) }
                } label: { TileLabel(T.moodClear, .hourglass, .indigo) }
            }
            if !old.isEmpty { Section { Button(T.moodRemove, role: .destructive) { Task { if await save(Mood(), nil) { dismiss() } } }.frame(maxWidth: .infinity) } }
        }
        .presentationDetents([.medium, .large])
    }

    private func save(_ new: Mood, _ span: Mood.Span?) async -> Bool {
        await work.act(nil) { done(try await session.gitlab.get(Calls.set(new, for: span)) ?? Mood()); Haptics.done() }
    }
}

extension Mood.Span {
    var words: String { switch self { case .halfHour: T.moodHalfHour; case .threeHours: T.moodHours(count: 3); case .eightHours: T.moodHours(count: 8); case .day: T.moodDays(count: 1); case .threeDays: T.moodDays(count: 3); case .week: T.moodDays(count: 7); case .month: T.moodDays(count: 30) } }
}

/// The person's own picture: a tap changes it.
public struct OwnAvatar: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var size: CGFloat
    @State private var photo: PhotosPickerItem?
    @State private var fresh: Fresh?
    @State private var picking = false
    private struct Fresh: Identifiable { let id = UUID(); var data: Data; var image: UIImage }
    public init(size: CGFloat) { self.size = size }

    public var body: some View {
        if session.canWrite {
            Button { picking = true } label: {
                Avatar(session.me, size: size).overlay(alignment: .bottomTrailing) {
                    Image(icon: .photo).font(.system(size: size * 0.17, weight: .semibold)).foregroundStyle(.white).frame(width: size * 0.36, height: size * 0.36)
                        .background(Theme.accent, in: .circle).overlay { Circle().strokeBorder(Theme.bg, lineWidth: 2) }.offset(x: 2, y: 2)
                }
            }
            .buttonStyle(Pressed()).accessibilityLabel(T.avatarChange)
            .photosPicker(isPresented: $picking, selection: $photo, matching: .images)
            .onChange(of: photo) { Task { await read() } }
            .sheet(item: $fresh) { new in
                EditSheet(T.avatarTitle, confirm: T.avatarUse, save: { await send(new.data) }) {
                    Section {
                        VStack(spacing: 24) {
                            Image(uiImage: new.image).resizable().scaledToFill().frame(width: 200, height: 200).clipShape(.circle).accessibilityHidden(true)
                            Text(T.avatarAbout).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .listRowBackground(Color.clear)
                }
                .presentationDetents([.medium])
            }
        } else { Avatar(session.me, size: size) }
    }

    private func read() async {
        guard let item = photo else { return }
        photo = nil
        guard let data = try? await item.loadTransferable(type: Data.self), let small = Shrink.square(data), let image = UIImage(data: small) else { work.notice = Notice(T.avatarUnread, .alertTriangle, .bad); return }
        fresh = Fresh(data: small, image: image)
    }

    private func send(_ data: Data) async -> Bool {
        await work.act(T.avatarDone) {
            var me = session.me
            me.avatarUrl = try await session.gitlab.set(avatar: data)
            work.renew(me, in: session)
        }
    }
}
