import Rounds
import Signs
import SwiftUI
import Texts
import WidgetKit

/// The grid of days: a column is a week, and a day is the stronger the more was done on it.
public struct DaysGrid: View {
    @Environment(\.widgetRenderingMode) private var mode
    var days: Days
    var tint: Color
    var now: Date
    public init(_ days: Days, tint: Color, now: Date = .now) { self.days = days; self.tint = tint; self.now = now }

    nonisolated static let gap: CGFloat = 4

    public nonisolated static func weeks(_ size: CGSize) -> Int { let side = (size.height - 6 * gap) / 7; return max(1, Int((size.width + gap) / (side + gap))) }

    public var body: some View {
        Canvas { context, size in
            let side = (size.height - 6 * Self.gap) / 7, weeks = Self.weeks(size)
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .gmt
            calendar.firstWeekday = Calendar.current.firstWeekday
            // the days are the server's, and so is today
            let today = calendar.startOfDay(for: now), row = (calendar.component(.weekday, from: today) - calendar.firstWeekday + 7) % 7
            let first = calendar.date(byAdding: .day, value: -(weeks - 1) * 7 - row, to: today)!
            let left = size.width - CGFloat(weeks) * (side + Self.gap) + Self.gap
            for i in 0...((weeks - 1) * 7 + row) {
                let day = calendar.date(byAdding: .day, value: i, to: first)!.formatted(.iso8601.year().month().day())
                let level = days.level(day), rect = CGRect(x: left + CGFloat(i / 7) * (side + Self.gap), y: CGFloat(i % 7) * (side + Self.gap), width: side, height: side)
                let color: Color = level == 0 ? (mode == .fullColor ? Color(uiColor: .tertiarySystemFill) : .primary.opacity(0.12)) : tint.opacity([0, 0.3, 0.52, 0.76, 1][level])
                context.fill(Path(roundedRect: rect, cornerRadius: side * 0.26, style: .continuous), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}

public struct DaysGlance: View {
    @Family private var family
    var sight: Sight<Days>
    var now: Date
    public init(_ sight: Sight<Days>, now: Date = .now) { self.sight = sight; self.now = now }

    public var body: some View {
        if let days = sight.value {
            let today = days.total(1, now: now)
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if family == .systemSmall {
                        Text(String(today)).font(.title2.weight(.semibold)).monospacedDigit().contentTransition(.numericText())
                        Text(T.widgetsDaysToday).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    } else {
                        Head(title: T.widgetsDaysTitle, icon: .activity, color: sight.tint, who: sight.who, old: sight.old)
                        Text(String(today)).font(.subheadline.weight(.semibold)).monospacedDigit()
                        Text(T.widgetsDaysToday).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                DaysGrid(days, tint: sight.tint, now: now).widgetAccentable()
            }
            .widgetURL(sight.section(.activity))
            .accessibilityElement(children: .ignore).accessibilityLabel(T.widgetsDaysTitle)
            .accessibilityValue("\(T.widgetsDaysCount(count: today)) \(T.widgetsDaysToday), \(T.homeWeekText): \(days.total(7, now: now))")
        } else { Word(sight.trouble ?? .offline) }
    }
}
