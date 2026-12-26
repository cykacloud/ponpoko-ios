import Observation
import SwiftUI
import UIKit

/// What the person has chosen about looks. A view that reads `Theme.accent` is drawn again when it changes.
@Observable
public final class Look {
    public static let shared = Look()
    public var accent = Accent.sunset
    public var backdrop = true
    public var compact = false
    public var code = CodeTheme.ponpoko
    public var codeSize = 12.0
    public var codeWraps = false
    public var ligatures = true
    private init() {}
}

/// A colour of the app: the tint for light and dark, and the two ends of its gradient.
public struct Accent: Sendable, Hashable, Identifiable {
    public var id: String
    var light: UInt32
    var dark: UInt32
    var top: UInt32
    var foot: UInt32

    public static let sunset = Accent(id: "sunset", light: 0x6D2FDB, dark: 0xB99AFF, top: 0xFFA25C, foot: 0x7A3BE8)
    public static let all: [Accent] = [
        sunset,
        Accent(id: "ember", light: 0xC2410C, dark: 0xF59A6C, top: 0xFFB65C, foot: 0xE2432A),
        Accent(id: "rose", light: 0xBE185D, dark: 0xF58ABB, top: 0xFF9FC0, foot: 0xD6286E),
        Accent(id: "violet", light: 0x5B2BD9, dark: 0xA99BFF, top: 0xB79BFF, foot: 0x5A2BE0),
        Accent(id: "ocean", light: 0x1D5FD1, dark: 0x86B4FF, top: 0x7CC4FF, foot: 0x2357E8),
        Accent(id: "lagoon", light: 0x0B7285, dark: 0x6FD6E5, top: 0x6BE6F5, foot: 0x0B8FB4),
        Accent(id: "moss", light: 0x2F7A1F, dark: 0x9FDB7C, top: 0xB9EC72, foot: 0x3F9A17),
        Accent(id: "graphite", light: 0x3F3F50, dark: 0xC4C4D2, top: 0xA9A9BA, foot: 0x3A3950),
    ]
    public static func named(_ id: String) -> Accent { all.first { $0.id == id } ?? sunset }

    public var tint: Color { Color(uiColor: Theme.dynamic(light, dark)) }
    public var gradient: LinearGradient { LinearGradient(colors: [Color(hex: top), Color(hex: foot)], startPoint: .top, endPoint: .bottom) }
    var backdrop: (warm: Color, cool: Color) { (Color(hex: top), Color(hex: foot)) }
}

public enum Theme {
    public nonisolated static func dynamic(_ light: UInt32, _ dark: UInt32, alpha: CGFloat = 1, darkAlpha: CGFloat? = nil) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark, alpha: darkAlpha ?? alpha) : UIColor(hex: light, alpha: alpha) }
    }
    private static func color(_ light: UInt32, _ dark: UInt32, _ alpha: CGFloat = 1, _ darkAlpha: CGFloat? = nil) -> Color {
        Color(uiColor: dynamic(light, dark, alpha: alpha, darkAlpha: darkAlpha))
    }

    public static var accent: Color { Look.shared.accent.tint }
    /// Under white text: the dark theme's own tint is too light for it.
    public static var fill: Color { Color(hex: Look.shared.accent.light) }
    public static var accentSoft: Color { accent.opacity(0.13) }

    public static let bg = color(0xFAF9FB, 0x0E0D12)
    public static let surface = color(0xFFFFFF, 0x17161C)
    public static let surface2 = color(0xF4F2F7, 0x1E1C25)
    /// A list's rows: a little of the backdrop comes through.
    public static let row = color(0xFFFFFF, 0x24222C, 0.8, 0.66)
    public static let border = color(0xE6E3EB, 0x2D2A36)
    public static let text = color(0x1B1922, 0xEDECF1)
    public static let text2 = color(0x55515F, 0xABA7B6)
    public static let text3 = color(0x6E6A79, 0x8E8A9A)

    public static let ok = color(0x15803D, 0x5CD98A)
    public static let warn = color(0x9A5B00, 0xF8BE4A)
    public static let bad = color(0xB91C1C, 0xFB8A8A)
    public static let run = color(0x1D5FD1, 0x86B4FF)
    public static let merged = color(0x6D2FDB, 0xB99AFF)
}

/// The light behind every screen: what the glass has to bend. Its two colours are the accent's own.
public struct Backdrop: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var plain

    public init() {}

    public var body: some View {
        if Look.shared.backdrop, !plain {
            let (warm, cool) = Look.shared.accent.backdrop
            let base = Theme.bg
            let k = scheme == .dark ? 0.3 : 0.34
            MeshGradient(width: 3, height: 3,
                         points: [[0, 0], [0.5, 0], [1, 0], [0, 0.34], [0.56, 0.3], [1, 0.4], [0, 1], [0.5, 1], [1, 1]],
                         colors: [base.mix(with: warm, by: k), base.mix(with: warm, by: k * 0.55), base.mix(with: cool, by: k * 0.7),
                                  base.mix(with: warm, by: k * 0.22), base.mix(with: warm, by: k * 0.1), base.mix(with: cool, by: k * 0.4),
                                  base, base, base.mix(with: cool, by: k * 0.16)])
                .ignoresSafeArea()
                .accessibilityHidden(true)
        } else {
            Theme.bg.ignoresSafeArea()
        }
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
