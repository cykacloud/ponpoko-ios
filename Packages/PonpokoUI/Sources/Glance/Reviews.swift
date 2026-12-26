import GitLabAPI
import Rounds
import Signs
import SwiftUI
import Texts
import WidgetKit

public struct ReviewsGlance: View {
    @Family private var family
    var sight: Sight<Reviews>
    /// The person's own ones, or those that wait for them.
    var mine: Bool
    public init(_ sight: Sight<Reviews>, mine: Bool) { self.sight = sight; self.mine = mine }

    public var body: some View {
        if let reviews = sight.value {
            let items = mine ? reviews.created : reviews.toReview, title = mine ? T.homeMine : T.reviewsToReview
            switch family {
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: 0) { Image(icon: mine ? .gitPullRequest : .eye).font(.footnote.weight(.semibold)).widgetAccentable(); Text(String(items.count)).font(.title2.weight(.semibold)).monospacedDigit() }
                }
                .accessibilityElement(children: .ignore).accessibilityLabel(title).accessibilityValue(String(items.count))
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) { Image(icon: mine ? .gitPullRequest : .eye); Text(title).lineLimit(1); Spacer(minLength: 0); Text(String(items.count)).monospacedDigit() }.font(.headline).widgetAccentable()
                    if sight.hidden { Text(T.widgetsHidden) } else if items.isEmpty { Text(mine ? T.reviewsEmptyCreated : T.reviewsEmptyReview).lineLimit(2) } else { ForEach(items.prefix(2)) { Text($0.title).lineLimit(1) } }
                }
                .font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            case .systemSmall:
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) {
                        IconDisc(mine ? .gitPullRequest : .eye, .indigo, size: 32).widgetAccentable()
                        Spacer(minLength: 0)
                        Text(String(items.count)).font(.largeTitle.weight(.semibold)).monospacedDigit().contentTransition(.numericText())
                    }
                    Spacer(minLength: 8)
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.indigo).lineLimit(1).widgetAccentable()
                    Text(items.first.map { sight.hidden ? T.widgetsHidden : $0.title } ?? (mine ? T.reviewsEmptyCreated : T.reviewsEmptyReview)).font(.footnote).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
                }
                .widgetURL(sight.section(.reviews)).accessibilityElement(children: .combine)
            default:
                VStack(alignment: .leading, spacing: 12) {
                    Head(title: title, icon: mine ? .gitPullRequest : .eye, color: .indigo, count: items.count, who: sight.who, old: sight.old)
                    if items.isEmpty { Word(mine ? T.reviewsEmptyCreated : T.reviewsEmptyReview, .checks) } else if sight.hidden { Word(T.widgetsHidden, .lock) } else {
                        Fitting(items: items, most: Line<Face, EmptyView>.most(family), spacing: Line<Face, EmptyView>.gap(family)) { row($0) }
                    }
                }
                .widgetURL(sight.section(.reviews))
            }
        } else { Word(sight.trouble ?? .offline) }
    }

    private func row(_ item: Brief) -> some View {
        Link(destination: sight.page(item.webUrl) ?? sight.section(.reviews)) {
            Line(title: item.title, text: "\(item.project.split(separator: "/").last ?? "") !\(item.iid) · \(Ago.words(item.updatedAt ?? item.createdAt))") { side in
                if mine { mark(item).frame(width: side, height: side) } else { Face(name: item.author?.name ?? "", data: item.author?.avatarUrl.flatMap { sight.faces[$0] }, size: side) }
            } trail: {
                HStack(spacing: 8) {
                    if item.conflicts { Image(icon: .alertTriangle).foregroundStyle(Theme.warn).accessibilityLabel(T.mrConflicts) } else if item.approved { Image(icon: .approved).foregroundStyle(Theme.ok).accessibilityLabel(T.mrApproved) }
                    if !mine { mark(item) }
                }
                .font(.footnote).widgetAccentable()
            }
        }
    }

    private func mark(_ item: Brief) -> some View {
        let status = item.pipeline.map(Status.init)
        return Image(icon: status?.icon ?? (item.draft ? .gitPullRequestDraft : .gitPullRequest)).font(mine ? .title3 : .footnote).foregroundStyle(status?.color ?? Theme.text3).widgetAccentable().accessibilityLabel(status?.word ?? "")
    }
}
