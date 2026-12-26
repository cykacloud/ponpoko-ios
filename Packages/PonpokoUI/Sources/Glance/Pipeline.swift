import GitLabAPI
import Rounds
import Signs
import SwiftUI
import Texts
import WidgetKit

/// A pipeline as a ring: how much is behind, and what went wrong in red.
struct RunRing: View {
    var status: Status
    var share: Double
    var size: CGFloat
    var line: CGFloat = 6
    var body: some View {
        ZStack {
            Circle().stroke(status.color.opacity(0.2), lineWidth: line)
            Circle().trim(from: 0, to: share).stroke(status.color, style: .init(lineWidth: line, lineCap: .round)).rotationEffect(.degrees(-90)).widgetAccentable()
            Image(icon: status.glyph).font(.system(size: size * 0.32, weight: .bold)).foregroundStyle(status.color).widgetAccentable()
        }
        .padding(line / 2).frame(width: size, height: size).accessibilityHidden(true)
    }
}

extension Status {
    /// Without a circle of its own: it stands in one.
    var glyph: Icon {
        switch raw {
        case "success": .check
        case "failed": .x
        case "running", "preparing": .playerPlay
        case "manual": .playerPlay
        case "skipped": .playerSkipForward
        case "canceled", "canceling": .playerStop
        default: .hourglass
        }
    }
}

/// Stages as a row of short bars.
public struct Stages: View {
    var states: [String]
    public init(states: [String]) { self.states = states }
    public var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(states.prefix(12).enumerated()), id: \.offset) { _, s in
                Capsule().fill(["created", "manual", "skipped", "canceled"].contains(s) ? AnyShapeStyle(.quaternary) : AnyShapeStyle(Status(s).color)).frame(height: 4)
            }
        }
        .accessibilityHidden(true)
    }
}

public struct RunGlance: View {
    @Family private var family
    var sight: Sight<Run?>
    var now: Date
    public init(_ sight: Sight<Run?>, now: Date = .now) { self.sight = sight; self.now = now }

    public var body: some View {
        if let found = sight.value {
            if let run = found { shown(run).widgetURL(sight.page("\(run.project)/-/pipelines/\(run.flow.pipeline.id)".rooted(sight.server))) } else { Word(T.widgetsRunNone, .rocket) }
        } else { Word(sight.trouble ?? .offline) }
    }

    @ViewBuilder private func shown(_ run: Run) -> some View {
        let status = Status(run.flow.pipeline.status), share = run.flow.share(typical: run.typical, now: now)
        let name = sight.hidden ? T.widgetsRunTitle : run.name, ref = sight.hidden ? nil : run.flow.pipeline.ref.map(Ref.short)
        switch family {
        case .accessoryCircular:
            Gauge(value: share) { Text(name) } currentValueLabel: { Image(icon: status.glyph).font(.title3.weight(.bold)) }.gaugeStyle(.accessoryCircularCapacity).widgetAccentable().accessibilityLabel(name).accessibilityValue(status.word)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) { Image(icon: status.icon); Text(name).lineLimit(1) }.font(.headline).widgetAccentable()
                Text([status.word, ref].compactMap(\.self).joined(separator: " · ")).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                if run.flow.going { bar(run, share) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryInline: Label("\(name): \(status.word)", status.icon)
        case .systemSmall:
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    RunRing(status: status, share: share, size: 52)
                    Spacer(minLength: 0)
                    time(run).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
                }
                Spacer(minLength: 8)
                Text(name).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(ref ?? "").font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Text(status.word).font(.footnote.weight(.medium)).foregroundStyle(status.color).lineLimit(1).widgetAccentable().padding(.top, 4)
            }
            .accessibilityElement(children: .combine)
        default:
            HStack(spacing: 16) {
                VStack(spacing: 8) {
                    RunRing(status: status, share: share, size: 72, line: 8)
                    time(run).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .frame(width: 80)
                VStack(alignment: .leading, spacing: 0) {
                    Text(name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text([status.word, ref].compactMap(\.self).joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 8)
                    Fitting(items: run.flow.stages, most: 4, spacing: 4) { stage in
                        HStack(spacing: 8) {
                            Image(icon: Status(stage.status).icon).font(.footnote).foregroundStyle(Status(stage.status).color).widgetAccentable()
                            Text(sight.hidden ? Status(stage.status).word : stage.name).font(.footnote).lineLimit(1)
                            Spacer(minLength: 0)
                            Text(verbatim: "\(stage.jobs.count { $0.status == "success" })/\(stage.jobs.count)").font(.footnote).monospacedDigit().foregroundStyle(.tertiary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    @ViewBuilder private func bar(_ run: Run, _ share: Double) -> some View {
        if let start = run.flow.pipeline.startedAt, let due = run.flow.due(typical: run.typical, now: now) { ProgressView(timerInterval: start...due, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() } } else { ProgressView(value: share) }
    }

    /// Runs by itself while the pipeline does.
    @ViewBuilder private func time(_ run: Run) -> some View {
        if run.flow.going, let start = run.flow.pipeline.startedAt { Text(timerInterval: start...start.addingTimeInterval(86400), countsDown: false).monospacedDigit() } else if let end = run.flow.pipeline.finishedAt ?? run.flow.pipeline.createdAt { Text(Ago.words(end, now: now)) }
    }
}

private extension String {
    /// From the root of the host, also where the GitLab itself lives under a path.
    func rooted(_ server: Instance?) -> String { (server?.url.path(percentEncoded: true) ?? "") + "/" + self }
}
