import Design
import GitLabAPI
import SwiftUI
import Texts

// Rows that several features show.

public struct BriefRow: View {
    var item: Brief
    var showsProject: Bool
    public init(_ item: Brief, showsProject: Bool = true) { self.item = item; self.showsProject = showsProject }

    public var body: some View {
        PlaceLink(item.place, web: URL(string: item.webUrl)) {
            HStack(alignment: .top, spacing: 12) {
                Avatar(item.author, size: 34)
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.title).font(Onest.body.weight(.medium)).foregroundStyle(item.draft ? Theme.text2 : Theme.text).lineLimit(2)
                    HStack(spacing: 6) {
                        Text(showsProject ? "\(item.project.split(separator: "/").last ?? "")!\(item.iid)" : "!\(item.iid)").lineLimit(1)
                        Text("·")
                        Text(Ago.words(item.updatedAt ?? item.createdAt)).lineLimit(1)
                    }
                    .font(Onest.caption).foregroundStyle(Theme.text2)
                    marks
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 3)
        }
        .accessibilityElement(children: .combine)
    }

    private var marks: some View {
        Flow(spacing: 8) {
            if item.state != "opened" { StatePill(item.state) } else if item.draft { StatePill(item.state, draft: true) }
            if let pipeline = item.pipeline, item.state == "opened" { StatusMark(Status(pipeline), size: 17).frame(height: 22) }
            if item.conflicts, item.state == "opened" { Pill(T.mrConflicts, .alertTriangle, color: Theme.warn) }
            if item.approved, item.state == "opened" { Pill(T.mrApproved, .check, color: Theme.ok) }
            if item.comments > 0 { Meta(String(item.comments), .message).frame(height: 22).accessibilityLabel(T.mrComments(count: item.comments)) }
            if let a = item.added, let r = item.removed, a + r > 0 { Changes(a, r).frame(height: 22) }
            ForEach(item.labels.prefix(2), id: \.key) { LabelChip($0) }
        }
    }
}

extension GitLabAPI.Label { var key: String { name } }

/// +12 −3
public struct Changes: View {
    var added: Int
    var removed: Int
    public init(_ added: Int, _ removed: Int) { self.added = added; self.removed = removed }
    public var body: some View {
        HStack(spacing: 5) {
            Text("+\(added.formatted(.number.locale(T.locale)))").foregroundStyle(Theme.ok)
            Text("−\(removed.formatted(.number.locale(T.locale)))").foregroundStyle(Theme.bad)
        }
        .font(Mono.caption.weight(.semibold))
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(T.mrChanges(added: String(added), removed: String(removed)))
    }
}

public struct IssueRow: View {
    var issue: Issue
    var showsProject: Bool
    public init(_ issue: Issue, showsProject: Bool = true) { self.issue = issue; self.showsProject = showsProject }

    private var path: String { issue.references?.full?.split(separator: "#").first.map(String.init) ?? String(issue.projectId) }

    public var body: some View {
        PlaceLink(.issue(ProjectID(path: path), issue.iid), web: URL(string: issue.webUrl)) {
            HStack(alignment: .top, spacing: 12) {
                IconView(issue.state == "opened" ? .circleDot : .circleCheck, size: 22)
                    .foregroundStyle(issue.state == "opened" ? Theme.ok : Theme.merged)
                    .accessibilityHidden(false).accessibilityLabel(issue.state == "opened" ? T.stateOpen : T.stateClosed)
                VStack(alignment: .leading, spacing: 5) {
                    Text(issue.title).font(Onest.body.weight(.medium)).foregroundStyle(Theme.text).lineLimit(2)
                    HStack(spacing: 6) {
                        Text(showsProject ? "\(path.split(separator: "/").last ?? "")#\(issue.iid)" : "#\(issue.iid)").lineLimit(1)
                        Text("·")
                        Text(Ago.words(issue.updatedAt ?? issue.createdAt)).lineLimit(1)
                    }
                    .font(Onest.caption).foregroundStyle(Theme.text2)
                    Flow(spacing: 8) {
                        if issue.confidential == true { Pill(T.issueConfidential, .eyeOff, color: Theme.warn) }
                        if let due = issue.dueDate { Pill(Day.words(due), .calendarDue, color: Day.isPast(due) && issue.state == "opened" ? Theme.bad : Theme.text2) }
                        if let n = issue.userNotesCount, n > 0 { Meta(String(n), .message).frame(height: 22) }
                        ForEach((issue.labels ?? []).prefix(3), id: \.key) { LabelChip($0) }
                    }
                }
                Spacer(minLength: 0)
                Faces(issue.assignees ?? [])
            }
            .padding(.vertical, 3)
        }
        .accessibilityElement(children: .combine)
    }
}

public struct ProjectRow: View {
    var project: Project
    public init(_ project: Project) { self.project = project }
    public var body: some View {
        PlaceLink(.project(ProjectID(path: project.pathWithNamespace)), web: URL(string: project.webUrl)) {
            HStack(spacing: 12) {
                Avatar(project.name, project.avatarUrl, size: 40, square: true)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(project.name).font(Onest.body.weight(.medium)).foregroundStyle(Theme.text).lineLimit(1)
                        if project.visibility == "private" { IconView(.lock, size: 14, relativeTo: .caption).foregroundStyle(Theme.text3) }
                        if project.archived == true { Pill(T.projectArchived, .archive) }
                    }
                    Text(project.namespace?.fullPath ?? project.pathWithNamespace).font(Onest.caption).foregroundStyle(Theme.text2).lineLimit(1)
                }
                Spacer(minLength: 0)
                if let date = project.lastActivityAt { Text(Ago.words(date)).font(Onest.caption).foregroundStyle(Theme.text3).lineLimit(1) }
            }
            .padding(.vertical, 2)
        }
        .accessibilityElement(children: .combine)
    }
}

public struct PipelineRow: View {
    var pipeline: Pipeline
    var project: String
    /// The project's name, where pipelines of several are shown together.
    var name: String?
    public init(_ pipeline: Pipeline, project: String, name: String? = nil) { self.pipeline = pipeline; self.project = project; self.name = name }

    public var body: some View {
        let status = Status(pipeline.status)
        PlaceLink(.pipeline(ProjectID(path: project), pipeline.id), web: pipeline.webUrl.flatMap(URL.init(string:))) {
            HStack(spacing: 12) {
                StatusMark(status, size: 24)
                VStack(alignment: .leading, spacing: 3) {
                    Text(name ?? pipeline.name ?? status.word).font(Onest.body.weight(.medium)).foregroundStyle(Theme.text).lineLimit(1)
                    HStack(spacing: 8) {
                        if let ref = pipeline.ref { Meta(Ref.short(ref), ref.hasPrefix("refs/merge-requests/") ? .gitPullRequest : .gitBranch) }
                        if name != nil { Text(status.word).font(Onest.caption).foregroundStyle(status.color).lineLimit(1) } else { Meta(String(pipeline.sha.prefix(8)), .gitCommit) }
                    }
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 3) {
                    if let date = pipeline.createdAt { Text(Ago.words(date)).lineLimit(1) }
                    if let length = pipeline.duration { Text(Ago.length(length)).monospacedDigit() }
                }
                .font(Onest.caption).foregroundStyle(Theme.text3)
            }
            .padding(.vertical, 2)
        }
        .accessibilityElement(children: .combine)
    }
}

public enum Ref {
    /// `refs/merge-requests/12/head` is `!12` to a person.
    public static func short(_ ref: String) -> String {
        guard ref.hasPrefix("refs/merge-requests/") else { return ref.replacing("refs/heads/", with: "").replacing("refs/tags/", with: "") }
        return "!" + (ref.split(separator: "/").dropFirst(2).first.map(String.init) ?? "")
    }
}

public struct CommitRow: View {
    var commit: Commit
    var project: ProjectID
    public init(_ commit: Commit, project: ProjectID) { self.commit = commit; self.project = project }
    public var body: some View {
        PlaceLink(.commit(project, commit.id), web: commit.webUrl.flatMap(URL.init(string:))) {
            HStack(alignment: .top, spacing: 12) {
                Avatar(commit.authorName ?? "?", nil, size: 30)
                VStack(alignment: .leading, spacing: 3) {
                    Text(commit.title ?? commit.id).font(Onest.body).foregroundStyle(Theme.text).lineLimit(2)
                    HStack(spacing: 6) {
                        Text(commit.authorName ?? "").lineLimit(1)
                        if let date = commit.authoredDate ?? commit.createdAt { Text("·"); Text(Ago.words(date)).lineLimit(1) }
                    }
                    .font(Onest.caption).foregroundStyle(Theme.text2)
                }
                Spacer(minLength: 0)
                Text(commit.shortId ?? String(commit.id.prefix(8))).font(Mono.caption).foregroundStyle(Theme.text3)
            }
            .padding(.vertical, 2)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A way to one of a project's lists.
public struct DoorRow: View {
    var title: String
    var icon: Icon
    var color: Color
    var value: String?
    var place: Place
    public init(_ title: String, _ icon: Icon, _ color: Color, value: String? = nil, to place: Place) { self.title = title; self.icon = icon; self.color = color; self.value = value; self.place = place }
    public var body: some View {
        NavigationLink(value: place) {
            HStack(spacing: 12) {
                IconTile(icon, color)
                Text(title).foregroundStyle(Theme.text)
                Spacer(minLength: 0)
                if let value { Text(value).font(Onest.subheadline).foregroundStyle(Theme.text2) }
            }
        }
    }
}

/// One of a few, as a row of glass capsules that scrolls when it doesn't fit.
public struct Chips<Value: Hashable>: View {
    public struct Option: Identifiable {
        var value: Value
        var title: String
        var count: Int?
        public var id: Value { value }
        public init(_ value: Value, _ title: String, count: Int? = nil) { self.value = value; self.title = title; self.count = count }
    }
    var options: [Option]
    @Binding var selection: Value
    public init(_ selection: Binding<Value>, _ options: [Option]) { _selection = selection; self.options = options }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(options) { o in
                        let on = o.value == selection
                        Button { Haptics.tap(); withAnimation(.snappy) { selection = o.value } } label: {
                            HStack(spacing: 6) {
                                Text(o.title)
                                if let count = o.count, count > 0 { Text(count.formatted(.number.locale(T.locale))).foregroundStyle(on ? .white.opacity(0.75) : Theme.text3).monospacedDigit() }
                            }
                            .font(Onest.subheadline.weight(.medium))
                            .foregroundStyle(on ? .white : Theme.text)
                            .padding(.horizontal, 15)
                            .frame(minHeight: 38)
                        }
                        .buttonStyle(.plain)
                        .glassEffect(on ? .regular.tint(Theme.fill).interactive() : .regular.interactive(), in: .capsule)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
            }
        }
        .scrollClipDisabled()
    }
}

public extension View {
    /// Chips over a list: they stay on top and the list goes under them.
    func topBar(@ViewBuilder _ bar: () -> some View) -> some View { safeAreaBar(edge: .top) { bar().padding(.bottom, 6) } }

    /// A screen of the app: its name in the bar and the backdrop behind.
    func screen(_ title: String, large: Bool = false) -> some View {
        navigationTitle(title).toolbarTitleDisplayMode(large ? .inlineLarge : .inline)
    }

    /// A screen with buttons of its own at the foot: on a phone two bars, one over another, would take a third of it.
    func ownBar() -> some View { modifier(OwnBar()) }
}

/// Something somebody did.
public struct EventRow: View {
    @Environment(Session.self) private var session
    var event: Event
    var showsAuthor: Bool
    public init(_ event: Event, showsAuthor: Bool = false) { self.event = event; self.showsAuthor = showsAuthor }

    public var body: some View {
        if let place { NavigationLink(value: place) { row }.accessibilityElement(children: .combine) } else { row.accessibilityElement(children: .combine) }
    }

    private var row: some View {
        HStack(alignment: .top, spacing: 12) {
            IconView(icon, size: 19).foregroundStyle(Theme.text3).frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(showsAuthor ? "\(event.author?.name ?? "") · \(phrase)" : phrase).font(Onest.footnote).foregroundStyle(Theme.text2).lineLimit(1)
                    Spacer(minLength: 6)
                    Text(Ago.words(event.createdAt)).font(Onest.caption).foregroundStyle(Theme.text3).lineLimit(1)
                }
                if let title { Text(title).font(Onest.subheadline.weight(.medium)).foregroundStyle(Theme.text).lineLimit(2) }
            }
        }
        .padding(.vertical, 2)
    }

    private var title: String? { event.targetTitle ?? event.pushData.flatMap { $0.commitTitle ?? $0.ref } }

    private var phrase: String {
        if let push = event.pushData, let ref = push.ref {
            if event.actionName == "deleted" { return T.eventDeleted(branch: ref) }
            return push.commitCount.map { $0 > 0 } == true ? T.eventPushed(count: push.commitCount ?? 0, branch: ref) : T.eventCreatedBranch(branch: ref)
        }
        return switch event.actionName {
        case "commented on": T.eventCommented
        case "opened", "created": T.eventOpened
        case "closed": T.eventClosed
        case "accepted", "merged": T.eventMerged
        case "approved": T.eventApproved
        case "reopened": T.eventReopened
        case "joined": T.eventJoined
        default: event.actionName
        }
    }

    private var icon: Icon {
        if event.pushData != nil { return .gitCommit }
        return switch event.actionName {
        case "commented on": .message
        case "accepted", "merged": .gitMerge
        case "approved": .check
        case "closed": .circleCheck
        case "opened", "created": event.targetType == "MergeRequest" ? .gitPullRequest : .circleDot
        default: .activity
        }
    }

    private var place: Place? {
        guard let id = event.projectId.map(ProjectID.init(_:)) else { return nil }
        let type = event.note?.noteableType ?? event.targetType, iid = event.note?.noteableIid ?? event.targetIid
        if let iid, type == "MergeRequest" { return .mergeRequest(id, iid) }
        if let iid, type == "Issue" || type == "WorkItem" { return .issue(id, iid) }
        if let sha = event.pushData?.commitTo { return .commit(id, sha) }
        return .project(id)
    }
}

private struct OwnBar: ViewModifier {
    @Environment(\.horizontalSizeClass) private var width
    func body(content: Content) -> some View { content.toolbarVisibility(width == .compact ? .hidden : .automatic, for: .tabBar) }
}
