import Design
import Markup
import SwiftUI
import Texts

/// Two versions of a text and what to keep of each: the shared lines stand quietly, every clash is a card with a choice.
public struct MergePicker: View {
    var merge: Merge
    var language: String
    var mine: String
    var theirs: String
    var both: Bool
    @Binding var choices: [Merge.Choice?]
    @State private var painted: [Painted] = []

    private struct Painted: Identifiable { var id: Int; var clash: Int?; var shared: [AttributedString]; var mine: [AttributedString]; var theirs: [AttributedString] }

    /// `mine` and `theirs` are names of what stands on each side: branches, or you and the others.
    public init(_ merge: Merge, path: String, mine: String, theirs: String, both: Bool = true, choices: Binding<[Merge.Choice?]>) {
        self.merge = merge
        language = Paint.language(of: path)
        self.mine = mine
        self.theirs = theirs
        self.both = both
        _choices = choices
    }

    public var body: some View {
        let theme = Look.shared.code, m = CodeMeasure()
        VStack(alignment: .leading, spacing: 0) {
            ForEach(painted) { part in
                if let n = part.clash, choices.indices.contains(n) { card(n, part, theme, m) } else { shared(part, theme, m) }
            }
        }
        .background(theme.paper).lit(by: theme)
        .task(id: Key(merge: merge, theme: theme.key)) { paint(theme) }
    }
    private struct Key: Hashable { var merge: Merge; var theme: String }

    private func paint(_ theme: CodeTheme) {
        var n = 0
        painted = merge.parts.enumerated().map { i, part in
            func draw(_ lines: [String]) -> [AttributedString] { Paint.lines(lines.map(Paint.flat), lang: language, theme: theme) }
            switch part {
            case let .settled(lines):
                // only the lines next to a clash help to understand it
                let first = i == 0 ? [] : Array(lines.prefix(3)), rest = lines.dropFirst(first.count), last = i == merge.parts.count - 1 ? [] : Array(rest.suffix(3))
                return Painted(id: i, clash: nil, shared: draw(first) + (rest.count > last.count ? [AttributedString("⋯")] : []) + draw(last), mine: [], theirs: [])
            case let .conflict(mine, theirs, _):
                defer { n += 1 }
                return Painted(id: i, clash: n, shared: [], mine: draw(mine), theirs: draw(theirs))
            }
        }
    }

    private func shared(_ part: Painted, _ theme: CodeTheme, _ m: CodeMeasure) -> some View {
        lines(part.shared, theme, m).opacity(0.65).padding(.vertical, 8)
    }

    private func card(_ n: Int, _ part: Painted, _ theme: CodeTheme, _ m: CodeMeasure) -> some View {
        VStack(spacing: 8) {
            side(n, .mine, mine, part.mine, Theme.run, theme, m)
            side(n, .theirs, theirs, part.theirs, Theme.merged, theme, m)
            if both { Button { pick(n, .both) } label: { Label(T.conflictsBoth, choices[n] == .both ? .circleCheckFilled : .circle).font(.subheadline.weight(.medium)).frame(maxWidth: .infinity, minHeight: 36).contentShape(.rect) }.buttonStyle(.plain).foregroundStyle(choices[n] == .both ? Theme.accent : .secondary) }
        }
        .padding(8)
        .background(Color(uiColor: .secondarySystemFill).opacity(0.5), in: .rect(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 8)
        .sensoryFeedback(.selection, trigger: choices[n]) { _, _ in Haptics.enabled }
    }

    private func pick(_ n: Int, _ choice: Merge.Choice) { withAnimation(.snappy) { choices[n] = choices[n] == choice ? nil : choice } }

    private func side(_ n: Int, _ choice: Merge.Choice, _ name: String, _ text: [AttributedString], _ color: Color, _ theme: CodeTheme, _ m: CodeMeasure) -> some View {
        let on = choices[n] == choice || choices[n] == .both, dropped = choices[n] != nil && !on
        return Button { pick(n, choice) } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(name).font(.footnote.weight(.semibold)).foregroundStyle(color.ink).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 0)
                    Image(icon: on ? .circleCheckFilled : .circle).font(.body).foregroundStyle(on ? AnyShapeStyle(color) : AnyShapeStyle(.tertiary)).contentTransition(.symbolEffect(.replace))
                }
                .padding(.horizontal, 12).padding(.top, 10)
                if text.isEmpty { Text(T.conflictsNothing).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.bottom, 10) } else { lines(text, theme, m).padding(.bottom, 10) }
            }
            .background(theme.paper).background(color.opacity(on ? 0.12 : 0), in: .rect(cornerRadius: 14, style: .continuous))
            .clipShape(.rect(cornerRadius: 14, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(on ? color : .clear, lineWidth: 2) }
            .opacity(dropped ? 0.45 : 1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }

    private func lines(_ text: [AttributedString], _ theme: CodeTheme, _ m: CodeMeasure) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) { ForEach(text.indices, id: \.self) { Text(text[$0]).foregroundStyle(theme.ink).lineLimit(1).fixedSize().frame(height: m.line) } }.padding(.horizontal, 12)
        }
        .font(Font(m.font))
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }
}
