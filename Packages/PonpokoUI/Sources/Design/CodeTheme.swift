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

    public static let ponpoko = CodeTheme(id: "ponpoko", name: "Ponpoko",
        light: .init(paper: 0xFFFFFF, ink: 0x1B1922, dim: 0x7A7587, comment: 0x716C7D, string: 0x15803D, number: 0xA14E00, word: 0x7E22CE, type: 0x0E7490, function: 0x1D4ED8, tag: 0xB91C1C),
        dark: .init(paper: 0x15141A, ink: 0xEDECF1, dim: 0x85808F, comment: 0x8D8898, string: 0x8FD9A3, number: 0xF5B36B, word: 0xCDA6FF, type: 0x7DD3E0, function: 0x93B8FB, tag: 0xF59A92))

    public static let xcode = CodeTheme(id: "xcode", name: "Xcode",
        light: .init(paper: 0xFFFFFF, ink: 0x1F1F24, dim: 0x8A8F98, comment: 0x5D6C79, string: 0xC41A16, number: 0x1C00CF, word: 0x9B2393, type: 0x3900A0, function: 0x326D74, tag: 0xAD3DA4),
        dark: .init(paper: 0x1C1C1E, ink: 0xF2F2F5, dim: 0x7C8088, comment: 0x8A97A6, string: 0xFC6A5D, number: 0xD0BF69, word: 0xFC5FA3, type: 0xD0A8FF, function: 0x67B7A4, tag: 0xFC5FA3))

    public static let all: [CodeTheme] = [
        xcode, ponpoko,
        CodeTheme(id: "github", name: "GitHub",
            light: .init(paper: 0xFFFFFF, ink: 0x1F2328, dim: 0x6E7781, comment: 0x59636E, string: 0x0A3069, number: 0x0550AE, word: 0xCF222E, type: 0x953800, function: 0x6639BA, tag: 0x116329),
            dark: .init(paper: 0x0D1117, ink: 0xE6EDF3, dim: 0x7D8590, comment: 0x9198A1, string: 0xA5D6FF, number: 0x79C0FF, word: 0xFF7B72, type: 0xFFA657, function: 0xD2A8FF, tag: 0x7EE787)),
        CodeTheme(id: "solarized", name: "Solarized",
            light: .init(paper: 0xFDF6E3, ink: 0x586E75, dim: 0x7B8A8B, comment: 0x7B8A8B, string: 0x1F7A74, number: 0xB52A72, word: 0x657300, type: 0x946C00, function: 0x1F6FA8, tag: 0xB8410F),
            dark: .init(paper: 0x002B36, ink: 0x93A1A1, dim: 0x6C858D, comment: 0x6C858D, string: 0x2AA198, number: 0xE4569C, word: 0x9AAF00, type: 0xC99A15, function: 0x4AA3E0, tag: 0xE0652F)),
        CodeTheme(id: "monokai", name: "Monokai",
            light: .init(paper: 0xFAF9F5, ink: 0x2D2A2E, dim: 0x7C777D, comment: 0x7C777D, string: 0x8A6D00, number: 0x7A45C9, word: 0xC9184A, type: 0x0F7D92, function: 0x4B7A0C, tag: 0xC9184A),
            dark: .init(paper: 0x272822, ink: 0xF8F8F2, dim: 0x90908A, comment: 0x9A957F, string: 0xE6DB74, number: 0xBE95FF, word: 0xFF6A9B, type: 0x66D9EF, function: 0xA6E22E, tag: 0xFF6A9B)),
        CodeTheme(id: "nord", name: "Nord",
            light: .init(paper: 0xF4F6FA, ink: 0x2E3440, dim: 0x6B7588, comment: 0x6B7588, string: 0x4B7336, number: 0x8A4B80, word: 0x3E659B, type: 0x2B7672, function: 0x2F6E8C, tag: 0xA8404A),
            dark: .init(paper: 0x2E3440, ink: 0xE5E9F0, dim: 0x8894AB, comment: 0x8F9BB3, string: 0xA3BE8C, number: 0xC9A0C2, word: 0x81A1C1, type: 0x8FBCBB, function: 0x88C0D0, tag: 0xE08790)),
        CodeTheme(id: "dracula", name: "Dracula",
            light: .init(paper: 0xF8F8FC, ink: 0x282A36, dim: 0x6E7394, comment: 0x656B8E, string: 0x7A6A00, number: 0x6E3FC4, word: 0xB92A7F, type: 0x0C7787, function: 0x1E7D3A, tag: 0xB92A7F),
            dark: .init(paper: 0x282A36, ink: 0xF8F8F2, dim: 0x8A93BB, comment: 0x8A93BB, string: 0xF1FA8C, number: 0xBD93F9, word: 0xFF79C6, type: 0x8BE9FD, function: 0x50FA7B, tag: 0xFF79C6)),
    ]
    public static func named(_ id: String, own: [OwnTheme] = []) -> CodeTheme { all.first { $0.id == id } ?? own.first { $0.id == id }.map(CodeTheme.init) ?? xcode }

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
        let (light, dark): (UInt32, UInt32) = plus ? distinct ? (0x1A6FD4, 0x4A9BF5) : (0x1A9E4B, 0x2EA85A) : distinct ? (0xDB7100, 0xF08C2E) : (0xD92D2D, 0xE5534B)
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
        let sixteen: [(UInt32, UInt32)] = [
            (0x3B3846, 0x8E8A9A), (0xB91C1C, 0xFB8A8A), (0x15803D, 0x5CD98A), (0x9A5B00, 0xF8BE4A), (0x1D5FD1, 0x86B4FF), (0x9D2FB0, 0xE79BF3), (0x0E7490, 0x6FD6E5), (0x55515F, 0xD8D6DF),
            (0x6E6A79, 0xABA7B6), (0xD12C2C, 0xFFA5A5), (0x1B8F47, 0x7EE8A4), (0xA96700, 0xFFD27A), (0x2F72EA, 0xA9CAFF), (0xB23FC6, 0xF2B9FA), (0x11869F, 0x97E7F2), (0x1B1922, 0xFFFFFF),
        ]
        if n < 16 { return Color(uiColor: lit(sixteen[max(0, n)].0, sixteen[max(0, n)].1)) }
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
