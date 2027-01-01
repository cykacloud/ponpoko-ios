@_exported import Signs
import SwiftUI
import Texts
import UIKit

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

/// Under the last row, so that a finger that reaches for it doesn't press the tab bar.
private let underList: CGFloat = 40

/// Settings and details: the system's inset groups.
public struct Grouped<Content: View>: View {
    var glow: Color?
    var content: Content
    public init(glow: Color? = nil, @ViewBuilder content: () -> Content) { self.glow = glow; self.content = content() }

    public var body: some View {
        // left to itself a list gives a row 15 points over and under, and a row with a tile comes out taller than in Settings
        List { content.listRowInsets(.vertical, Look.shared.compact ? 6 : 10) }
            .listStyle(.insetGrouped)
            .listSectionSpacing(Look.shared.compact ? 16 : 20)
            // the system leaves 35 points of nothing under the bar
            .contentMargins(.top, 8, for: .scrollContent)
            .contentMargins(.bottom, underList, for: .scrollContent)
            .environment(\.defaultMinListRowHeight, Look.shared.compact ? 40 : 48)
            .scrollContentBackground(.hidden)
            .background { Backdrop(glow) }
    }
}

public extension View {
    /// What stands on a page's ground above its groups. A section cuts its rows by its round corners even when it has no
    /// ground of its own, so what is in them keeps away from the top.
    func pageHead() -> some View {
        listRowBackground(Color.clear).listRowSeparator(.hidden).listRowInsets(.init(top: 4, leading: 4, bottom: 8, trailing: 4))
    }
}

public extension View {
    /// The rows and the list of a stream of things, edge to edge: `Feed` is made of them.
    // a line only between rows: over the first one and under the last one it would part them from nothing
    func feedRows() -> some View { listRowInsets(.vertical, Look.shared.compact ? 6 : 10).listSectionSeparator(.hidden) }
    func feedList() -> some View { listStyle(.plain).contentMargins(.bottom, underList, for: .scrollContent) }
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
        Section { content } header: { if let title { Text(title) } } footer: { if let footer { Text(footer).fixedSize(horizontal: false, vertical: true) } }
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
        .foregroundStyle(color.ink)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.14), in: .capsule)
        .accessibilityElement(children: .combine)
    }
}

/// One line, and with the largest letters as many as the words need: what is cut there can't be read at all.
private struct Brief: ViewModifier {
    @Environment(\.dynamicTypeSize) private var type
    func body(content: Content) -> some View { content.lineLimit(type.isAccessibilitySize ? 3 : 1) }
}
public extension View { func brief() -> some View { modifier(Brief()) } }

/// Icon and words side by side, quiet: a row's second line.
public struct Meta: View {
    var icon: Icon?
    var text: String
    public init(_ text: String, _ icon: Icon? = nil) { self.text = text; self.icon = icon }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            if let icon { Image(icon: icon).imageScale(.small).accessibilityHidden(true) }
            Text(text).brief()
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}

// MARK: buttons

/// The icon of a button right by its word and of its colour: in a list a label is laid out as a row, with the icon apart
/// and tinted, and on a filled button it can't be seen.
private struct Tight: LabelStyle {
    func makeBody(configuration: Configuration) -> some View { HStack(spacing: 6) { configuration.icon.imageScale(.small); configuration.title } }
}

public extension View {
    /// An ordinary button inside content.
    func softButton(_ size: ControlSize = .regular, bad: Bool = false) -> some View {
        labelStyle(Tight()).buttonStyle(.bordered).controlSize(size).buttonBorderShape(.capsule).tint(bad ? Theme.bad : Theme.accent)
    }

    /// The one button a screen is for.
    func mainButton(_ size: ControlSize = .large) -> some View {
        labelStyle(Tight()).buttonStyle(.borderedProminent).controlSize(size).buttonBorderShape(.capsule).fontWeight(.semibold).tint(Theme.accent)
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
    public var body: some View { Button(role: .close) { dismiss() }.keyboardShortcut(.cancelAction) }
}

/// A sheet's tick, with a spinner while it works.
public struct ConfirmButton: View {
    var title: String
    var busy: Bool
    var action: () -> Void
    public init(_ title: String, busy: Bool = false, action: @escaping () -> Void) { self.title = title; self.busy = busy; self.action = action }
    public var body: some View {
        Button(role: .confirm, action: action) { if busy { ProgressView() } else { Image(icon: .check) } }.keyboardShortcut(.return, modifiers: .command).tint(Theme.accent).disabled(busy).accessibilityLabel(title)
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
                .foregroundStyle(copied ? AnyShapeStyle(Theme.ok) : AnyShapeStyle(.secondary)).reach()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(copied ? T.commonCopied : label)
        .room(36, 36)
    }
}

public extension View {
    /// What a small button shows, with the 44 points a finger needs around it.
    func reach() -> some View { frame(width: 44, height: 44).contentShape(.rect) }
    /// Such a button takes only this much room among its neighbours.
    func room(_ width: CGFloat, _ height: CGFloat) -> some View { padding(.horizontal, (width - 44) / 2).padding(.vertical, (height - 44) / 2) }
}

public extension View {
    /// Says a trouble aloud when it comes up away from what VoiceOver is reading.
    func tells(_ trouble: String?) -> some View { onChange(of: trouble) { if let trouble { AccessibilityNotification.Announcement(trouble).post() } } }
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
