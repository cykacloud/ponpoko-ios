import ActivityKit
import GitLabAPI
import Rounds
import Signs
import SwiftUI
import Texts
import WidgetKit

/// A followed pipeline on the lock screen. `button` is the one that asks the server now.
public struct RunCard<Button: View>: View {
    var about: RunActivity
    var state: RunActivity.ContentState
    var stale: Bool
    var button: Button
    public init(_ about: RunActivity, _ state: RunActivity.ContentState, stale: Bool, @ViewBuilder button: () -> Button) { self.about = about; self.state = state; self.stale = stale; self.button = button() }

    public var body: some View {
        let status = Status(state.status)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                RunMark(state, size: 40)
                VStack(alignment: .leading, spacing: 0) {
                    Text(about.hidden ? T.widgetsRunTitle : about.name).font(.headline).lineLimit(1)
                    Text(about.hidden ? status.word : [status.word, about.ref].compactMap(\.self).joined(separator: " · ")).font(.subheadline).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: 0)
                RunTime(state).font(.title2.weight(.semibold)).lineLimit(1).dynamicTypeSize(...DynamicTypeSize.xLarge).frame(maxWidth: 104, alignment: .trailing)
            }
            Stages(states: state.stages)
            HStack(spacing: 8) {
                Text(stale ? T.followAsked(time: Ago.words(state.at)) : RunLine.words(state)).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 0)
                if status.going { button }
            }
        }
        .padding(16)
    }
}

/// The ring moves by itself between looks at the server.
public struct RunMark: View {
    var state: RunActivity.ContentState
    var size: CGFloat
    public init(_ state: RunActivity.ContentState, size: CGFloat) { self.state = state; self.size = size }
    public var body: some View {
        let status = Status(state.status)
        if status.going, let start = state.start, let due = state.due {
            ProgressView(timerInterval: start...due, countsDown: false) { EmptyView() } currentValueLabel: { Image(icon: status.glyph).font(.system(size: size * 0.34, weight: .bold)).foregroundStyle(status.color) }
                .progressViewStyle(.circular).tint(status.color).frame(width: size, height: size)
        } else { RunRing(status: status, share: status.going ? state.share : 1, size: size, line: size > 30 ? 4 : 3) }
    }
}

public struct RunTime: View {
    var state: RunActivity.ContentState
    public init(_ state: RunActivity.ContentState) { self.state = state }
    public var body: some View {
        if Status(state.status).going { if let start = state.start { Text(timerInterval: start...start.addingTimeInterval(86400), countsDown: false).monospacedDigit().multilineTextAlignment(.trailing) } } else if let length = state.length { Text(Ago.length(length)).monospacedDigit() }
    }
}

public enum RunLine {
    public static func words(_ s: RunActivity.ContentState) -> String {
        guard Status(s.status).going else { return T.followJobs(all: String(s.all), done: String(s.done)) }
        guard s.start != nil else { return T.followWaiting }
        return s.stage.map { T.followStage(all: String(s.all), done: String(s.done), stage: $0) } ?? T.followJobs(all: String(s.all), done: String(s.done))
    }
}
