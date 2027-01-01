import Observation
import SwiftUI
import UIKit

/// The tint the person chose. A view that reads `Theme.accent` is drawn again when it changes.
@Observable
public final class Paint {
    public static let shared = Paint()
    public var accent = Accent.indigo
    /// Days and hours as they are instead of how long ago.
    public var exactDates = false
    private init() {}
}

/// The tint: one of the system's colours, which know light, dark and raised contrast by themselves.
public struct Accent: Sendable, Hashable, Identifiable {
    public var id: String
    public var color: Color

    public static let indigo = Accent(id: "indigo", color: .indigo)
    public static let all: [Accent] = [
        indigo, Accent(id: "blue", color: .blue), Accent(id: "purple", color: .purple), Accent(id: "pink", color: .pink), Accent(id: "red", color: .red),
        Accent(id: "orange", color: .orange), Accent(id: "green", color: .green), Accent(id: "teal", color: .teal), Accent(id: "graphite", color: .gray),
    ]
    public static func named(_ id: String) -> Accent { all.first { $0.id == id } ?? indigo }
}

/// The system's colours by what they mean here.
public enum Theme {
    #if !os(watchOS)
    public nonisolated static func dynamic(_ light: UInt32, _ dark: UInt32, alpha: CGFloat = 1, darkAlpha: CGFloat? = nil) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark, alpha: darkAlpha ?? alpha) : UIColor(hex: light, alpha: alpha) }
    }

    #endif
    public static var accent: Color { Paint.shared.accent.color }

    #if !os(watchOS)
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
    #endif

    public static let ok = Color.green
    public static let warn = Color.orange
    public static let bad = Color.red
    public static let run = Color.blue
    public static let merged = Color.purple
}

public extension UIColor {
    nonisolated convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

public extension Color {
    // Lists are drawn away from the main thread as they slide, and ask there for a colour: these two may not belong to it.

    #if os(watchOS)
    // it is always dark there, and has one shade of each
    nonisolated var ink: Color { self }
    nonisolated var deep: Color { self }
    #else
    /// For small letters: on light ground the darker shade the system keeps for people who need contrast.
    nonisolated var ink: Color { let base = UIColor(self); return Color(uiColor: UIColor { base.resolvedColor(with: $0.userInterfaceStyle == .dark ? $0 : $0.modifyingTraits { $0.accessibilityContrast = .high }) }) }
    /// Under white letters: the same shade, by day and by night.
    nonisolated var deep: Color { let base = UIColor(self); return Color(uiColor: UIColor { base.resolvedColor(with: $0.modifyingTraits { $0.accessibilityContrast = .high; $0.userInterfaceStyle = .light }) }) }
    #endif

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
