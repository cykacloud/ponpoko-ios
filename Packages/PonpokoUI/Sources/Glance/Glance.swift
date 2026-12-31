import GitLabAPI
import Rounds
import Signs
import SwiftUI
import Texts
import Vault
import WidgetKit

/// Why a widget has nothing to show.
public enum Trouble: Hashable, Sendable {
    case noGroup, nobody, signedOut, offline, missing, refused, choose, chooseFilter, demo

    public init(_ failure: Failure?) {
        self = switch failure { case .signedOut: .signedOut; case .notFound, .forbidden: .missing; case .invalid: .refused; default: .offline }
    }
    var words: String {
        switch self { case .noGroup: T.widgetsNoGroup; case .nobody: T.widgetsNobody; case .signedOut: T.widgetsSignedOut; case .offline: T.widgetsOffline; case .missing: T.widgetsMissing; case .refused: T.widgetsRefused; case .choose: T.widgetsChoose; case .chooseFilter: T.widgetsFilterChoose; case .demo: T.widgetsDemo }
    }
    var icon: Icon { switch self { case .noGroup, .signedOut: .key; case .nobody, .demo: .user; case .offline: .wifiOff; case .missing: .moodEmpty; case .refused: .alertTriangle; case .choose: .question; case .chooseFilter: .filter } }
}

/// What one widget shows at one time: an answer, or why there is none.
public struct Sight<Value: Sendable>: Sendable {
    public var value: Value?
    public var trouble: Trouble?
    /// Whose it is, when the app has several accounts.
    public var who: String?
    public var account: UUID?
    public var server: Instance?
    public var hidden: Bool
    public var accent: String
    /// People's pictures by their addresses, small.
    public var faces: [String: Data]
    /// The answer is an old one: the server didn't say anything new.
    public var old: Date?

    public init(_ value: Value? = nil, trouble: Trouble? = nil, who: String? = nil, account: UUID? = nil, server: Instance? = nil, hidden: Bool = false, accent: String = "indigo", faces: [String: Data] = [:], old: Date? = nil) {
        self.value = value; self.trouble = trouble; self.who = who; self.account = account; self.server = server; self.hidden = hidden; self.accent = accent; self.faces = faces; self.old = old
    }

    func page(_ address: String?) -> URL? { server?.resolve(address).map { Door.page($0, account: account).url } }
    func section(_ place: Preferences.Place) -> URL { Door.section(place, account: account).url }
    var tint: Color { Accent.named(accent).color }
}

/// The name of a widget and its number, over what it holds. The same on every size.
struct Head: View {
    var title: String
    var icon: Icon
    var color: Color
    var count: Int?
    var who: String?
    var old: Date?

    var body: some View {
        HStack(spacing: 8) {
            Image(icon: icon).font(.footnote.weight(.semibold)).foregroundStyle(color).widgetAccentable()
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(color).lineLimit(1).widgetAccentable()
            if let who { Text(who).font(.footnote).foregroundStyle(.tertiary).lineLimit(1) }
            Spacer(minLength: 0)
            if let old { Image(icon: .wifiOff).font(.caption2).foregroundStyle(.tertiary).accessibilityLabel(Ago.words(old)) }
            if let count { Text(String(count)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary).contentTransition(.numericText()) }
        }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
}

/// A sentence in the middle of a widget.
struct Word: View {
    @Family private var family
    var text: String
    var icon: Icon
    init(_ text: String, _ icon: Icon) { self.text = text; self.icon = icon }
    init(_ trouble: Trouble) { self.init(trouble.words, trouble.icon) }

    var body: some View {
        switch family {
        case .accessoryCircular: ZStack { AccessoryWidgetBackground(); Image(icon: icon).font(.title3) }.accessibilityLabel(text)
        case .accessoryRectangular, .accessoryInline: Label(text, icon).font(.footnote).lineLimit(3)
        default:
            VStack(spacing: 8) {
                Image(icon: icon).font(.title2).foregroundStyle(.tertiary)
                Text(text).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).lineLimit(4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// As many rows as there is room for, however large the text is.
struct Fitting<Item: Identifiable, Row: View>: View {
    var items: [Item]
    var most: Int
    var spacing: CGFloat
    @ViewBuilder var row: (Item) -> Row

    var body: some View {
        ViewThatFits(in: .vertical) {
            ForEach(Array((1...max(1, min(most, items.count))).reversed()), id: \.self) { n in
                VStack(alignment: .leading, spacing: spacing) { ForEach(items.prefix(n)) { row($0) } }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// A row of a widget's list. Two stand in a medium one, so they are larger there.
struct Line<Lead: View, Trail: View>: View {
    @Family private var family
    var title: String
    var text: String
    /// Given the side of its square.
    @ViewBuilder var lead: (CGFloat) -> Lead
    @ViewBuilder var trail: Trail

    static func most(_ family: WidgetFamily) -> Int { family == .systemMedium ? 2 : 7 }
    static func gap(_ family: WidgetFamily) -> CGFloat { family == .systemMedium ? 12 : 8 }

    var body: some View {
        let medium = family == .systemMedium
        HStack(spacing: 12) {
            lead(medium ? 36 : 28)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font((medium ? Font.subheadline : .footnote).weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                Text(text).font(medium ? .footnote : .caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            trail
        }
    }
}

public struct Face: View {
    var name: String
    var data: Data?
    var size: CGFloat
    var square: Bool
    public init(name: String, data: Data? = nil, size: CGFloat = 28, square: Bool = false) { self.name = name; self.data = data; self.size = size; self.square = square }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: square ? size * 0.27 : size / 2, style: .continuous)
        ZStack {
            if let data, let image = UIImage(data: data) { Image(uiImage: image).resizable().widgetAccentedRenderingMode(.desaturated).scaledToFill() } else {
                Rectangle().fill(Initials.color(of: name).gradient)
                Text(Initials.of(name, one: square)).font(.system(size: size * 0.42, weight: .medium)).foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size).clipShape(shape).accessibilityHidden(true)
    }
}

public extension View {
    /// What every widget stands on.
    func ground() -> some View { containerBackground(.background, for: .widget) }
}

public extension EnvironmentValues {
    /// The shape of a widget that is drawn inside the app, where the system names none.
    @Entry var drawnFamily: WidgetFamily?
}

@propertyWrapper struct Family: DynamicProperty {
    @Environment(\.widgetFamily) private var own
    @Environment(\.drawnFamily) private var drawn
    var wrappedValue: WidgetFamily { drawn ?? own }
}
