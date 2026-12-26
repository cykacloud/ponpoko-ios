import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// Groups that open where they stand, however deep they go: a tap on a row shows what is in it, the mark at its end leads to
/// the group's own page.
struct GroveRows: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    var node: Grove.Node
    var word = ""
    /// Tells apart the same group standing in two places of one list.
    var mark = ""
    var open: Set<String>

    var body: some View {
        ForEach(node.rows(open: open, word: word, mark: mark)) { row in
            switch row.kind {
            case let .group(g, isOpen): GroupLine(group: g, isOpen: isOpen, depth: row.depth) { toggle(g.path) }
            case let .project(p): ProjectLine(project: p, depth: row.depth)
            }
        }
    }

    private func toggle(_ path: String) {
        Haptics.tap()
        withAnimation(.snappy(duration: 0.25)) {
            var now = open
            if now.remove(path) == nil { now.insert(path) }
            session.grounds.open = now
        }
    }
}

/// How far a row stands in: past a few steps the name needs the room more.
private func step(_ depth: Int, _ type: DynamicTypeSize) -> CGFloat { CGFloat(min(depth, 5)) * (type.isAccessibilitySize ? 8 : 20) }

private struct GroupLine: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    @Environment(\.dynamicTypeSize) private var type
    var group: Grove.Node
    var isOpen: Bool
    var depth: Int
    var toggle: () -> Void

    var body: some View {
        let pinned = session.grounds.pinned.contains(group.path)
        HStack(spacing: 0) {
            Button(action: toggle) {
                HStack(spacing: 12) {
                    Image(icon: .chevronRight).font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).rotationEffect(.degrees(isOpen ? 90 : 0)).frame(width: 12)
                    Avatar(group.name, group.avatarUrl, size: 32, square: !group.isPerson)
                    Text(group.name).font(.body.weight(.medium)).foregroundStyle(.primary).lineLimit(2).multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    if !type.isAccessibilitySize { Text(String(group.count)).font(.subheadline).monospacedDigit().foregroundStyle(.secondary) }
                }
                .padding(.leading, step(depth, type))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(group.name), \(T.groveCount(count: group.count))").accessibilityHint(T.groveOpen).accessibilityAddTraits(isOpen ? [.isButton, .isSelected] : .isButton)
            Button(action: visit) { Image(icon: .infoCircle).font(.title3).foregroundStyle(Theme.accent).frame(width: 44, height: 32, alignment: .trailing).contentShape(.rect) }
                .buttonStyle(.plain).accessibilityLabel(T.grovePage(name: group.name))
        }
        .contextMenu {
            Button(action: visit) { Label(T.grovePage(name: group.name), group.isPerson ? .user : .usersGroup) }
            if !group.isPerson { Button(action: pin) { Label(pinned ? T.groveUnpin : T.grovePin, pinned ? .pinOff : .pin) } }
            if let web = group.webUrl.flatMap(URL.init(string:)) { WebActions(web) }
        }
        .swipeActions(edge: .leading) { if !group.isPerson { Button(action: pin) { Label(pinned ? T.groveUnpin : T.grovePin, pinned ? .pinOff : .pin) }.tint(.orange) } }
    }

    private func visit() { router.open(group.isPerson ? Place.user(group.path) : .group(group.path)) }

    private func pin() {
        Haptics.tap()
        withAnimation { if let i = session.grounds.pinned.firstIndex(of: group.path) { session.grounds.pinned.remove(at: i) } else { session.grounds.pinned.append(group.path) } }
    }
}

private struct ProjectLine: View {
    @Environment(\.dynamicTypeSize) private var type
    var project: Project
    var depth: Int
    var body: some View {
        PlaceLink(.project(ProjectID(path: project.pathWithNamespace)), web: URL(string: project.webUrl)) {
            HStack(spacing: 12) {
                Avatar(project.name, project.avatarUrl, size: 28, square: true)
                Text(project.name).font(.body).foregroundStyle(.primary).lineLimit(type.isAccessibilitySize ? 3 : 1)
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    if project.visibility == "private" { Image(icon: .lock).accessibilityLabel(T.projectPrivate) }
                    if !type.isAccessibilitySize, let date = project.lastActivityAt { Text(Ago.words(date)).lineLimit(1) }
                }
                .font(.subheadline).imageScale(.small).foregroundStyle(.secondary)
            }
            .padding(.leading, step(depth, type) + (depth > 0 ? 4 : 0))
        }
        .accessibilityElement(children: .combine)
    }
}

/// A path of groups, every one of them a way to that group: from the deepest place any of those above is one tap away.
struct Steps: View {
    @Environment(Router.self) private var router
    var path: String
    var isPerson = false

    var body: some View {
        let parts = path.split(separator: "/").map(String.init)
        Flow(spacing: 4) {
            ForEach(parts.indices, id: \.self) { i in
                HStack(spacing: 4) {
                    if i > 0 { Text("/").foregroundStyle(.tertiary) }
                    Button { router.open(isPerson ? Place.user(path) : .group(parts[...i].joined(separator: "/"))) } label: { Text(parts[i]).foregroundStyle(Theme.accent).padding(.vertical, 4).contentShape(.rect) }.buttonStyle(.plain)
                }
            }
        }
        .font(.subheadline).lineLimit(1)
    }
}
