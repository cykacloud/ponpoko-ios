import CoreText
import SwiftUI
import UIKit

/// Words are set in the system's own typeface through its text styles, and nothing here is needed for them. This is for
/// code: branch names and hashes in the system's monospaced face, files and diffs in the one the person chose.
public enum Mono {
    public static let footnote = Font.system(.footnote, design: .monospaced)
    public static let caption = Font.system(.caption, design: .monospaced)
    /// Code inside a sentence.
    public static let body = Font.system(.callout, design: .monospaced)

    /// Code at the size the person chose, scaled with the system's setting.
    public static func code(_ size: Double, face: CodeFace = .jetbrains, bold: Bool = false, italic: Bool = false, ligatures: Bool = true) -> UIFont {
        let base = switch face {
        case .jetbrains: UIFontDescriptor(name: bold ? "JetBrainsMono-Regular_Bold" : "JetBrainsMono-Regular", size: size)
        case .system: UIFont.monospacedSystemFont(ofSize: size, weight: bold ? .bold : .regular).fontDescriptor
        }
        var descriptor = base
        if !ligatures {
            descriptor = descriptor.addingAttributes([.featureSettings: [[UIFontDescriptor.FeatureKey.type: kContextualAlternatesType, .selector: kContextualAlternatesOffSelector]]])
        }
        if italic { descriptor = descriptor.addingAttributes([.matrix: CGAffineTransform(a: 1, b: 0, c: 0.18, d: 1, tx: 0, ty: 0)]) }
        return UIFontMetrics(forTextStyle: .footnote).scaledFont(for: UIFont(descriptor: descriptor, size: size))
    }
}

public enum CodeFace: String, Sendable, CaseIterable {
    case jetbrains, system
    public var name: String { self == .jetbrains ? "JetBrains Mono" : "SF Mono" }
}

public enum Typeface {
    private static let once: Void = {
        guard let url = Bundle.module.url(forResource: "JetBrainsMono", withExtension: "ttf") else { assertionFailure("no code font"); return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }()

    /// Before anything is drawn. The file travels with this package, so an app or a widget has nothing to declare.
    public static func register() {
        _ = once
        assert(UIFont(name: "JetBrainsMono-Regular_Bold", size: 12) != nil)
    }
}
