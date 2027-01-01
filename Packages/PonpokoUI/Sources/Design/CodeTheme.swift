import Markup
import SwiftUI
import Vault
import UIKit

/// Colours for code, light and dark. The app's theme and the code's are chosen apart.
public nonisolated struct CodeTheme: Sendable, Hashable, Identifiable {
    public struct Palette: Sendable, Hashable {
        var paper, ink, dim, comment, string, number, word, type, function, tag: UInt32
    }
    public var id: String
    /// A proper name, the same in every language.
    public var name: String
    var light: Palette
    var dark: Palette
    /// The one face it has, when it has only one: what lies on its paper then is lit as the paper is, not as the screen.
    public private(set) var scheme: ColorScheme?
    /// What was added and removed in blue and orange.
    public var distinct = false
    /// Everything that is painted into a text: with another one it has to be painted again.
    public var key: String { id + (distinct ? " distinct" : "") }

    /// A theme of VS Code has one face, and stays the same on a light and on a dark screen.
    public init(_ own: OwnTheme) {
        let face = Palette(paper: own.paper, ink: own.ink, dim: own.dim, comment: own.comment, string: own.string, number: own.number, word: own.word, type: own.type, function: own.function, tag: own.tag)
        self.init(id: own.id, name: own.name, light: face, dark: face)
        scheme = own.dark ? .dark : .light
    }
    init(id: String, name: String, light: Palette, dark: Palette) { self.id = id; self.name = name; self.light = light; self.dark = dark }

    public static func named(_ id: String, own: [OwnTheme] = []) -> CodeTheme { all.first { $0.id == id } ?? own.first { $0.id == id }.map(CodeTheme.init) ?? usual }
    /// What the app begins with.
    public static let usual = all[0]

    private func ui(_ path: KeyPath<Palette, UInt32>) -> UIColor { Theme.dynamic(light[keyPath: path], dark[keyPath: path]) }
    public var paper: Color { Color(uiColor: ui(\.paper)) }
    public var ink: Color { Color(uiColor: ui(\.ink)) }
    public var dim: Color { Color(uiColor: ui(\.dim)) }

    public func color(_ mark: Highlight.Mark) -> UIColor {
        switch mark {
        case .comment: ui(\.comment)
        case .string, .added: ui(\.string)
        case .number: ui(\.number)
        case .word: ui(\.word)
        case .type: ui(\.type)
        case .function: ui(\.function)
        case .tag, .removed: ui(\.tag)
        }
    }

    private func shade(_ plus: Bool, _ alpha: CGFloat, _ darkAlpha: CGFloat) -> Color {
        let (light, dark) = plus ? distinct ? ChangePaint.addedDistinct : ChangePaint.added : distinct ? ChangePaint.removedDistinct : ChangePaint.removed
        return Color(uiColor: lit(light, dark, alpha, darkAlpha))
    }
    private func lit(_ light: UInt32, _ dark: UInt32, _ alpha: CGFloat = 1, _ darkAlpha: CGFloat = 1) -> UIColor {
        switch scheme { case .dark: UIColor(hex: dark, alpha: darkAlpha); case .light: UIColor(hex: light, alpha: alpha); default: Theme.dynamic(light, dark, alpha: alpha, darkAlpha: darkAlpha) }
    }
    public var added: Color { shade(true, 0.13, 0.2) }
    public var addedStrong: Color { shade(true, 0.3, 0.45) }
    public var removed: Color { shade(false, distinct ? 0.15 : 0.11, 0.19) }
    public var removedStrong: Color { shade(false, distinct ? 0.34 : 0.26, 0.44) }
    /// The signs before a line.
    @MainActor public var plus: Color { distinct ? shade(true, 1, 1) : Theme.ok }
    @MainActor public var minus: Color { distinct ? shade(false, 1, 1) : Theme.bad }

    /// A terminal's colours that stay readable on both papers.
    public func terminal(_ n: Int) -> Color {
        if n >= 0x1000000 { return Color(hex: UInt32(n & 0xFFFFFF)) }
        if n < 16 { let c = terminalPaint[max(0, n)]; return Color(uiColor: lit(c.light, c.dark)) }
        if n >= 232 { let v = UInt32(8 + (min(n, 255) - 232) * 10); return Color(hex: v << 16 | v << 8 | v) }
        func step(_ v: Int) -> UInt32 { v == 0 ? 0 : UInt32(55 + v * 40) }
        let c = n - 16
        return Color(hex: step(c / 36) << 16 | step(c / 6 % 6) << 8 | step(c % 6))
    }
}

public extension View {
    /// A page that lies on the code's paper from edge to edge: its letters and bars are lit as the paper is.
    func onPaper(_ theme: CodeTheme) -> some View { modifier(OnPaper(theme: theme)) }
    /// A piece of a page that has paper of its own under it.
    func lit(by theme: CodeTheme) -> some View { modifier(LitBy(theme: theme)) }
}

private struct LitBy: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var theme: CodeTheme
    func body(content: Content) -> some View { content.environment(\.colorScheme, theme.scheme ?? scheme) }
}

private struct OnPaper: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var theme: CodeTheme
    func body(content: Content) -> some View {
        content.environment(\.colorScheme, theme.scheme ?? scheme).background(theme.paper).toolbarColorScheme(theme.scheme, for: .navigationBar, .bottomBar)
    }
}
