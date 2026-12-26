import GitLabAPI
import Rounds
import Signs
import SwiftUI
import Texts
import Vault
import WidgetKit

/// The answer to a question in GLQL.
public struct AnswerGlance: View {
    @Family private var family
    var name: String
    var id: UUID?
    var sight: Sight<Found>
    public init(_ name: String, id: UUID?, _ sight: Sight<Found>) { self.name = name; self.id = id; self.sight = sight }

    private var home: URL { id.map { Door.question($0, account: sight.account).url } ?? sight.section(.home) }

    public var body: some View {
        if let found = sight.value {
            let title = sight.hidden ? T.widgetsQuestionTitle : name
            switch family {
            case .accessoryCircular:
                ZStack { AccessoryWidgetBackground(); VStack(spacing: 0) { Image(icon: .question).font(.footnote.weight(.semibold)).widgetAccentable(); Text(String(found.count)).font(.title2.weight(.semibold)).monospacedDigit() } }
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
                        IconDisc(.question, .cyan, size: 32).widgetAccentable()
                        Spacer(minLength: 0)
                        Text(String(found.count)).font(.largeTitle.weight(.semibold)).monospacedDigit().contentTransition(.numericText())
                    }
                    Spacer(minLength: 8)
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.cyan).lineLimit(1).widgetAccentable()
                    Text(sight.hidden ? T.widgetsHidden : found.items.first?.title ?? T.widgetsQuestionNone).font(.footnote).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
                }
                .widgetURL(home).accessibilityElement(children: .combine)
            default:
                VStack(alignment: .leading, spacing: 12) {
                    Head(title: title, icon: .question, color: .cyan, count: found.count, who: sight.who, old: sight.old)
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
