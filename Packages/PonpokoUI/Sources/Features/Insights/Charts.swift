import Charts
import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

extension Insight.Period {
    /// A day, or a month of a year.
    func words(_ day: Date) -> String {
        var style: Date.FormatStyle = self == .year ? .dateTime.month(.wide).year() : .dateTime.day().month()
        style.timeZone = .gmt
        return day.formatted(style.locale(T.locale))
    }
    var step: Calendar.Component { self == .year ? .month : .day }
    var axis: Date.FormatStyle {
        var style: Date.FormatStyle = self == .year ? .dateTime.month(.abbreviated) : .dateTime.day().month()
        style.timeZone = .gmt
        return style.locale(T.locale)
    }
}

/// The server counts days from midnight in Greenwich, and a bar of another time zone would stand between two of them.
private let greenwich: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = .gmt; return c }()

/// Pipelines day by day: how many passed, failed, or came to nothing.
struct PipelinesChart: View {
    private enum End: CaseIterable {
        case passed, failed, other
        func words(_ exact: Bool) -> String { switch self { case .passed: T.insightPassed; case .failed: T.insightFailed; case .other: exact ? T.insightStopped : T.insightNotPassed } }
        var icon: Icon { switch self { case .passed: .circleCheckFilled; case .failed: .circleXFilled; case .other: .circleMinus } }
        var color: Color { switch self { case .passed: Theme.ok; case .failed: Theme.bad; case .other: Color(uiColor: .systemGray3) } }
        func count(_ b: Insight.Bar) -> Int { switch self { case .passed: b.passed; case .failed: b.failed; case .other: b.other } }
    }
    var pipelines: Insight.Pipelines
    var period: Insight.Period
    @State private var picked: Date?

    private var bar: Insight.Bar? { picked.flatMap { p in pipelines.bars.last { $0.day <= p } } }

    var body: some View {
        let p = pipelines, one = bar, all = one?.all ?? p.all, passed = one?.passed ?? p.passed
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(one.map { period.words($0.day) } ?? T.pipelinesTitle).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(all > 0 ? (Double(passed) / Double(all)).formatted(.percent.precision(.fractionLength(0)).locale(T.locale)) : "—").font(.title.weight(.semibold)).monospacedDigit().contentTransition(.numericText())
                    Text(T.insightPassedOf(count: all)).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            Chart {
                ForEach(p.bars) { b in
                    ForEach(End.allCases, id: \.self) { end in
                        if end.count(b) > 0 {
                            BarMark(x: .value("", b.day, unit: period.step, calendar: greenwich), y: .value("", end.count(b)), width: .ratio(period == .month ? 0.72 : 0.56))
                                .foregroundStyle(end.color).opacity(one == nil || one == b ? 1 : 0.3).cornerRadius(period == .month ? 2 : 4)
                                .accessibilityLabel("\(period.words(b.day)), \(end.words(p.exact))").accessibilityValue(String(end.count(b)))
                        }
                    }
                }
            }
            .chartXSelection(value: $picked)
            .chartXScale(domain: domain)
            .chartYScale(domain: 0...max(4, p.bars.map(\.all).max() ?? 0))
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) { AxisGridLine(); AxisValueLabel() } }
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: period.axis) } }
            .environment(\.timeZone, .gmt)
            .frame(height: 168)
            .sensoryFeedback(.selection, trigger: one?.id) { _, _ in Haptics.enabled }
            Flow(spacing: 16) {
                ForEach(End.allCases, id: \.self) { end in
                    let n = one.map(end.count) ?? p.bars.reduce(0) { $0 + end.count($1) }
                    if p.exact || end != .failed { HStack(spacing: 4) { Image(icon: end.icon).imageScale(.small).foregroundStyle(end.color); Text(end.words(p.exact)).foregroundStyle(.secondary); Text(n.formatted(.number.locale(T.locale))).fontWeight(.semibold).monospacedDigit().contentTransition(.numericText()) }.font(.subheadline).accessibilityElement(children: .combine) }
                }
            }
            if let usual = p.usual {
                Divider()
                ValueRow(T.insightUsual, Ago.length(usual))
                if let slow = p.slow, slow > usual { Divider(); ValueRow(T.insightSlowest, Ago.length(slow)) }
            }
        }
        .padding(.vertical, 8)
    }

    private var domain: ClosedRange<Date> {
        let first = pipelines.bars.first?.day ?? .now, last = pipelines.bars.last?.day ?? .now
        return first...(greenwich.date(byAdding: period.step, value: 1, to: last) ?? last)
    }
}

/// One of the four, with its own scale: they are counted in different things and never share an axis.
struct DoraChart: View {
    var dora: Insight.Dora
    var period: Insight.Period
    @State private var picked: Date?

    private var point: Insight.Dora.Point? { picked.flatMap { p in dora.points.min { abs($0.day.timeIntervalSince(p)) < abs($1.day.timeIntervalSince(p)) } } }

    var body: some View {
        let one = point
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(one.map { "\(title) · \(period.words($0.day))" } ?? title).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                Text(words(one?.value ?? dora.value)).font(.title2.weight(.semibold)).monospacedDigit().contentTransition(.numericText())
            }
            .accessibilityElement(children: .combine)
            if dora.points.count > 1 {
                Chart {
                    ForEach(dora.points) { p in
                        AreaMark(x: .value("", p.day), y: .value("", p.value)).foregroundStyle(Theme.accent.opacity(0.15)).accessibilityHidden(true)
                        LineMark(x: .value("", p.day), y: .value("", p.value)).foregroundStyle(Theme.accent).lineStyle(.init(lineWidth: 2)).accessibilityLabel(period.words(p.day)).accessibilityValue(words(p.value))
                    }
                    if let one {
                        RuleMark(x: .value("", one.day)).foregroundStyle(Color(uiColor: .separator)).lineStyle(.init(lineWidth: 1)).accessibilityHidden(true)
                        PointMark(x: .value("", one.day), y: .value("", one.value)).foregroundStyle(Theme.accent).symbolSize(80).accessibilityHidden(true)
                    }
                }
                .chartXSelection(value: $picked)
                .chartYAxis(.hidden)
                .chartYScale(domain: 0...max(dora.points.map(\.value).max() ?? 0, 0.0001))
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: period.axis) } }
                .environment(\.timeZone, .gmt)
                .frame(height: 88)
                .sensoryFeedback(.selection, trigger: one?.id) { _, _ in Haptics.enabled }
            }
        }
        .padding(.vertical, 8)
    }

    private var title: String { switch dora.measure { case .frequency: T.doraFrequency; case .lead: T.doraLead; case .restore: T.doraRestore; case .failures: T.doraFailures } }
    private func words(_ v: Double) -> String {
        switch dora.measure {
        case .frequency: T.doraPerDay(number: v.formatted(.number.precision(.fractionLength(0...1)).locale(T.locale)))
        case .lead, .restore: Ago.roughly(v)
        case .failures: v.formatted(.percent.precision(.fractionLength(0...1)).locale(T.locale))
        }
    }
}
