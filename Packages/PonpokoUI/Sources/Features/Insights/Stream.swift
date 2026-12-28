import Design
import GitLabAPI
import Kit
import Observation
import SwiftUI
import Texts

/// How long work stays in each step on its way to users. It loads by itself: a large project takes seconds to count it.
struct StreamPart: View {
    var period: Insight.Period
    var flow: Streaming

    var body: some View {
        // nothing has gone through a step: the project doesn't work that way
        let all = flow.streams.value ?? [], whole = flow.whole, pace = whole.value?.pace ?? [], used = pace.contains { $0.count > 0 }
        if used || all.count > 1 {
            Part(T.streamTitle, footer: period.days > ValueStream.days(period) ? T.streamHalfYear : T.streamText) {
                if all.count > 1 { Picker(selection: Binding { flow.chosen ?? all[0].id } set: { flow.chosen = $0 }) { ForEach(all) { Text($0.name).tag($0.id) } } label: { TileLabel(T.streamTitle, .chart, .indigo) } }
                if let whole = whole.value {
                    let most = pace.compactMap { $0.usual?.now }.max() ?? 1
                    ForEach(whole.stream.stages) { s in
                        Button { flow.stage = s } label: { StageRow(stage: s, pace: pace.first { $0.id == s.id }, most: most).contentShape(.rect) }.foregroundStyle(.primary)
                    }
                    .opacity(flow.shown == period && whole.stream.id == (flow.chosen ?? all.first?.id) ? 1 : 0.5).animation(.default, value: flow.shown)
                } else if let failure = whole.failure { Text(failure.words).foregroundStyle(.secondary) } else { ProgressView().frame(maxWidth: .infinity) }
            }
        }
    }
}

/// The streams of a place and how the chosen one goes. The screen holds it and asks for it: a part of a list that has
/// nothing to show is never on the screen and would never begin.
@Observable final class Streaming {
    nonisolated struct Whole: Codable, Sendable { var stream: ValueStream; var pace: [ValueStream.Pace] }
    private(set) var streams = Loaded<[ValueStream]>()
    private(set) var whole = Loaded<Whole>()
    private(set) var shown: Insight.Period?
    var chosen: String?
    /// The step that is looked into. Its sheet stands on the screen too: on a part of a list it wouldn't open.
    var stage: ValueStream.Stage?

    func load(_ space: Space, _ period: Insight.Period, _ session: Session) async {
        let chosen = chosen
        if streams.value == nil { await streams.load("streams \(space.key)", session) { [session] in try await $0.valueStreams(in: space, path: session.way(to: space)) } }
        guard let stream = streams.value?.first(where: { $0.id == chosen }) ?? streams.value?.first else { return }
        await whole.load("stream \(space.key) \(stream.id) \(period.rawValue)", session) { [session] in try await Whole(stream: stream, pace: $0.pace(of: stream, in: space, path: session.way(to: space), period)) }
        if !Task.isCancelled { shown = period }
    }
}

extension ValueStream.Stage {
    /// The six steps every GitLab begins with have names and descriptions here; those somebody has made keep their own.
    var title: String {
        switch known { case "issue": T.stageIssue; case "plan": T.stagePlan; case "code": T.stageCode; case "test": T.stageTest; case "review": T.stageReview; case "staging": T.stageStaging; default: name }
    }
    var about: String {
        switch known {
        case "issue": T.stageIssueText
        case "plan": T.stagePlanText
        case "code": T.stageCodeText
        case "test": T.stageTestText
        case "review": T.stageReviewText
        case "staging": T.stageStagingText
        default: from.isEmpty || to.isEmpty ? "" : T.streamFromTo(from: from, to: to)
        }
    }
}

private struct StageRow: View {
    var stage: ValueStream.Stage
    var pace: ValueStream.Pace?
    var most: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Measured(title: stage.title, value: pace?.usual.map { Ago.roughly($0.now) } ?? "", part: (pace?.usual?.now ?? 0) / max(most, 1))
            HStack(spacing: 12) {
                Text(pace.map { $0.count > 0 ? T.streamWent(number: Self.words($0.count)) : T.streamNothing } ?? T.streamNothing).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                Spacer(minLength: 0)
                if let g = pace?.usual?.growth { Growth(growth: g, better: .down) }
            }
            .padding(.bottom, 4)
        }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
    }
    /// The server stops counting at a round number and says one more.
    static func words(_ n: Int) -> String { n == 1001 || n == 10001 ? (n - 1).formatted(.number.locale(T.locale)) + "+" : n.formatted(.number.locale(T.locale)) }
}

/// What a step is, and what has stayed in it the longest.
struct StageSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @Environment(Router.self) private var router
    @Environment(Session.self) private var session
    var space: Space
    var stream: ValueStream
    var stage: ValueStream.Stage
    var period: Insight.Period
    @State private var pages = Pages<ValueStream.Passed>()

    var body: some View {
        NavigationStack {
            Grouped {
                Section { Text(stage.about).foregroundStyle(.secondary) }
                if stage.tells {
                    Part(T.streamLongest) {
                        ForEach(pages.items) { p in Button { open(p) } label: { row(p).contentShape(.rect) }.foregroundStyle(.primary) }
                        ListEnd(pages, retry: load) { Text(T.streamNothing).foregroundStyle(.secondary) }
                    }
                } else { Section { Text(T.streamNoList).font(.subheadline).foregroundStyle(.secondary) } }
            }
            .screen(stage.title)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
        .presentationDetents([.medium, .large])
        .task { if stage.tells { await load() } }
    }

    private func row(_ p: ValueStream.Passed) -> some View {
        let long = Text(Ago.roughly(p.seconds)).foregroundStyle(.secondary).monospacedDigit()
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            if p.merges { let s = ReviewState(p.state); IconView(s.icon, size: 20).foregroundStyle(s.color).accessibilityHidden(false).accessibilityLabel(s.word) } else { IssueMark(open: p.state == "opened", size: 20) }
            VStack(alignment: .leading, spacing: 4) {
                Text(p.title).lineLimit(type.isAccessibilitySize ? 4 : 2)
                Text(p.reference).font(.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head)
                if type.isAccessibilitySize { long }
            }
            Spacer(minLength: 0)
            if !type.isAccessibilitySize { long }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private func open(_ p: ValueStream.Passed) {
        guard let url = URL(string: p.webUrl) else { return }
        dismiss()
        if let place = Place(url: url, on: session.instance) { router.open(place) } else { UIApplication.shared.open(url) }
    }

    private func load() async {
        let (space, stream, stage, period) = (space, stream, stage, period)
        await pages.load(nil, session) { [session] in try await $0.passed(stage, of: stream, in: space, path: session.way(to: space), period, after: $1) }
    }
}
