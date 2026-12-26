import Observation
import SwiftUI
import UIKit

/// What the person has chosen about looks. A view that reads `Theme.accent` is drawn again when it changes.
@Observable
public final class Look {
    public static let shared = Look()
    public var accent = Accent.indigo
    public var glow = true
    public var compact = false
    public var code = CodeTheme.xcode
    public var codeFace = CodeFace.jetbrains
    public var codeSize = 12.0
    public var codeWraps = false
    public var ligatures = true
    private init() {}
}

/// The tint: one of the system's colours, which know light, dark and raised contrast by themselves.
public struct Accent: Sendable, Hashable, Identifiable {
    public var id: String
    public var color: Color

    public static let indigo = Accent(id: "indigo", color: .indigo)
    public static let all: [Accent] = [
        indigo, Accent(id: "blue", color: .blue), Accent(id: "purple", color: .purple), Accent(id: "pink", color: .pink), Accent(id: "red", color: .red),
        Accent(id: "orange", color: .orange), Accent(id: "green", color: .green), Accent(id: "teal", color: .teal), Accent(id: "graphite", color: Color(uiColor: .systemGray)),
    ]
    public static func named(_ id: String) -> Accent { all.first { $0.id == id } ?? indigo }
}

/// The system's colours by what they mean here.
public enum Theme {
    public nonisolated static func dynamic(_ light: UInt32, _ dark: UInt32, alpha: CGFloat = 1, darkAlpha: CGFloat? = nil) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark, alpha: darkAlpha ?? alpha) : UIColor(hex: light, alpha: alpha) }
    }

    public static var accent: Color { Look.shared.accent.color }

    /// Behind grouped lists and cards.
    public static let bg = Color(uiColor: .systemGroupedBackground)
    /// A card, a row of a grouped list.
    public static let surface = Color(uiColor: .secondarySystemGroupedBackground)
    /// Something inside a card.
    public static let surface2 = Color(uiColor: .tertiarySystemFill)
    public static let border = Color(uiColor: .separator)
    public static let text = Color(uiColor: .label)
    public static let text2 = Color(uiColor: .secondaryLabel)
    public static let text3 = Color(uiColor: .tertiaryLabel)

    public static let ok = Color.green
    public static let warn = Color.orange
    public static let bad = Color.red
    public static let run = Color.blue
    public static let merged = Color.purple
}

/// Behind a screen: the system's plain ground with a breath of colour at the top, as in Health and Music. The colour says
/// something: a merge request's state, a project's own.
public struct Backdrop: View {
    @Environment(\.accessibilityReduceTransparency) private var plain
    @Environment(\.colorScheme) private var scheme
    var glow: Color?
    var ground: Color

    public init(_ glow: Color? = nil, ground: Color = Theme.bg) { self.glow = glow; self.ground = ground }

    public var body: some View {
        ground
            .overlay(alignment: .top) {
                if let glow, Look.shared.glow, !plain {
                    LinearGradient(stops: [.init(color: glow.opacity(scheme == .dark ? 0.38 : 0.26), location: 0), .init(color: glow.opacity(scheme == .dark ? 0.14 : 0.1), location: 0.45), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 380)
                        .animation(.smooth, value: glow)
                }
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

public extension UIColor {
    nonisolated convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

public extension Color {
    nonisolated init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) }

    /// `#428BCA`, as GitLab gives a label's colour.
    nonisolated init?(css: String) {
        var s = css.trimmingCharacters(in: .whitespaces)
        guard s.hasPrefix("#") else { return nil }
        s.removeFirst()
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(hex: v)
    }
}
