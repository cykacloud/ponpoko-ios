import Design
import SwiftUI
import Texts

/// Markdown being written: buttons over the keyboard, and a look at the result.
public struct Scribe<Foot: View>: View {
    @Binding var text: String
    var preview: Bool
    var place: Whereabouts
    var focuses: Bool
    var foot: Foot
    @State private var pen = Pen()
    @State private var looked = false

    /// `foot` stands over the buttons.
    public init(_ text: Binding<String>, preview: Bool, place: Whereabouts, focuses: Bool = true, @ViewBuilder foot: () -> Foot = { EmptyView() }) {
        _text = text
        self.preview = preview
        self.place = place
        self.focuses = focuses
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
                foot
                if !preview, pen.writes || focuses { tools }
            }
            .padding(.bottom, 8)
        }
        .onChange(of: preview) { looked = true }
    }

    private var tools: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                tool("**B**", T.talkBold) { pen.wrap("**") }
                tool("*I*", T.talkItalic) { pen.wrap("*") }
                icon(.code, T.commonCode) { pen.wrap("`") }
                icon(.link, T.talkLink) { pen.wrap("[", "](https://)") }
                icon(.list, T.talkList) { pen.prefix("- ") }
                icon(.checkbox, T.commonTask) { pen.prefix("- [ ] ") }
                icon(.message2, T.talkQuote) { pen.prefix("> ") }
                icon(.at, T.talkMention) { pen.wrap("@", "") }
                icon(.wand, T.talkSuggestion) { pen.wrap("```suggestion:-0+0\n", "\n```") }
            }
            .padding(.horizontal, 6)
        }
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 16)
    }
    private func tool(_ label: LocalizedStringKey, _ name: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Text(label).font(.body).frame(width: 42, height: 42) }.buttonStyle(.plain).accessibilityLabel(name)
    }
    private func icon(_ icon: Icon, _ name: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { IconView(icon, size: 19).frame(width: 42, height: 42).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(name)
    }
}
