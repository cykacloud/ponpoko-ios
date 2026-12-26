import CoreText
import SwiftUI
import UIKit

/// The app's typefaces: Onest for words, JetBrains Mono for code. Sizes follow the system's text styles and grow with
/// Dynamic Type.
public enum Onest {
    private static let family = "Onest-Regular"

    public static let largeTitle = Font.custom(family, size: 32, relativeTo: .largeTitle)
    public static let title = Font.custom(family, size: 28, relativeTo: .title)
    public static let title2 = Font.custom(family, size: 22, relativeTo: .title2)
    public static let title3 = Font.custom(family, size: 20, relativeTo: .title3)
    public static let headline = Font.custom(family, size: 17, relativeTo: .headline).weight(.semibold)
    public static let body = Font.custom(family, size: 16, relativeTo: .body)
    public static let subheadline = Font.custom(family, size: 15, relativeTo: .subheadline)
    public static let footnote = Font.custom(family, size: 13, relativeTo: .footnote)
    public static let caption = Font.custom(family, size: 12, relativeTo: .caption)
    public static let caption2 = Font.custom(family, size: 11, relativeTo: .caption2)

    public enum Face: String { case regular = "Onest-Regular", medium = "Onest-Medium", semibold = "Onest-SemiBold", bold = "Onest-Bold" }

    /// For what UIKit draws: titles, tabs, segments.
    public static func ui(_ size: CGFloat, _ face: Face, _ style: UIFont.TextStyle? = nil) -> UIFont {
        let f = UIFont(name: face.rawValue, size: size) ?? .systemFont(ofSize: size)
        return style.map { UIFontMetrics(forTextStyle: $0).scaledFont(for: f) } ?? f
    }
}

public enum Mono {
    public static let footnote = Font.custom("JetBrainsMono-Regular", size: 12.5, relativeTo: .footnote)
    public static let caption = Font.custom("JetBrainsMono-Regular", size: 11, relativeTo: .caption2)
    public static let body = Font.custom("JetBrainsMono-Regular", size: 14, relativeTo: .callout)

    /// Code at the size the person chose, scaled with the system's setting.
    public static func code(_ size: Double, bold: Bool = false, italic: Bool = false, ligatures: Bool = true) -> UIFont {
        var descriptor = UIFontDescriptor(name: bold ? "JetBrainsMono-Regular_Bold" : "JetBrainsMono-Regular", size: size)
        if !ligatures {
            descriptor = descriptor.addingAttributes([.featureSettings: [[UIFontDescriptor.FeatureKey.type: kContextualAlternatesType, .selector: kContextualAlternatesOffSelector]]])
        }
        if italic { descriptor = descriptor.addingAttributes([.matrix: CGAffineTransform(a: 1, b: 0, c: 0.18, d: 1, tx: 0, ty: 0)]) }
        return UIFontMetrics(forTextStyle: .footnote).scaledFont(for: UIFont(descriptor: descriptor, size: size))
    }
}

public enum Typeface {
    private static let once: Void = {
        for name in ["Onest", "JetBrainsMono"] {
            guard let url = Bundle.module.url(forResource: name, withExtension: "ttf") else { assertionFailure("no font \(name)"); continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }()

    /// Before anything is drawn. The files travel with this package, so an app or a widget has nothing to declare.
    public static func register() {
        _ = once
        assert(UIFont(name: "Onest-Bold", size: 12) != nil && UIFont(name: "JetBrainsMono-Regular_Bold", size: 12) != nil)
    }

    /// What SwiftUI leaves to UIKit still gets the app's typeface.
    public static func dress() {
        let bar = UINavigationBar.appearance()
        bar.titleTextAttributes = [.font: Onest.ui(17, .semibold)]
        bar.largeTitleTextAttributes = [.font: Onest.ui(32, .bold, .largeTitle)]
        UITabBarItem.appearance().setTitleTextAttributes([.font: Onest.ui(10, .semibold)], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: Onest.ui(13, .medium)], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: Onest.ui(13, .semibold)], for: .selected)
        UISearchTextField.appearance().font = Onest.ui(16, .regular, .body)
    }
}
