import Design
import GitLabAPI
import SwiftUI
import Texts

public extension Severity {
    var words: String { switch self { case .info: T.severityInfo; case .unknown: T.incidentUnknown; case .low: T.incidentLow; case .medium: T.incidentMedium; case .high: T.incidentHigh; case .critical: T.incidentCritical } }
    /// A shape of its own for each, so that none is told by its colour alone.
    var icon: Icon { switch self { case .info: .infoCircle; case .unknown: .circleDashed; case .low: .arrowDown; case .medium: .circleMinus; case .high: .alertTriangle; case .critical: .alertCircle } }
    var color: Color { switch self { case .info, .unknown: .gray; case .low: .blue; case .medium: .yellow; case .high: .orange; case .critical: .red } }
}

/// How much of each kind there is, as the storage of an iPhone is drawn: one thin bar in parts, and under it their names.
public struct Shares<Kind: Hashable>: View {
    public struct Item: Identifiable {
        public var id: Kind
        var title: String
        var icon: Icon
        var color: Color
        var count: Int
        public init(_ id: Kind, _ title: String, _ icon: Icon, _ color: Color, _ count: Int) { self.id = id; self.title = title; self.icon = icon; self.color = color; self.count = count }
    }
    var items: [Item]
    var chosen: Set<Kind>
    var choose: ((Kind) -> Void)?
    public init(_ items: [Item], chosen: Set<Kind> = [], choose: ((Kind) -> Void)? = nil) { self.items = items; self.chosen = chosen; self.choose = choose }

    public var body: some View {
        let shown = items.filter { $0.count > 0 }, all = max(1, shown.reduce(0) { $0 + $1.count })
        VStack(alignment: .leading, spacing: 12) {
            GeometryReader { g in
                let room = max(0, g.size.width - CGFloat(max(0, shown.count - 1)) * 2)
                HStack(spacing: 2) { ForEach(shown) { i in Rectangle().fill(i.color).opacity(chosen.isEmpty || chosen.contains(i.id) ? 1 : 0.3).frame(width: max(4, room * CGFloat(i.count) / CGFloat(all))) } }
            }
            .frame(height: 12).clipShape(.capsule).accessibilityHidden(true)
            Flow(spacing: 16) {
                ForEach(shown) { i in
                    let on = chosen.contains(i.id)
                    Button { Haptics.tap(); choose?(i.id) } label: {
                        HStack(spacing: 4) {
                            Image(icon: i.icon).imageScale(.small).foregroundStyle(i.color)
                            Text(i.title).foregroundStyle(on ? .primary : .secondary)
                            Text(i.count.formatted(.number.locale(T.locale))).fontWeight(.semibold).monospacedDigit()
                        }
                        .font(.subheadline).padding(.vertical, 4).contentShape(.rect)
                    }
                    .buttonStyle(.plain).disabled(choose == nil)
                    .accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }
}
