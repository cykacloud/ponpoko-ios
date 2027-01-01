import Design
import GitLabAPI
import SwiftUI
import Texts

// Rows that several features show.

/// One thing of a feed, laid out as a letter in Mail: where it is and when, what it is, a few quiet marks under it.
public struct FeedRow<Lead: View, Foot: View>: View {
    @Environment(\.dynamicTypeSize) private var type
    var over: String
    var date: Date?
    var title: String
    var text: String?
    var dim: Bool
    var lead: Lead
    var foot: Foot

    public init(_ title: String, over: String, date: Date? = nil, text: String? = nil, dim: Bool = false, @ViewBuilder lead: () -> Lead, @ViewBuilder foot: () -> Foot = { EmptyView() }) {
        self.title = title
        self.over = over
        self.date = date
        self.text = text
        self.dim = dim
        self.lead = lead()
        self.foot = foot()
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 12) {
            lead
            VStack(alignment: .leading, spacing: 2) {
                // with the largest letters there is no room for both in a line
                let line = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
                line {
                    Text(over).truncationMode(.middle)
                    if !type.isAccessibilitySize { Spacer(minLength: 0) }
                    if let date { Text(Ago.words(date)).layoutPriority(1) }
                }
                .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                Text(title).font(.headline).foregroundStyle(dim ? .secondary : .primary).lineLimit(type.isAccessibilitySize ? 4 : 2).multilineTextAlignment(.leading)
                if let text, !text.isEmpty { Text(text).font(.subheadline).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading) }
                foot.padding(.top, 2)
            }
        }
        .contentShape(.rect)
    }
}

public extension View {
    /// The small round mark on the corner of a picture.
    func badge(_ icon: Icon, _ color: Color, over surface: Color = Color(uiColor: .systemBackground)) -> some View {
        overlay(alignment: .bottomTrailing) {
            Image(icon: icon).font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                .frame(width: 18, height: 18).background(color, in: .circle)
                .padding(2).background(surface, in: .circle)
                .offset(x: 5, y: 5)
                .accessibilityHidden(true)
        }
    }
}

public struct BriefRow: View {
    var item: Brief
    var showsProject: Bool
    public init(_ item: Brief, showsProject: Bool = true) { self.item = item; self.showsProject = showsProject }

    private var name: String { showsProject ? "\(item.project.split(separator: "/").last ?? "") !\(item.iid)" : "!\(item.iid)" }

    public var body: some View {
        PlaceLink(item.place, web: URL(string: item.webUrl)) {
            FeedRow(item.title, over: name, date: item.updatedAt ?? item.createdAt, dim: item.draft) { Avatar(item.author, size: 40) } foot: { BriefMarks(item) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// What a merge request's list says of it besides its name: only what is out of the ordinary, and how big it is.
public struct BriefMarks: View {
    var item: Brief
    public init(_ item: Brief) { self.item = item }
    public var body: some View {
        Flow(spacing: 10) {
            if item.state != "opened" || item.draft { StateMark(item.state, draft: item.draft) }
            if let pipeline = item.pipeline, item.state == "opened" { StatusMark(Status(pipeline), size: 18).font(.footnote) }
            if item.state == "opened" {
                if item.conflicts { Mark(T.mrConflicts, .alertTriangle, Theme.warn) }
                if item.approved { Mark(T.mrApproved, .approved, Theme.ok) }
            }
            if let a = item.added, let r = item.removed, a + r > 0 { Changes(a, r) }
            if item.comments > 0 { Meta(String(item.comments), .message).accessibilityLabel(T.mrComments(count: item.comments)) }
        }
    }
}

/// A coloured glyph and a word, without a capsule: many of them stand in one list.
public struct Mark: View {
    var text: String
    var icon: Icon
    var color: Color
    public init(_ text: String, _ icon: Icon, _ color: Color) { self.text = text; self.icon = icon; self.color = color }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) { Image(icon: icon).imageScale(.small).foregroundStyle(color); Text(text).foregroundStyle(.secondary).brief() }
            .font(.footnote).accessibilityElement(children: .combine)
    }
}

public struct StateMark: View {
    var state: String
    var draft: Bool
    public init(_ state: String, draft: Bool = false) { self.state = state; self.draft = draft }
    public var body: some View {
        let s = ReviewState(state, draft: draft)
        Mark(s.word, s.icon, s.color)
    }
}

extension GitLabAPI.Label { var key: String { name } }

/// +12 −3
public struct Changes: View {
    var added: Int
    var removed: Int
    public init(_ added: Int, _ removed: Int) { self.added = added; self.removed = removed }
    public var body: some View {
        HStack(spacing: 4) {
            Text("+\(added.formatted(.number.locale(T.locale)))").foregroundStyle(Theme.ok.ink)
            Text("−\(removed.formatted(.number.locale(T.locale)))").foregroundStyle(Theme.bad.ink)
        }
        .font(.footnote.weight(.medium).monospacedDigit())
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(T.mrChanges(added: String(added), removed: String(removed)))
    }
}

public struct IssueRow: View {
    var issue: Issue
    var showsProject: Bool
    public init(_ issue: Issue, showsProject: Bool = true) { self.issue = issue; self.showsProject = showsProject }

    private var path: String { issue.path }
    private var open: Bool { issue.state == "opened" }

    public var body: some View {
        PlaceLink(.issue(ProjectID(path: path), issue.iid), web: URL(string: issue.webUrl)) {
            FeedRow(issue.title, over: showsProject ? "\(path.split(separator: "/").last ?? "") #\(issue.iid)" : "#\(issue.iid)", date: issue.updatedAt ?? issue.createdAt, dim: !open) {
                IssueMark(issue)
            } foot: {
                HStack(alignment: .bottom, spacing: 8) {
                    Flow(spacing: 8) {
                        if issue.confidential == true { Mark(T.issueConfidential, .eyeOff, Theme.warn) }
                        if let due = issue.dueDate { Mark(Day.words(due), .calendar, Day.isPast(due) && open ? Theme.bad : .secondary) }
                        if let n = issue.userNotesCount, n > 0 { Meta(String(n), .message) }
                        ForEach((issue.labels ?? []).prefix(3), id: \.key) { LabelChip($0) }
                    }
                    if let people = issue.assignees, !people.isEmpty { Spacer(minLength: 0); Faces(people, size: 22) }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// An epic in a group's list.
public struct EpicRow: View {
    var epic: Epic
    var group: String
    public init(_ epic: Epic, group: String) { self.epic = epic; self.group = group }
    public var body: some View {
        let home = epic.group ?? group, open = epic.state == "opened"
        PlaceLink(.epic(home, epic.iid), web: URL(string: epic.webUrl)) {
            FeedRow(epic.title, over: home == group ? "&\(epic.iid)" : "\(home.split(separator: "/").last ?? "") &\(epic.iid)", date: epic.updatedAt ?? epic.createdAt, dim: !open) {
                IconView(open ? .epic : .circleCheckFilled, size: 26).foregroundStyle(open ? .orange : Theme.merged).accessibilityHidden(false).accessibilityLabel(open ? T.stateOpen : T.stateClosed)
            } foot: {
                Flow(spacing: 8) {
                    if let span = Day.span(epic.startDate, epic.dueDate) { Mark(span, .calendar, epic.dueDate.map(Day.isPast) == true && open ? Theme.bad : .secondary) }
                    ForEach((epic.labels ?? []).prefix(3), id: \.key) { LabelChip($0) }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The head of a project's, a group's or a person's page: the picture beside the name, and over it when the letters are large.
public struct PageTop<Lead: View, Under: View>: View {
    @Environment(\.dynamicTypeSize) private var type
    var title: String
    var lead: Lead
    var under: Under
    public init(_ title: String, @ViewBuilder lead: () -> Lead, @ViewBuilder under: () -> Under) { self.title = title; self.lead = lead(); self.under = under() }
    public var body: some View {
        let line = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16)) : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
        line {
            // the picture is large as it is
            lead.dynamicTypeSize(...DynamicTypeSize.large)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title2.weight(.bold)).lineLimit(type.isAccessibilitySize ? 6 : 3).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                under
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A row with a picture on the left, a name and a line under it.
public struct NamedRow<Lead: View, Trail: View>: View {
    @Environment(\.dynamicTypeSize) private var type
    var title: String
    var text: String
    var lead: Lead
    var trail: Trail
    public init(_ title: String, _ text: String, @ViewBuilder lead: () -> Lead, @ViewBuilder trail: () -> Trail = { EmptyView() }) { self.title = title; self.text = text; self.lead = lead(); self.trail = trail() }
    public var body: some View {
        HStack(spacing: 12) {
            lead
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body).foregroundStyle(.primary).lineLimit(type.isAccessibilitySize ? 3 : 1)
                if !text.isEmpty { Text(text).font(.subheadline).foregroundStyle(.secondary).lineLimit(type.isAccessibilitySize ? 2 : 1) }
                if type.isAccessibilitySize { trail }
            }
            Spacer(minLength: 0)
            if !type.isAccessibilitySize { trail }
        }
        .contentShape(.rect)
    }
}

public struct ProjectRow: View {
    var project: Project
    public init(_ project: Project) { self.project = project }
    public var body: some View {
        PlaceLink(.project(ProjectID(path: project.pathWithNamespace)), web: URL(string: project.webUrl)) {
            NamedRow(project.name, project.namespace?.fullPath ?? project.pathWithNamespace) { Avatar(project.name, project.avatarUrl, size: 44, square: true) } trail: {
                HStack(spacing: 6) {
                    if project.archived == true { Image(icon: .archive) }
                    if project.visibility == "private" { Image(icon: .lock).accessibilityLabel(T.projectPrivate) }
                    if let date = project.lastActivityAt { Text(Ago.words(date)).lineLimit(1) }
                }
                .font(.subheadline).imageScale(.small).foregroundStyle(.secondary)
            }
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

    private var line: String {
        let status = Status(pipeline.status)
        let ref = pipeline.ref.map(Ref.short)
        let words = name != nil || pipeline.name != nil ? [status.word, ref] : [ref, String(pipeline.sha.prefix(8))]
        return words.compactMap { $0 }.joined(separator: " · ")
    }

    public var body: some View {
        let status = Status(pipeline.status)
        PlaceLink(.pipeline(ProjectID(path: project), pipeline.id), web: pipeline.webUrl.flatMap(URL.init(string:))) {
            NamedRow(name ?? pipeline.name ?? status.word, line) { StatusMark(status, size: 30) } trail: {
                Trail {
                    if let date = pipeline.createdAt { Text(Ago.words(date)).lineLimit(1) }
                    if let length = pipeline.duration { Text(Ago.length(length)).monospacedDigit() }
                }
                .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

public struct CommitRow: View {
    @Environment(\.dynamicTypeSize) private var type
    var commit: Commit
    var project: ProjectID
    public init(_ commit: Commit, project: ProjectID) { self.commit = commit; self.project = project }
    private var date: Date? { commit.authoredDate ?? commit.createdAt }
    public var body: some View {
        PlaceLink(.commit(project, commit.id), web: commit.webUrl.flatMap(URL.init(string:))) {
            // the words have the whole width, who and when stand under them
            VStack(alignment: .leading, spacing: 4) {
                Text(commit.title ?? commit.id).font(.body).foregroundStyle(.primary).lineLimit(3).multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    AuthorPicture(commit, in: project, size: 20)
                    Text(commit.authorName ?? "").lineLimit(1)
                    if !type.isAccessibilitySize {
                        if let date { Text("· " + Ago.words(date)).lineLimit(1).layoutPriority(1) }
                        Spacer(minLength: 8)
                        Text(commit.shortId ?? String(commit.id.prefix(8))).font(Mono.footnote).lineLimit(1).layoutPriority(1)
                    }
                }
                .font(.subheadline).foregroundStyle(.secondary)
                // the largest letters leave room for the name alone
                if type.isAccessibilitySize, let date { Text(Ago.words(date)).font(.subheadline).foregroundStyle(.secondary) }
            }
            .contentShape(.rect)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A way to one of a project's lists, as a row of Settings.
public struct DoorRow: View {
    var title: String
    var icon: Icon
    var color: Color
    var value: String?
    var place: Place
    public init(_ title: String, _ icon: Icon, _ color: Color, value: String? = nil, to place: Place) { self.title = title; self.icon = icon; self.color = color; self.value = value; self.place = place }
    public var body: some View { NavigationLink(value: place) { TileLabel(title, icon, color, value: value) } }
}

/// What a row of Settings holds: a tile, a name, a value.
public struct TileLabel: View {
    var title: String
    var icon: Icon
    var color: Color
    var value: String?
    public init(_ title: String, _ icon: Icon, _ color: Color, value: String? = nil) { self.title = title; self.icon = icon; self.color = color; self.value = value }
    public var body: some View {
        TileRow(title, icon, color) { if let value { Text(value).lineLimit(1).truncationMode(.middle) } }
    }
}

/// The same with whatever tells what is chosen: words, faces.
public struct TileRow<Value: View>: View {
    @Environment(\.dynamicTypeSize) private var type
    var title: String
    var icon: Icon
    var color: Color
    var value: Value
    public init(_ title: String, _ icon: Icon, _ color: Color, @ViewBuilder value: () -> Value) { self.title = title; self.icon = icon; self.color = color; self.value = value() }
    public var body: some View {
        HStack(spacing: 16) {
            IconTile(icon, color)
            // the largest letters leave no room for two in a line
            let line = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 16))
            line {
                Text(title).foregroundStyle(.primary)
                if !type.isAccessibilitySize { Spacer(minLength: 0) }
                value.foregroundStyle(.secondary)
            }
            if type.isAccessibilitySize { Spacer(minLength: 0) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One of two to four short words: the system's segments.
public struct Segments<Value: Hashable>: View {
    var options: [(Value, String)]
    @Binding var selection: Value
    public init(_ selection: Binding<Value>, _ options: [(Value, String)]) { _selection = selection; self.options = options }
    public var body: some View {
        Picker("", selection: $selection) { ForEach(options, id: \.0) { Text($0.1).tag($0.0) } }
            .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 560).padding(.horizontal, 16)
    }
}

/// Mail's categories: the chosen one says its name, the others are their icons.
public struct Categories<Value: Hashable>: View {
    public struct Option: Identifiable {
        var value: Value
        var title: String
        var icon: Icon
        var color: Color
        var count: Int?
        public var id: Value { value }
        public init(_ value: Value, _ title: String, _ icon: Icon, _ color: Color = Theme.accent, count: Int? = nil) { self.value = value; self.title = title; self.icon = icon; self.color = color; self.count = count }
    }
    @Environment(\.dynamicTypeSize) private var type
    var options: [Option]
    @Binding var selection: Value
    public init(_ selection: Binding<Value>, _ options: [Option]) { _selection = selection; self.options = options }

    public var body: some View {
        if type.isAccessibilitySize { ScrollView(.horizontal) { row }.scrollIndicators(.hidden) } else { row.frame(maxWidth: 560) }
    }

    private var row: some View {
        HStack(spacing: 8) {
            ForEach(options) { o in
                let on = o.value == selection
                Button { if !on { Haptics.tap(); withAnimation(.snappy(duration: 0.28)) { selection = o.value } } } label: {
                    HStack(spacing: 6) {
                        Image(icon: o.icon).font(.system(size: 15, weight: .semibold))
                        if on {
                            Text(o.title).font(.subheadline.weight(.semibold)).lineLimit(1).transition(.opacity)
                            if let n = o.count, n > 0 { Text(n.formatted(.number.locale(T.locale))).font(.subheadline.weight(.semibold)).monospacedDigit() }
                        }
                    }
                    .foregroundStyle(on ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                    .padding(.horizontal, on || type.isAccessibilitySize ? 16 : 4)
                    .frame(maxWidth: on ? nil : .infinity, minHeight: 40)
                    .fixedSize(horizontal: on, vertical: false)
                    .background(on ? AnyShapeStyle(o.color.deep) : AnyShapeStyle(Color(uiColor: .secondarySystemFill)), in: .capsule)
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(o.title).accessibilityValue(o.count.map(String.init) ?? "").accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, 16)
    }
}

public extension View {
    /// What chooses the list's part stays over it, and the list goes under, out of sight: rows that shine through a title and
    /// the clock are only in the way.
    func topBar(@ViewBuilder _ bar: () -> some View) -> some View { safeAreaBar(edge: .top) { bar().padding(.bottom, 8) }.scrollEdgeEffectStyle(.hard, for: .top) }

    /// A search field that stays. One that hides as the list moves changes the height of the bar, the list jumps after it, and
    /// near the top the two never come to rest.
    func finds(_ text: Binding<String>, _ prompt: String? = nil) -> some View { searchable(text: text, placement: .navigationBarDrawer(displayMode: .always), prompt: prompt.map(Text.init(verbatim:))) }

    /// A screen of the app: its name in the bar.
    func screen(_ title: String, large: Bool = false, under: String? = nil) -> some View { modifier(Titled(title: title, large: large, under: under)) }

    /// A page that has its name in large letters of its own: the bar takes it over when they have gone up. The name is there
    /// all the time for the list of screens behind the back button.
    func page(named title: String) -> some View { modifier(Headed(title: title)) }

    /// A screen with buttons of its own at the foot: on a phone two bars, one over another, would take a third of it.
    func ownBar() -> some View { modifier(OwnBar()) }
}

/// Something somebody did.
public struct EventRow: View {
    @Environment(Session.self) private var session
    @Environment(\.dynamicTypeSize) private var type
    var event: Event
    var showsAuthor: Bool
    public init(_ event: Event, showsAuthor: Bool = false) { self.event = event; self.showsAuthor = showsAuthor }

    public var body: some View {
        if let place { NavigationLink(value: place) { row }.accessibilityElement(children: .combine) } else { row.accessibilityElement(children: .combine) }
    }

    private var row: some View {
        HStack(alignment: .top, spacing: 12) {
            IconDisc(icon.0, icon.1, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                let line = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
                line {
                    Text(showsAuthor ? "\(event.author?.name ?? "") · \(phrase)" : phrase).lineLimit(type.isAccessibilitySize ? 3 : 1)
                    if !type.isAccessibilitySize { Spacer(minLength: 8) }
                    Text(Ago.words(event.createdAt)).lineLimit(1).layoutPriority(1)
                }
                .font(.subheadline).foregroundStyle(.secondary)
                if let title { Text(title).font(.body).foregroundStyle(.primary).lineLimit(2).multilineTextAlignment(.leading) }
            }
        }
        .contentShape(.rect)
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

    private var icon: (Icon, Color) {
        if event.pushData != nil { return (.gitCommit, .indigo) }
        return switch event.actionName {
        case "commented on": (.message, .blue)
        case "accepted", "merged": (.gitMerge, .purple)
        case "approved": (.check, .green)
        case "closed": (.check, .purple)
        case "opened", "created": event.targetType == "MergeRequest" ? (.gitPullRequest, .green) : (.circleDot, .green)
        default: (.activity, .gray)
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

private struct Titled: ViewModifier {
    @Environment(\.pushed) private var pushed
    @Environment(Router.self) private var router: Router?
    var title: String
    var large: Bool
    var under: String?
    func body(content: Content) -> some View {
        let named = content.navigationTitle(title).toolbarTitleDisplayMode(.inline)
        if large, !pushed {
            // the system's own large title shrinks as the list moves; this one stays as it is. The name above is for the
            // list of screens behind the back button
            named.toolbar(removing: .title).toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).font(.title.weight(.bold)).accessibilityAddTraits(.isHeader)
                        if let under { Text(under).font(.footnote).foregroundStyle(.secondary) }
                    }
                    .lineLimit(1).fixedSize()
                }
                .sharedBackgroundVisibility(.hidden)
            }
            // rows go under a title that stays, and it has to be read over them
            .scrollEdgeEffectStyle(.hard, for: .top)
        } else if let under { named.navigationSubtitle(under) } else { named }
    }
}

private struct Headed: ViewModifier {
    @State private var passed = false
    var title: String
    func body(content: Content) -> some View {
        content.navigationTitle(title).toolbarTitleDisplayMode(.inline)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 96 } action: { _, now in withAnimation(.easeOut(duration: 0.2)) { passed = now } }
            .toolbar { ToolbarItem(placement: .principal) { Text(title).font(.headline).lineLimit(1).opacity(passed ? 1 : 0).accessibilityHidden(!passed) } }
    }
}

private struct OwnBar: ViewModifier {
    @Environment(\.horizontalSizeClass) private var width
    func body(content: Content) -> some View { content.toolbarVisibility(width == .compact ? .hidden : .automatic, for: .tabBar).scrollEdgeEffectStyle(.hard, for: .bottom) }
}

/// Words found in a file, with the lines around them.
public struct FoundRow: View {
    var found: FoundCode
    var project: ProjectID
    public init(_ found: FoundCode, project: ProjectID? = nil) { self.found = found; self.project = project ?? ProjectID(found.projectId ?? 0) }
    public var body: some View {
        NavigationLink(value: Place.file(project, ref: found.ref ?? "HEAD", path: found.path, line: found.startline)) {
            VStack(alignment: .leading, spacing: 4) {
                Text(found.path).font(.subheadline).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head)
                Text(found.data.trimmingCharacters(in: .newlines)).font(Mono.caption).foregroundStyle(.primary).lineLimit(4)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Two short lines at the end of a row. With large letters the end of a row stands under its name, and they start from the left.
public struct Trail<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var type
    @ViewBuilder var content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View { VStack(alignment: type.isAccessibilitySize ? .leading : .trailing, spacing: 2) { content } }
}
