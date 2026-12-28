import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// How a project or a group has been doing for a while, next to as long a while before.
public struct AnalyticsScreen: View {
    private struct Key: Hashable { var period: Insight.Period; var changes: Int; var chosen: String? }
    /// What doesn't change with the while.
    nonisolated struct Lasting: Codable, Sendable { var languages: [String: Double]; var people: [Contributor] }
    @Environment(Session.self) private var session
    var space: Space
    @State private var insight = Loaded<Insight>()
    @State private var lasting = Loaded<Lasting>()
    @State private var flow = Streaming()
    @State private var period = Insight.Period.month
    /// The while the numbers on the screen are of: another one fades them until its own come.
    @State private var shown: Insight.Period?

    public init(_ space: Space) { self.space = space }

    public var body: some View {
        Showing(insight, retry: load) { i in
            Grouped {
                OldNote(from: insight.from, failure: insight.failure)
                Section { Tiles(insight: i) }.listRowInsets(.init()).listRowBackground(Color.clear)
                if let p = i.pipelines, p.all > 0 { Section { PipelinesChart(pipelines: p, period: shown ?? period) } }
                if !i.dora.isEmpty { Part("DORA", footer: T.doraText) { ForEach(i.dora) { DoraChart(dora: $0, period: shown ?? period) } } }
                StreamPart(period: period, flow: flow)
                if !i.steps.isEmpty { Part(T.insightSlow) { ForEach(i.steps) { StepRow(step: $0, most: i.steps.compactMap(\.usual).max() ?? 1) } } }
                if let all = lasting.value {
                    if !all.languages.isEmpty { Part(T.insightLanguages) { ForEach(Self.top(all.languages), id: \.0) { name, part in Measured(title: name, value: (part / 100).formatted(.percent.precision(.fractionLength(0...1)).locale(T.locale)), part: part / 100) } } }
                    if !all.people.isEmpty { Part(T.insightPeople, footer: T.insightPeopleText) { ForEach(all.people) { p in PersonRow(person: p, most: all.people.first?.commits ?? 1) } } }
                }
            }
            .opacity(shown == period ? 1 : 0.5).animation(.default, value: shown)
            .refreshable { async let flow: Void = flow.load(space, period, session); await load(); await flow }
        }
        .topBar { Segments($period, [(.week, T.insightWeek), (.month, T.insightMonth), (.year, T.insightYear)]) }
        .screen(T.analyticsTitle)
        .sheet(item: $flow.stage) { s in if let stream = flow.whole.value?.stream { StageSheet(space: space, stream: stream, stage: s, period: period) } }
        .task(id: Key(period: period, changes: session.changes)) { await load() }
        .task(id: Key(period: period, changes: session.changes, chosen: flow.chosen)) { await flow.load(space, period, session) }
        .task {
            guard let project = space.project else { return }
            await lasting.load("lasting \(project.raw)", session) { gitlab in
                async let languages = try? gitlab.get(Calls.languages(project))
                async let people = try? gitlab.page(Calls.contributors(project), 1, size: 10).items
                return await Lasting(languages: languages ?? [:], people: people ?? [])
            }
        }
    }

    private func load() async {
        let (space, period) = (space, period)
        await insight.load("insight \(space.key) \(period.rawValue)", session) { [session] in try await $0.insight(in: space, path: session.way(to: space), period) }
        if !Task.isCancelled { shown = period }
    }

    /// The six largest; the rest of them together.
    private static func top(_ all: [String: Double]) -> [(String, Double)] {
        let sorted = all.sorted { $0.value > $1.value }
        let rest = sorted.dropFirst(6).reduce(0) { $0 + $1.value }
        return sorted.prefix(6).map { ($0.key, $0.value) } + (rest > 0 ? [(T.insightRest, rest)] : [])
    }
}

/// By how much a number has changed, green when that is for the better.
struct Growth: View {
    enum Way { case up, down }
    var growth: Double
    var better: Way?
    var body: some View {
        let up = growth > 0, still = abs(growth) < 0.01, part = abs(growth).formatted(.percent.precision(.fractionLength(0)).locale(T.locale))
        HStack(spacing: 4) {
            if !still { Image(icon: up ? .arrowUp : .arrowDown).imageScale(.small).fontWeight(.semibold) }
            Text(still ? T.insightSame : part)
        }
        .font(.footnote.weight(.medium)).foregroundStyle(still || better == nil ? AnyShapeStyle(.secondary) : (better == .up) == up ? AnyShapeStyle(Theme.ok) : AnyShapeStyle(Theme.bad))
        .accessibilityElement(children: .ignore).accessibilityLabel(still ? T.insightSame : up ? T.insightMore(part: part) : T.insightLess(part: part))
    }
}

/// Numbers with what has become of them.
private struct Tiles: View {
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.horizontalSizeClass) private var width
    var insight: Insight
    var body: some View {
        let i = insight
        VStack(spacing: 12) {
            // seven don't go in pairs: on a phone the first one then has a row to itself
            if odd { merged }
            LazyVGrid(columns: type.isAccessibilitySize ? [GridItem(.flexible())] : width == .compact ? Array(repeating: GridItem(.flexible(), spacing: 12), count: 2) : [GridItem(.adaptive(minimum: 200), spacing: 12)], spacing: 12) {
                if !odd { merged }
                if let w = i.waiting { tile(T.insightWaiting, .hourglass, .orange, w, better: .down) { Ago.roughly($0) } }
                if deploys, let d = i.deployed { tile(T.deploymentsTitle, .rocket, .green, d, better: .up, count) }
                if let l = i.lead { tile(T.insightLead, .flag, .teal, l, better: .down, days) }
                if let c = i.cycle { tile(T.insightCycle, .refresh, .cyan, c, better: .down, days) }
                tile(T.insightOpened, .circleDot, .green, i.opened, better: nil, count)
                tile(T.insightClosed, .circleCheck, .blue, i.closed, better: .up, count)
            }
        }
    }

    private var merged: some View { tile(T.insightMerged, .gitMerge, .purple, insight.merged, better: .up, count) }
    private var deploys: Bool { insight.deployed.map { $0.now > 0 || $0.before ?? 0 > 0 } ?? false }
    private var odd: Bool { width == .compact && !type.isAccessibilitySize && [insight.waiting != nil, deploys, insight.lead != nil, insight.cycle != nil].count { $0 } % 2 == 0 }

    private func count(_ n: Double) -> String { Int(n).formatted(.number.locale(T.locale)) }
    private func days(_ n: Double) -> String { Ago.roughly(n * 86400) }

    private func tile(_ title: String, _ icon: Icon, _ color: Color, _ change: Insight.Change, better: Growth.Way?, _ words: (Double) -> String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) { Image(icon: icon).foregroundStyle(color).accessibilityHidden(true); Text(title).foregroundStyle(.secondary).lineLimit(1) }.font(.subheadline.weight(.medium))
            Text(words(change.now)).font(.title2.weight(.semibold)).monospacedDigit().lineLimit(1).contentTransition(.numericText())
            if let g = change.growth { Growth(growth: g, better: better) } else { Text(verbatim: " ").font(.footnote).accessibilityHidden(true) }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: .rect(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// A name, a number, and under them how much of the most it is.
struct Measured: View {
    var title: String
    var value: String
    var part: Double
    var bad: String?
    var note: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                if let bad { Mark(bad, .circleXFilled, Theme.bad) }
                Text(value).foregroundStyle(.secondary).monospacedDigit()
            }
            GeometryReader { g in Capsule().fill(Theme.surface2).overlay(alignment: .leading) { Capsule().fill(Theme.accent).frame(width: max(4, g.size.width * min(max(part, 0), 1))) } }.frame(height: 4).accessibilityHidden(true)
            if let note { Text(note).font(.footnote).foregroundStyle(.secondary).monospacedDigit() }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

private struct StepRow: View {
    var step: Insight.Step
    var most: Double
    var body: some View {
        // one that fails once in twenty is worth a word
        Measured(title: step.name, value: step.usual.map { Ago.roughly($0) } ?? "", part: (step.usual ?? 0) / max(most, 1), bad: step.failures.flatMap { $0 >= 0.05 ? $0.formatted(.percent.precision(.fractionLength(0)).locale(T.locale)) : nil })
    }
}

private struct PersonRow: View {
    var person: Contributor
    var most: Int
    var body: some View {
        HStack(spacing: 12) {
            Avatar(person.name, nil, size: 36)
            Measured(title: person.name, value: person.commits.formatted(.number.locale(T.locale)), part: Double(person.commits) / Double(max(most, 1)))
        }
    }
}
