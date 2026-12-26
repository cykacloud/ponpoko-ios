import ActivityKit
import AppIntents
import Glance
import Rounds
import Signs
import SwiftUI
import Texts
import WidgetKit

/// A followed pipeline while the app itself may not run.
struct RunLive: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RunActivity.self) { c in
            RunCard(c.attributes, c.state, stale: c.isStale) { refresh(c.attributes) }.widgetURL(c.attributes.address)
        } dynamicIsland: { c in
            let status = Status(c.state.status)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { RunMark(c.state, size: 44).padding(.leading, 4) }
                DynamicIslandExpandedRegion(.trailing) { RunTime(c.state).font(.title3.weight(.semibold)).lineLimit(1).dynamicTypeSize(...DynamicTypeSize.large).frame(maxWidth: 88, alignment: .trailing).padding(.trailing, 4) }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(c.attributes.hidden ? T.widgetsRunTitle : c.attributes.name).font(.headline).lineLimit(1)
                        Text(c.attributes.hidden ? status.word : [status.word, c.attributes.ref].compactMap(\.self).joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 12) {
                        Stages(states: c.state.stages)
                        HStack { Text(c.isStale ? T.followAsked(time: Ago.words(c.state.at)) : RunLine.words(c.state)).font(.footnote).foregroundStyle(.secondary).lineLimit(1); Spacer(minLength: 8); if status.going { refresh(c.attributes) } }
                    }
                    .padding(.top, 8)
                }
            } compactLeading: { RunMark(c.state, size: 22).padding(.leading, 2) } compactTrailing: { RunTime(c.state).font(.footnote.weight(.semibold)).lineLimit(1).dynamicTypeSize(...DynamicTypeSize.large).frame(maxWidth: 48, alignment: .trailing) } minimal: { RunMark(c.state, size: 22) }
                .widgetURL(c.attributes.address).keylineTint(status.color)
        }
    }

    private func refresh(_ a: RunActivity) -> some View {
        Button(intent: RefreshRun(a.pipeline)) { Label(T.followRefresh, .refresh).font(.footnote.weight(.semibold)) }.buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.small)
    }
}
