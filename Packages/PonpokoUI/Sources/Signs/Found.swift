import GitLabAPI
import SwiftUI
import Texts

/// What a found thing is and how it stands, as one glyph: a pipeline, a merge request, an issue.
public struct FoundMark: View {
    var item: Found.Item
    public init(_ item: Found.Item) { self.item = item }

    public var body: some View {
        if case let .word(raw) = item.value("status"), item.state == nil {
            let status = Status(raw)
            Image(icon: status.icon).foregroundStyle(status.color).accessibilityLabel(status.word)
        } else if item.isMergeRequest {
            let state = ReviewState(item.state ?? "opened", draft: item.values["draft"] == .bool(true))
            Image(icon: state.icon).foregroundStyle(state.color).accessibilityLabel(state.word)
        } else {
            let open = item.state != "closed"
            Image(icon: open ? .circleDot : .circleCheckFilled).foregroundStyle(open ? Theme.ok : Theme.merged).accessibilityLabel(open ? T.stateOpen : T.stateClosed)
        }
    }
}

public extension Found.Item {
    var isMergeRequest: Bool { reference?.hasPrefix("!") == true || address?.contains("/merge_requests/") == true }

    /// The second line of a row: what is known of who and when, short.
    var about: String {
        var out: [String] = []
        if let reference { out.append(reference) }
        if case let .text(ref) = value("ref") { out.append(Ref.short(ref)) }
        if case let .people(p) = value("assignees") { out.append(p.map(\.name).joined(separator: ", ")) } else if case let .people(p) = value("author") { out.append(p.map(\.name).joined(separator: ", ")) }
        if case let .day(d) = value("due") { out.append(T.dayUntil(day: Day.words(d))) } else if case let .moment(d) = value("updated") { out.append(Ago.words(d)) } else if case let .moment(d) = value("created") { out.append(Ago.words(d)) }
        return out.joined(separator: " · ")
    }
}
