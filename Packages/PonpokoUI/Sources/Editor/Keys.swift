import Design
import SwiftUI
import Texts

/// Over the keyboard: signs that are far away on it, and what a hardware keyboard does with shortcuts.
public struct KeyRow: View {
    var source: Source
    public init(_ source: Source) { self.source = source }

    public var body: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    key(.indent, T.editorIndent) { source.indent() }
                    key(.outdent, T.editorOutdent) { source.outdent() }
                    ForEach(source.grammar.keys, id: \.self) { sign in
                        Button { source.insert(sign) } label: { Text(sign).font(.system(size: 19, design: .monospaced)).frame(width: 36, height: 44).contentShape(.rect) }
                            .buttonStyle(Pressing())
                    }
                }
                .padding(.horizontal, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            .glassEffect(.regular.interactive(), in: .capsule)
            .clipShape(.capsule)
            Button { source.rest() } label: { Image(icon: .keyboardDown).font(.system(size: 17, weight: .medium)).frame(width: 44, height: 44).contentShape(.circle) }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel(T.editorHide)
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
    }

    private func key(_ icon: Icon, _ name: String, _ act: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); act() } label: { Image(icon: icon).font(.system(size: 17)).frame(width: 40, height: 44).contentShape(.rect) }
            .buttonStyle(Pressing()).accessibilityLabel(name)
    }
}

private struct Pressing: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background { if configuration.isPressed { RoundedRectangle(cornerRadius: 8).fill(Color(uiColor: .tertiarySystemFill)).padding(.vertical, 4) } }
    }
}

/// The shortcuts of a hardware keyboard, for a menu or by themselves.
public struct EditorCommands: View {
    var source: Source
    public init(_ source: Source) { self.source = source }
    public var body: some View {
        if source.folds {
            ControlGroup {
                Button { source.foldHere() } label: { Label(T.editorFold, .fold) }.keyboardShortcut(.leftArrow, modifiers: [.command, .option])
                Button { source.unfoldHere() } label: { Label(T.editorUnfold, .unfold) }.keyboardShortcut(.rightArrow, modifiers: [.command, .option])
            }
        }
        Button { source.comment() } label: { Label(T.editorComment, .hash) }.keyboardShortcut("/")
        Button { source.up() } label: { Label(T.editorUp, .arrowUp) }.keyboardShortcut(.upArrow, modifiers: [.command, .option])
        Button { source.down() } label: { Label(T.editorDown, .arrowDown) }.keyboardShortcut(.downArrow, modifiers: [.command, .option])
    }
}
