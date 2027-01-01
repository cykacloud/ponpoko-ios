import Design
import GitLabAPI
import Markup
import SwiftUI
import Texts
import Vault

/// Emoji under something, each with how many put it; a tap adds mine or takes it back.
struct CheerRow: View {
    @Environment(Session.self) private var session
    var cheers: [Cheers.One]
    /// The button that adds another stands here too.
    var adds: Bool
    var toggle: (String) -> Void
    @State private var picking = false

    var body: some View {
        Flow(spacing: 8) {
            ForEach(cheers) { one in
                let mine = one.people.contains(session.me.username)
                Button { Haptics.tap(); toggle(one.name) } label: {
                    HStack(spacing: 4) { EmojiSign(one.name); Text(one.people.count.formatted(.number.locale(T.locale))).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(mine ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.secondary)).contentTransition(.numericText()) }
                        .font(.subheadline).padding(.horizontal, 10).frame(height: 32)
                        .background(mine ? Theme.accent.opacity(0.16) : Color(uiColor: .tertiarySystemFill), in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(Pressed()).disabled(!session.canWrite)
                .contextMenu { ForEach(one.people, id: \.self) { Text("@" + $0) } }
                .accessibilityElement(children: .combine).accessibilityAddTraits(mine ? .isSelected : [])
            }
            if adds, session.canWrite {
                Button { picking = true } label: { Image(icon: .smile).font(.subheadline.weight(.medium)).foregroundStyle(.secondary).frame(width: 40, height: 32).background(Color(uiColor: .tertiarySystemFill), in: .capsule).contentShape(.capsule) }
                    .buttonStyle(Pressed()).accessibilityLabel(T.talkReact)
                    .popover(isPresented: $picking) { EmojiPicker { toggle($0); picking = false }.presentationCompactAdaptation(.popover) }
            }
        }
    }
}

/// The usual ones at once, all of them by a word.
struct EmojiPicker: View {
    @Environment(Session.self) private var session
    var own = true
    var pick: (String) -> Void
    @State private var search = ""
    private static let usual = ["thumbsup", "thumbsdown", "heart", "tada", "rocket", "eyes", "laughing", "thinking", "fire", "clap", "pray", "100", "white_check_mark", "x", "bug", "sparkles", "cry", "coffee"]

    /// A group's own come first: they were made to be used.
    private var shown: [String] { (own ? session.emoji.names(matching: search.lowercased()) : []) + (search.isEmpty ? Self.usual : Emoji.all(matching: search.lowercased(), most: 48)) }

    var body: some View {
        VStack(spacing: 12) {
            TextField(T.talkEmojiSearch, text: $search).textInputAutocapitalization(.never).autocorrectionDisabled().padding(.horizontal, 14).frame(height: 40).background(Color(uiColor: .tertiarySystemFill), in: .capsule)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(44), spacing: 0), count: 6), spacing: 4) {
                    ForEach(shown, id: \.self) { name in
                        Button { Haptics.tap(); pick(name) } label: { EmojiSign(name, side: 27).font(.title2).lineLimit(1).frame(width: 44, height: 44) }.buttonStyle(Pressed()).accessibilityLabel(name)
                    }
                }
            }
            .frame(height: min(400, CGFloat((shown.count + 5) / 6) * 48)).scrollBounceBehavior(.basedOnSize)
        }
        .padding(16)
        .frame(width: 296)
    }
}

/// The emoji of a merge request or an issue itself, under its text.
public struct SubjectCheers: View {
    var talk: Talk
    public init(_ talk: Talk) { self.talk = talk }
    public var body: some View {
        if let cheers = talk.cheers { CheerRow(cheers: cheers.own, adds: true) { talk.cheer(cheers.subject, note: nil, $0) } }
    }
}

/// What was written without a connection and waits here.
struct LetterView: View {
    @Environment(Session.self) private var session
    var letter: Letter
    var text: String
    var place: Whereabouts
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Avatar(session.me, size: 28)
                Text(session.me.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 0)
                Button(role: .destructive) { withAnimation { session.post.drop(letter) } } label: { Image(icon: .trash).font(.subheadline).foregroundStyle(.secondary).reach() }.buttonStyle(.plain).accessibilityLabel(T.commonDelete).room(36, 32)
            }
            ProseView(text, in: place).opacity(0.7)
            if let refused = letter.refused { Mark("\(T.postRefused): \(refused)", .alertTriangle, Theme.bad) } else { Mark(T.postWaits, .clock, Theme.warn) }
        }
    }
}

/// A comment of a review that hasn't even reached the server.
public struct UnsentView: View {
    var letter: Letter
    var place: Whereabouts
    public init(letter: Letter, place: Whereabouts) { self.letter = letter; self.place = place }
    public var body: some View { if case let .draft(_, _, _, _, text) = letter.what { LetterView(letter: letter, text: text, place: place) } }
}

/// Letters under a whole page, for those that answer no thread.
struct WaitingLetters: View {
    @Environment(Session.self) private var session
    var talk: Talk
    var place: Whereabouts
    public init(_ talk: Talk, place: Whereabouts) { self.talk = talk; self.place = place }
    public var body: some View {
        ForEach(session.post.waiting(on: talk.subject, thread: nil)) { letter in
            if let text = letter.words { Section { LetterView(letter: letter, text: text, place: place).padding(.vertical, 4) }.listSectionSpacing(12) }
        }
        // the server may refuse them later, and that has to be seen
        ForEach(session.post.ends(of: talk.subject)) { letter in Section { LetterView(letter: letter, text: { if case .approve = letter.what { T.mrApprove } else { T.mrFinish } }(), place: place).padding(.vertical, 4) }.listSectionSpacing(12) }
    }
}
