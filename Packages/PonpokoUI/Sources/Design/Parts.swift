import SwiftUI
import Texts
import UIKit

public extension Image {
    init(icon: Icon) { self.init(icon.rawValue, bundle: .module) }
}

public extension Icon {
    /// For what only takes a UIKit image.
    var image: UIImage { UIImage(named: rawValue, in: .module, with: nil) ?? UIImage() }
}

/// An icon that grows with the text next to it.
public struct IconView: View {
    var icon: Icon
    @ScaledMetric private var size: CGFloat

    public init(_ icon: Icon, size: CGFloat = 20, relativeTo style: Font.TextStyle = .body) {
        self.icon = icon
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
    }

    public var body: some View {
        Image(icon: icon).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
    }
}

public extension Label where Title == Text, Icon == IconView {
    init(_ title: String, _ icon: Design.Icon, size: CGFloat = 20) {
        self.init { Text(title) } icon: { IconView(icon, size: size) }
    }
}

/// A row of a system menu. The menu paints template images in the window's tint, so the colour is drawn into the picture.
public struct MenuLabel: View {
    var title: String
    var icon: Icon
    var bad: Bool
    public init(_ title: String, _ icon: Icon, bad: Bool = false) {
        self.title = title
        self.icon = icon
        self.bad = bad
    }
    public var body: some View {
        Label { Text(title) } icon: { Image(uiImage: icon.image.withTintColor(bad ? .systemRed : .label, renderingMode: .alwaysOriginal)) }
    }
}

public struct TightLabelStyle: LabelStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { HStack(spacing: 6) { configuration.icon; configuration.title } }
}

/// The square of a row, as in the system's Settings: a white icon on a colour.
public struct IconTile: View {
    var icon: Icon
    var color: Color
    var size: CGFloat
    public init(_ icon: Icon, _ color: Color = Theme.fill, size: CGFloat = 30) {
        self.icon = icon
        self.color = color
        self.size = size
    }
    public var body: some View {
        IconView(icon, size: size * 0.6)
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: .rect(cornerRadius: size * 0.27))
            .accessibilityHidden(true)
    }
}

/// A pane of glass on the backdrop.
public struct Card<Content: View, Trailing: View>: View {
    var title: String?
    var trailing: Trailing
    var content: Content

    public init(_ title: String? = nil, @ViewBuilder trailing: () -> Trailing = { EmptyView() }, @ViewBuilder content: () -> Content) {
        self.title = title
        self.trailing = trailing()
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Look.shared.compact ? 10 : 14) {
            if let title {
                HStack {
                    Text(title).font(Onest.headline).accessibilityAddTraits(.isHeader)
                    Spacer()
                    trailing
                }
            }
            content
        }
        .padding(Look.shared.compact ? 12 : 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
    }
}

/// Every list of the app: the backdrop shows through its rows.
public struct GlassList<Content: View>: View {
    var content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        List { content.listRowBackground(Theme.row).listRowSeparatorTint(Theme.border) }
            .font(Onest.body)
            .environment(\.defaultMinListRowHeight, Look.shared.compact ? 36 : 44)
            .contentMargins(.top, 6, for: .scrollContent)
            .listSectionSpacing(Look.shared.compact ? 14 : 20)
            .scrollContentBackground(.hidden)
            .background { Backdrop() }
    }
}

public struct Part<Content: View>: View {
    var title: String?
    var footer: String?
    var content: Content
    public init(_ title: String? = nil, footer: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content()
    }

    public var body: some View {
        Section { content } header: {
            if let title { Text(title).font(Onest.subheadline.weight(.semibold)).foregroundStyle(Theme.text2).textCase(nil) }
        } footer: {
            if let footer { Text(footer).font(Onest.caption).foregroundStyle(Theme.text3) }
        }
    }
}

public struct ValueRow: View {
    var title: String
    var value: String
    public init(_ title: String, _ value: String) { self.title = title; self.value = value }
    public var body: some View {
        LabeledContent { Text(value).foregroundStyle(Theme.text2).multilineTextAlignment(.trailing) } label: { Text(title) }
            .accessibilityElement(children: .combine)
    }
}

/// A small word on a tinted capsule.
public struct Pill: View {
    var text: String
    var icon: Icon?
    var color: Color
    public init(_ text: String, _ icon: Icon? = nil, color: Color = Theme.text2) { self.text = text; self.icon = icon; self.color = color }
    public var body: some View {
        HStack(spacing: 4) {
            if let icon { IconView(icon, size: 13, relativeTo: .caption) }
            Text(text).lineLimit(1)
        }
        .font(Onest.caption.weight(.semibold))
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(color.opacity(0.13), in: .capsule)
        .accessibilityElement(children: .combine)
    }
}

/// Icon and words side by side, quiet: a row's second line.
public struct Meta: View {
    var icon: Icon?
    var text: String
    public init(_ text: String, _ icon: Icon? = nil) { self.text = text; self.icon = icon }
    public var body: some View {
        HStack(spacing: 4) {
            if let icon { IconView(icon, size: 14, relativeTo: .caption) }
            Text(text).lineLimit(1)
        }
        .font(Onest.caption)
        .foregroundStyle(Theme.text2)
        .accessibilityElement(children: .combine)
    }
}

// MARK: buttons

public extension View {
    /// The app's ordinary button: the system's glass at the system's sizes.
    func glassButton(_ size: ControlSize = .regular, bad: Bool = false) -> some View {
        buttonStyle(.glass).controlSize(size).buttonBorderShape(.capsule).labelStyle(TightLabelStyle())
            .font((size == .small ? Onest.footnote : Onest.subheadline).weight(.medium))
            .foregroundStyle(bad ? Theme.bad : Theme.text)
    }

    /// The one button a screen is for.
    func mainButton(_ size: ControlSize = .large) -> some View {
        buttonStyle(.glassProminent).controlSize(size).buttonBorderShape(.capsule).labelStyle(TightLabelStyle())
            .font((size == .large ? Onest.body : Onest.subheadline).weight(.semibold))
            .tint(Theme.fill)
    }

    /// What a vertical `ScrollView` holds: exactly as wide as what is seen of it, or one long line would let the whole
    /// page move sideways under a finger.
    func page(_ maxWidth: CGFloat = 760) -> some View {
        frame(minWidth: 0, maxWidth: maxWidth).frame(minWidth: 0, maxWidth: .infinity)
    }
}

public struct CloseButton: View {
    @Environment(\.dismiss) private var dismiss
    public init() {}
    public var body: some View {
        Button(role: .close) { dismiss() } label: { Image(icon: .x) }.accessibilityLabel(T.commonClose)
    }
}

/// A sheet's tick, with a spinner while it works.
public struct ConfirmButton: View {
    var title: String
    var busy: Bool
    var action: () -> Void
    public init(_ title: String, busy: Bool = false, action: @escaping () -> Void) { self.title = title; self.busy = busy; self.action = action }
    public var body: some View {
        Button(action: action) { if busy { ProgressView() } else { Image(icon: .check) } }
            .buttonStyle(.glassProminent).tint(Theme.fill).disabled(busy).accessibilityLabel(title)
    }
}

public struct CopyButton: View {
    var text: String
    var label: String
    @State private var copied = false
    public init(_ text: String, label: String = T.commonCopy) { self.text = text; self.label = label }
    public var body: some View {
        Button {
            UIPasteboard.general.string = text
            Haptics.tap()
            copied = true
            Task { try? await Task.sleep(for: .seconds(1.6)); copied = false }
        } label: {
            IconView(copied ? .check : .copy, size: 16).foregroundStyle(copied ? Theme.ok : Theme.text3).frame(width: 34, height: 34).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(copied ? T.commonCopied : label)
    }
}

// MARK: nothing here

public struct Blank<Actions: View>: View {
    var icon: Icon
    var title: String
    var text: String?
    var actions: Actions
    public init(_ icon: Icon, _ title: String, _ text: String? = nil, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.icon = icon
        self.title = title
        self.text = text
        self.actions = actions()
    }

    public var body: some View {
        ContentUnavailableView {
            VStack(spacing: 14) {
                IconView(icon, size: 34, relativeTo: .title)
                    .foregroundStyle(Look.shared.accent.gradient)
                    .frame(width: 76, height: 76)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
                Text(title).font(Onest.title3.weight(.semibold)).foregroundStyle(Theme.text)
            }
        } description: {
            if let text { Text(text).font(Onest.subheadline).foregroundStyle(Theme.text2) }
        } actions: { actions }
        .frame(maxWidth: .infinity)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
}

/// The app's sign: a branch and its merge, the same as on the icon.
public struct Sign: View {
    var size: CGFloat
    public init(size: CGFloat = 96) { self.size = size }
    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).fill(Accent.sunset.gradient)
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).strokeBorder(.white.opacity(0.35), lineWidth: max(1, size / 80))
            Canvas { c, s in
                let k = s.width / 24
                func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }
                func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: (x - r) * k, y: (y - r) * k, width: 2 * r * k, height: 2 * r * k)) }
                let back = Path { $0.move(to: p(6, 7.6)); $0.addLine(to: p(6, 16.4)) }
                c.stroke(back, with: .color(.white.opacity(0.55)), style: .init(lineWidth: 2.3 * k, lineCap: .round))
                c.fill(dot(6, 18.6, 2.7), with: .color(.white.opacity(0.55)))
                let front = Path { $0.move(to: p(6, 7.8)); $0.addCurve(to: p(15.2, 13.6), control1: p(6, 12.4), control2: p(9.6, 13.6)) }
                c.stroke(front, with: .color(.white), style: .init(lineWidth: 2.5 * k, lineCap: .round))
                c.fill(dot(6, 5.4, 3), with: .color(.white))
                c.fill(dot(18, 13.6, 3), with: .color(.white))
            }
            .frame(width: size * 0.6, height: size * 0.6)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

public enum Haptics {
    public static var enabled = true
    public static func tap() { if enabled { UIImpactFeedbackGenerator(style: .light).impactOccurred() } }
    public static func done() { if enabled { UINotificationFeedbackGenerator().notificationOccurred(.success) } }
    public static func failed() { if enabled { UINotificationFeedbackGenerator().notificationOccurred(.error) } }
}

/// Lays its views in lines, like words: labels, reactions.
public struct Flow: Layout {
    var spacing: CGFloat
    public init(spacing: CGFloat = 6) { self.spacing = spacing }

    private func lines(_ width: CGFloat, _ views: Subviews) -> (points: [CGPoint], size: CGSize) {
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        var points: [CGPoint] = []
        for v in views {
            let s = v.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if x > 0, x + s.width > width { x = 0; y += row + spacing; row = 0 }
            points.append(CGPoint(x: x, y: y))
            x += s.width + spacing
            row = max(row, s.height)
            widest = max(widest, x - spacing)
        }
        return (points, CGSize(width: min(width, widest), height: y + row))
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { lines(proposal.width ?? .infinity, subviews).size }
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (p, v) in zip(lines(bounds.width, subviews).points, subviews) { v.place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: ProposedViewSize(width: bounds.width, height: nil)) }
    }
}
