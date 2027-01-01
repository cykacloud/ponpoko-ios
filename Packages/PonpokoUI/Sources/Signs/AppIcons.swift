import SwiftUI

/// The icons to choose from on the Home Screen. Their colours are in common/colors.json, and tools/app_icons.py makes the files from the same place.
public struct AppIcon: Identifiable, Sendable, Hashable {
    /// The file's name; nil is the app's main icon.
    public var id: String?
    public var top: UInt32
    public var bottom: UInt32
    public var sign: UInt32 = 0xFFFFFF

    public static let sunset = all[0]
}

/// The app's sign: a branch and its merge, the same as on the icon.
public struct Sign: View {
    var size: CGFloat
    var icon: AppIcon
    public init(size: CGFloat = 96, _ icon: AppIcon = .sunset) { self.size = size; self.icon = icon }
    public var body: some View {
        let ink = Color(hex: icon.sign)
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous).fill(LinearGradient(colors: [Color(hex: icon.top), Color(hex: icon.bottom)], startPoint: .top, endPoint: .bottom))
            Canvas { c, s in
                let k = s.width / 24
                func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }
                func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: (x - r) * k, y: (y - r) * k, width: 2 * r * k, height: 2 * r * k)) }
                let back = Path { $0.move(to: p(6, 7.6)); $0.addLine(to: p(6, 16.4)) }
                c.stroke(back, with: .color(ink.opacity(0.55)), style: .init(lineWidth: 2.3 * k, lineCap: .round))
                c.fill(dot(6, 18.6, 2.7), with: .color(ink.opacity(0.55)))
                let front = Path { $0.move(to: p(6, 7.8)); $0.addCurve(to: p(15.2, 13.6), control1: p(6, 12.4), control2: p(9.6, 13.6)) }
                c.stroke(front, with: .color(ink), style: .init(lineWidth: 2.5 * k, lineCap: .round))
                c.fill(dot(6, 5.4, 3), with: .color(ink))
                c.fill(dot(18, 13.6, 3), with: .color(ink))
            }
            .frame(width: size * 0.6, height: size * 0.6)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
