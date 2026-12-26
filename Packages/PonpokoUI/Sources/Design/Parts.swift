import SwiftUI
import Texts
import UIKit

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
    init(_ title: String, _ icon: Design.Icon) { self.init(title, systemImage: icon.symbol) }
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

/// A card on the grouped ground: the system's own surface, no glass. Glass is for what floats over content.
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
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.headline).accessibilityAddTraits(.isHeader)
                    Spacer()
                    trailing
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: .rect(cornerRadius: 24, style: .continuous))
    }
}

/// Settings and details: the system's inset groups.
public struct Grouped<Content: View>: View {
    var glow: Color?
    var content: Content
    public init(glow: Color? = nil, @ViewBuilder content: () -> Content) { self.glow = glow; self.content = content() }

    public var body: some View {
        List { content }
            .listStyle(.insetGrouped)
            .environment(\.defaultMinListRowHeight, Look.shared.compact ? 40 : 52)
            .scrollContentBackground(.hidden)
            .background { Backdrop(glow) }
    }
}

public extension View {
    /// What stands on a page's ground above its groups. A section cuts its rows by its round corners even when it has no
    /// ground of its own, so what is in them keeps away from the top.
    func pageHead() -> some View {
        listRowBackground(Color.clear).listRowSeparator(.hidden).listRowInsets(.init(top: 14, leading: 4, bottom: 8, trailing: 4))
    }
}

/// A stream of things, edge to edge, as letters in Mail.
public struct Feed<Content: View>: View {
    var content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        List { content.listRowInsets(.vertical, Look.shared.compact ? 6 : 10) }
            .listStyle(.plain)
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
        Section { content } header: { if let title { Text(title) } } footer: { if let footer { Text(footer) } }
    }
}

public struct ValueRow: View {
    var title: String
    var value: String
    public init(_ title: String, _ value: String) { self.title = title; self.value = value }
    public var body: some View { LabeledContent(title, value: value).accessibilityElement(children: .combine) }
}

/// A small word on a tinted capsule.
public struct Pill: View {
    var text: String
    var icon: Icon?
    var color: Color
    public init(_ text: String, _ icon: Icon? = nil, color: Color = Theme.text2) { self.text = text; self.icon = icon; self.color = color }
    public var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(icon: icon).imageScale(.small).accessibilityHidden(true) }
            Text(text).lineLimit(1)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.14), in: .capsule)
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
            if let icon { Image(icon: icon).imageScale(.small).accessibilityHidden(true) }
            Text(text).lineLimit(1)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}

// MARK: buttons

public extension View {
    /// An ordinary button inside content.
    func softButton(_ size: ControlSize = .regular, bad: Bool = false) -> some View {
        buttonStyle(.bordered).controlSize(size).buttonBorderShape(.capsule).tint(bad ? Theme.bad : Theme.accent)
    }

    /// The one button a screen is for.
    func mainButton(_ size: ControlSize = .large) -> some View {
        buttonStyle(.borderedProminent).controlSize(size).buttonBorderShape(.capsule).fontWeight(.semibold).tint(Theme.accent)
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
    public var body: some View { Button(role: .close) { dismiss() } }
}

/// A sheet's tick, with a spinner while it works.
public struct ConfirmButton: View {
    var title: String
    var busy: Bool
    var action: () -> Void
    public init(_ title: String, busy: Bool = false, action: @escaping () -> Void) { self.title = title; self.busy = busy; self.action = action }
    public var body: some View {
        Button(role: .confirm, action: action) { if busy { ProgressView() } else { Image(icon: .check) } }.tint(Theme.accent).disabled(busy).accessibilityLabel(title)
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
            withAnimation { copied = true }
            Task { try? await Task.sleep(for: .seconds(1.6)); withAnimation { copied = false } }
        } label: {
            Image(icon: copied ? .check : .copy).font(.footnote.weight(.medium)).contentTransition(.symbolEffect(.replace))
                .foregroundStyle(copied ? AnyShapeStyle(Theme.ok) : AnyShapeStyle(.secondary)).frame(width: 36, height: 36).contentShape(.rect)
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
        ContentUnavailableView { Label(title, icon) } description: { if let text { Text(text) } } actions: { actions }
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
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
    var centered: Bool
    public init(spacing: CGFloat = 6, centered: Bool = false) { self.spacing = spacing; self.centered = centered }

    private func lines(_ width: CGFloat, _ views: Subviews) -> (points: [CGPoint], size: CGSize) {
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        var points: [CGPoint] = [], sizes: [CGSize] = []
        var first = 0
        // things of one line stand on its middle
        func end() {
            for i in first..<points.count {
                points[i].y += (row - sizes[i].height) / 2
                if centered, width.isFinite { points[i].x += max(0, width - (x - spacing)) / 2 }
            }
            first = points.count
        }
        for v in views {
            let s = v.sizeThatFits(ProposedViewSize(width: width, height: nil))
            // a width that was rounded on the way is the same width
            if x > 0, x + s.width > width + 0.5 { end(); x = 0; y += row + spacing; row = 0 }
            points.append(CGPoint(x: x, y: y))
            sizes.append(s)
            x += s.width + spacing
            row = max(row, s.height)
            widest = max(widest, x - spacing)
        }
        end()
        return (points, CGSize(width: centered && width.isFinite ? width : min(width, widest), height: y + row))
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { lines(proposal.width ?? .infinity, subviews).size }
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (p, v) in zip(lines(bounds.width, subviews).points, subviews) { v.place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: ProposedViewSize(width: bounds.width, height: nil)) }
    }
}
