import SwiftUI

// What the app, its widgets and its other parts are all drawn with: icons on their own and on colour.

public extension Image {
    init(icon: Icon) { self.init(systemName: icon.symbol) }
}

/// An icon by itself, as tall as the square it is given, growing with the text next to it.
public struct IconView: View {
    var icon: Icon
    var weight: Font.Weight
    @ScaledMetric private var size: CGFloat

    public init(_ icon: Icon, size: CGFloat = 20, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) {
        self.icon = icon
        self.weight = weight
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
    }

    public var body: some View {
        Image(icon: icon).font(.system(size: size * 0.84, weight: weight)).frame(minWidth: size, minHeight: size).accessibilityHidden(true)
    }
}

public extension Label where Title == Text, Icon == Image {
    init(_ title: String, _ icon: Signs.Icon) { self.init(title, systemImage: icon.symbol) }
}

/// The square of a row, as in the system's Settings: a white glyph on one of the system's colours.
public struct IconTile: View {
    var icon: Icon
    var color: Color
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    var size: CGFloat
    public init(_ icon: Icon, _ color: Color = Theme.accent, size: CGFloat = 30) {
        self.icon = icon
        self.color = color
        self.size = size
    }
    public var body: some View {
        let side = size * min(unit, 1.6)
        Image(icon: icon)
            .font(.system(size: side * 0.54, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: side, height: side)
            .background(color.gradient, in: .rect(cornerRadius: side * 0.26, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// The round one, as in Reminders and Mail.
public struct IconDisc: View {
    var icon: Icon
    var color: Color
    var size: CGFloat
    public init(_ icon: Icon, _ color: Color = Theme.accent, size: CGFloat = 32) { self.icon = icon; self.color = color; self.size = size }
    public var body: some View {
        Image(icon: icon).font(.system(size: size * 0.48, weight: .semibold)).foregroundStyle(.white).frame(width: size, height: size).background(color.gradient, in: .circle).accessibilityHidden(true)
    }
}

/// What stands for somebody without a picture.
public enum Initials {
    private static let colors: [UInt32] = [0x6D2FDB, 0xBE185D, 0xC2410C, 0x2F7A1F, 0x0B7285, 0x1D5FD1, 0x9A5B00, 0x4F46A5]
    /// The same on every launch, which `hashValue` isn't.
    public static func color(of name: String) -> Color { Color(hex: colors[name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFFFF } % colors.count]) }
    public static func of(_ name: String, one: Bool = false) -> String {
        name.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).prefix(one ? 1 : 2).compactMap(\.first).map { $0.uppercased() }.joined()
    }
}
