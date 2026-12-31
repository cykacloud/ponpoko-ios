import GitLabAPI
import Rounds
import Signs
import SwiftUI
import Texts
import Vault
import WidgetKit

/// What a question in GLQL has found, or a saved filter let through.
public struct AnswerGlance: View {
    @Family private var family
    var name: String
    /// What it is called when nothing may be told.
    var plain: String
    var icon: Icon
    var color: Color
    var door: Door?
    var sight: Sight<Found>
    public init(_ name: String, id: UUID?, _ sight: Sight<Found>) { self.name = name; plain = T.widgetsQuestionTitle; icon = .question; color = .cyan; door = id.map { .question($0, account: sight.account) }; self.sight = sight }
    public init(_ name: String, filter id: UUID?, _ sight: Sight<Found>) { self.name = name; plain = T.widgetsFilterTitle; icon = .filter; color = .blue; door = id.map { .filter($0, account: sight.account) }; self.sight = sight }

    private var home: URL { door?.url ?? sight.section(.home) }

    public var body: some View {
        if let found = sight.value {
            let title = sight.hidden ? plain : name
            switch family {
            case .accessoryCircular:
                ZStack { AccessoryWidgetBackground(); VStack(spacing: 0) { Image(icon: icon).font(.footnote.weight(.semibold)).widgetAccentable(); Text(String(found.count)).font(.title2.weight(.semibold)).monospacedDigit() } }
                    .accessibilityElement(children: .ignore).accessibilityLabel(title).accessibilityValue(String(found.count))
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) { Text(title).lineLimit(1); Spacer(minLength: 0); Text(String(found.count)).monospacedDigit() }.font(.headline).widgetAccentable()
                    if sight.hidden { Text(T.widgetsHidden) } else if found.items.isEmpty { Text(T.widgetsQuestionNone) } else { ForEach(found.items.prefix(2)) { Text($0.title).lineLimit(1) } }
                }
                .font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            case .systemSmall:
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) {
                        IconDisc(icon, color, size: 32).widgetAccentable()
                        Spacer(minLength: 0)
                        Text(String(found.count)).font(.largeTitle.weight(.semibold)).monospacedDigit().contentTransition(.numericText())
                    }
                    Spacer(minLength: 8)
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(color).lineLimit(1).widgetAccentable()
                    Text(sight.hidden ? T.widgetsHidden : found.items.first?.title ?? T.widgetsQuestionNone).font(.footnote).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
                }
                .widgetURL(home).accessibilityElement(children: .combine)
            default:
                VStack(alignment: .leading, spacing: 12) {
                    Head(title: title, icon: icon, color: color, count: found.count, who: sight.who, old: sight.old)
                    if found.items.isEmpty { Word(T.widgetsQuestionNone, .checks) } else if sight.hidden { Word(T.widgetsHidden, .lock) } else {
                        Fitting(items: found.items, most: Line<Face, EmptyView>.most(family), spacing: Line<Face, EmptyView>.gap(family)) { row($0) }
                    }
                }
                .widgetURL(home)
            }
        } else { Word(sight.trouble ?? .offline) }
    }

    private func row(_ item: Found.Item) -> some View {
        Link(destination: sight.page(item.address) ?? home) {
            Line(title: item.title, text: item.about) { FoundMark(item).font(.title3).frame(width: $0).widgetAccentable() } trail: { EmptyView() }
        }
    }
}
