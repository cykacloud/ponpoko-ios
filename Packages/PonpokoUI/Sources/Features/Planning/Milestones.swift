import Charts
import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// The milestones of a project or a group, with how far each has come.
public struct MilestonesScreen: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    var space: Space
    @State private var pages = Pages<Milestone>()
    @State private var state = "active"
    @State private var search = ""
    @State private var asked = ""
    @State private var writing = false

    public init(_ space: Space) { self.space = space }
    private struct Key: Hashable { var state: String; var asked: String; var changes: Int }

    public var body: some View {
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { MilestoneRow(milestone: $0, space: space) }
            ListEnd(pages, retry: load) { Blank(.flag, asked.isEmpty ? T.milestonesEmpty : T.searchNothing) }
        }
        .refreshable { await load() }
        .looks(for: $search, prompt: T.milestonesSearch, $asked)
        .topBar { Segments($state, [("active", T.milestoneActive), ("closed", T.reviewsClosed), ("all", T.commonAll)]) }
        .screen(T.milestonesTitle)
        .toolbar { if session.canWrite { ToolbarItem { Button { writing = true } label: { Image(icon: .plus) }.accessibilityLabel(T.milestoneNew) } } }
        .sheet(isPresented: $writing) { MilestoneEditor(space: space, milestone: nil) { if let iid = $0.iid { router.open(.milestone(space, iid)) } } }
        .task(id: Key(state: state, asked: asked, changes: session.changes)) { pages.clear(); await load() }
    }

    private func load() async {
        let (space, state, asked) = (space, state, asked)
        await pages.load(asked.isEmpty ? "milestones \(space.key) \(state)" : nil, session) { [session] gitlab, after in
            let path = if let project = space.project { try await session.path(of: project) } else { space.raw }
            return try await gitlab.milestones(in: space, path: path, state: state == "all" ? nil : state, search: asked, after: after)
        }
    }
}

struct MilestoneRow: View {
    @Environment(\.dynamicTypeSize) private var type
    @Environment(Session.self) private var session
    var milestone: Milestone
    var space: Space

    var body: some View {
        let web = milestone.webUrl.flatMap(URL.init(string:)), open = milestone.state != "closed"
        // a project's list has those of its group too, and each opens where it lives
        PlaceLink(web.flatMap { Place(url: $0, on: session.instance) } ?? .milestone(space, milestone.iid ?? 0), web: web) {
            VStack(alignment: .leading, spacing: 8) {
                let line = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
                line {
                    Text(milestone.title).font(.headline).foregroundStyle(open ? .primary : .secondary).lineLimit(type.isAccessibilitySize ? 4 : 2)
                    if !type.isAccessibilitySize { Spacer(minLength: 0) }
                    if open, let left = milestone.dueDate.flatMap(Day.left) { Text(Deadline.words(left)).font(.subheadline).foregroundStyle(left < 0 ? AnyShapeStyle(Theme.bad.ink) : AnyShapeStyle(.secondary)).lineLimit(1).layoutPriority(1) }
                }
                if let all = milestone.all, all > 0 { ProgressLine(milestone.closed ?? 0, of: all) }
                line {
                    Text(Day.span(milestone.startDate, milestone.dueDate) ?? T.milestoneNoDates).lineLimit(1)
                    if !type.isAccessibilitySize { Spacer(minLength: 0) }
                    if let all = milestone.all { Text(all > 0 ? T.progressDone(all: String(all), done: String(milestone.closed ?? 0)) : T.milestoneNoIssues).monospacedDigit().lineLimit(1) }
                }
                .font(.subheadline).foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .accessibilityElement(children: .combine)
    }
}

enum Deadline {
    static func words(_ left: Int) -> String { left == 0 ? T.dayToday : left > 0 ? T.dayLeft(count: left) : T.dayLate(count: -left) }
}

/// A milestone: how much is left and whether there is time for it.
public struct MilestoneScreen: View {
    nonisolated struct Whole: Codable, Sendable { var milestone: Milestone; var issues: [Issue]; var reviews: [Brief] }
    enum Tab: Hashable { case open, closed, reviews }
    @Environment(\.dismiss) private var dismiss
    @Environment(Router.self) private var router
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    var iid: Int
    @State private var whole = Loaded<Whole>()
    @State private var tab = Tab.open
    @State private var sheet: Sheet?
    @State private var deleting = false
    private enum Sheet: String, Identifiable { case edit, issue, new; var id: String { rawValue } }

    public init(_ space: Space, _ iid: Int) { self.space = space; self.iid = iid }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            let m = whole.milestone, open = m.state != "closed"
            let done = whole.issues.count { $0.state == "closed" }
            Grouped(glow: open ? Theme.ok : Theme.merged) {
                Section {
                    OldNote(from: self.whole.from, failure: self.whole.failure)
                    header(m, open: open)
                }
                .pageHead()
                if let text = m.description, !text.allSatisfy(\.isWhitespace) { Section { ProseView(text, in: Whereabouts(project: space.project?.raw, group: space.isGroup ? space.raw : nil)).padding(.vertical, 4) } }
                if !whole.issues.isEmpty { Section { Advance(issues: whole.issues, start: m.startDate, due: m.dueDate) } }
                contents(whole, done)
            }
            .refreshable { await load() }
        }
        .screen(T.mrMilestone)
        .navigationSubtitle(space.raw.split(separator: "/").last.map(String.init) ?? "")
        .toolbar {
            if session.canWrite, whole.value != nil {
                ToolbarItem { Menu { Button { sheet = .new } label: { Label(T.issueNew, .edit) }; Button { sheet = .issue } label: { Label(T.milestoneAddIssue, .circleDot) } } label: { Image(icon: .plus) }.accessibilityLabel(T.milestoneAddIssue) }
            }
            ToolbarItem { menu }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .edit: MilestoneEditor(space: space, milestone: whole.value?.milestone) { _ in }
            case .new: NewIssue(project: space.project, group: space.isGroup ? space.raw : nil, milestone: whole.value?.milestone) { _ in }
            case .issue: IssuePicker(T.milestoneAddIssue, in: space) { await add($0) }
            }
        }
        .confirmationDialog(T.milestoneDeleteAsk, isPresented: $deleting, titleVisibility: .visible) { Button(T.commonDelete, role: .destructive) { Task { await delete() } } } message: { Text(T.milestoneDeleteText) }
        .keeping(every: 120, id: session.changes, load)
    }

    private func contents(_ whole: Whole, _ done: Int) -> some View {
        Section {
            switch tab {
            case .open: list(whole.issues.filter { $0.state == "opened" })
            case .closed: list(whole.issues.filter { $0.state != "opened" })
            case .reviews: if whole.reviews.isEmpty { nothing(T.reviewsEmptyProject) } else { ForEach(whole.reviews) { BriefRow($0, showsProject: space.isGroup) } }
            }
        } header: {
            Picker("", selection: $tab) {
                Text("\(T.reviewsOpen) \(whole.issues.count - done)").tag(Tab.open)
                Text("\(T.reviewsClosed) \(done)").tag(Tab.closed)
                Text("\(T.reviewsTab) \(whole.reviews.count)").tag(Tab.reviews)
            }
            .pickerStyle(.segmented).labelsHidden().textCase(nil).listRowInsets(.init(top: 8, leading: 0, bottom: 8, trailing: 0))
        }
    }

    @ViewBuilder private func list(_ issues: [Issue]) -> some View { if issues.isEmpty { nothing(T.issuesEmptyProject) } else { ForEach(issues) { IssueRow($0, showsProject: space.isGroup) } } }
    private func nothing(_ text: String) -> some View { Text(text).foregroundStyle(.secondary) }

    private func header(_ m: Milestone, open: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            let left = open ? m.dueDate.flatMap(Day.left) : nil
            Flow(spacing: 8) {
                open ? StatePill(T.milestoneActiveOne, .flag, Theme.ok) : StatePill(T.stateClosed, .circleCheckFilled, Theme.merged)
                if let left { StatePill(Deadline.words(left), .calendar, left < 0 ? Theme.bad : left < 3 ? Theme.warn : .gray) }
            }
            Text(m.title).font(.title.weight(.bold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            if let span = Day.span(m.startDate, m.dueDate) { Meta(span, .calendar) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var menu: some View {
        Menu {
            if let m = whole.value?.milestone {
                if let url = m.webUrl.flatMap(URL.init(string:)) { WebActions(url) }
                if session.canWrite {
                    Divider()
                    Button { sheet = .edit } label: { Label(T.commonEdit, .pencil) }
                    Button { Task { await set(["state_event": m.state == "closed" ? "activate" : "close"]) } } label: { Label(m.state == "closed" ? T.issueReopen : T.issueClose, m.state == "closed" ? .history : .checks) }
                    Button(role: .destructive) { deleting = true } label: { Label(T.milestoneDelete, .trash) }
                }
            }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    private func load() async {
        let (space, iid) = (space, iid)
        await whole.load("milestone \(space.key)%\(iid)", session) { gitlab in
            guard let m = try await gitlab.get(Calls.milestone(in: space, iid)).first else { throw Failure.notFound }
            var filter = IssueFilter(state: "all")
            filter.milestone = m.title
            async let issues = gitlab.all(Calls.issues(in: space, filter), most: 500)
            async let reviews = try? gitlab.all(Calls.mergeRequests(in: space, milestone: m.title), most: 200)
            return try await Whole(milestone: m, issues: issues, reviews: (reviews ?? []).map(Brief.init))
        }
    }

    private func set(_ fields: [String: JSON]) async {
        guard let id = whole.value?.milestone.id else { return }
        if await work.act(nil, { _ = try await session.gitlab.get(Calls.update(in: space, milestone: id, fields)) }) { session.changes += 1 }
    }

    private func add(_ issue: Issue) async -> Bool {
        guard let id = whole.value?.milestone.id, await work.act(nil, { _ = try await session.gitlab.run(Calls.update(ProjectID(issue.projectId), issue: issue.iid, ["milestone_id": .int(id)])) }) else { return false }
        session.changes += 1
        return true
    }

    private func delete() async {
        guard let id = whole.value?.milestone.id, await work.act(T.milestoneDeleted, { _ = try await session.gitlab.run(Calls.delete(in: space, milestone: id)) }) else { return }
        dismiss()
        session.changes += 1
    }
}

/// How much of a stretch of work is done, and how it went by day.
struct Advance: View {
    var issues: [Issue]
    var start: String?
    var due: String?
    var body: some View {
        let done = issues.count { $0.state == "closed" }
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text((Double(done) / Double(issues.count)).formatted(.percent.precision(.fractionLength(0)).locale(T.locale))).font(.largeTitle.weight(.semibold)).contentTransition(.numericText())
                Spacer()
                Text(T.progressDone(all: String(issues.count), done: String(done))).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            }
            ProgressLine(done, of: issues.count)
        }
        .padding(.vertical, 8)
        if let burn = Burndown(from: start, to: due, issues) { BurndownView(burn: burn).padding(.vertical, 8) }
    }
}

/// How many issues were still open at the end of each day of a milestone or an iteration.
struct Burndown {
    struct Point: Identifiable { var day: Date; var left: Int; var id: Date { day } }
    var points: [Point]
    var start: Date
    var end: Date
    var all: Int

    /// Nothing to draw without a day to be done by, or in the first two days.
    init?(from start: String?, to due: String?, _ issues: [Issue], now: Date = .now) {
        let calendar = Calendar.current
        guard let end = due.flatMap(Day.local), let first = start.flatMap(Day.local) ?? issues.map(\.createdAt).min().map(calendar.startOfDay(for:)), first < end else { return nil }
        let today = min(calendar.startOfDay(for: now), max(end, calendar.startOfDay(for: issues.compactMap(\.closedAt).max() ?? end)))
        guard let days = calendar.dateComponents([.day], from: first, to: today).day, (2...400).contains(days) else { return nil }
        (self.start, self.end) = (first, max(end, today))
        points = (0...days).compactMap { n in
            guard let day = calendar.date(byAdding: .day, value: n, to: first), let night = calendar.date(byAdding: .day, value: 1, to: day) else { return nil }
            return Point(day: day, left: issues.count { $0.createdAt < night && ($0.state == "opened" || ($0.closedAt ?? .distantPast) >= night) })
        }
        all = issues.count
        guard all > 0 else { return nil }
        self.due = end
    }
    var due: Date
}

private struct BurndownView: View {
    @Environment(\.dynamicTypeSize) private var type
    var burn: Burndown
    @State private var picked: Date?

    private var point: Burndown.Point? { picked.flatMap { p in burn.points.min { abs($0.day.timeIntervalSince(p)) < abs($1.day.timeIntervalSince(p)) } } }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            let shown = point ?? burn.points.last
            let head = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
            head {
                Text(T.burnTitle).font(.headline)
                if !type.isAccessibilitySize { Spacer() }
                // the day under the finger, and the last one while there is none
                if let shown { Text("\(shown.day.formatted(.dateTime.day().month().locale(T.locale))) · \(T.burnLeft(count: shown.left))").font(.subheadline).foregroundStyle(.secondary).monospacedDigit().contentTransition(.numericText()) }
            }
            Chart {
                ForEach([(burn.start, burn.all), (burn.due, 0)], id: \.0) { day, left in
                    LineMark(x: .value("", day), y: .value("", left), series: .value("", "even")).foregroundStyle(Color(uiColor: .tertiaryLabel)).lineStyle(.init(lineWidth: 1.5, dash: [4, 4])).accessibilityHidden(true)
                }
                ForEach(burn.points) { p in
                    AreaMark(x: .value("", p.day), y: .value("", p.left)).foregroundStyle(Theme.accent.opacity(0.15)).interpolationMethod(.stepEnd).accessibilityHidden(true)
                    LineMark(x: .value("", p.day), y: .value("", p.left), series: .value("", "left")).foregroundStyle(Theme.accent).lineStyle(.init(lineWidth: 2)).interpolationMethod(.stepEnd)
                        .accessibilityLabel(p.day.formatted(.dateTime.day().month().locale(T.locale))).accessibilityValue(T.burnLeft(count: p.left))
                }
                if let point {
                    RuleMark(x: .value("", point.day)).foregroundStyle(Color(uiColor: .separator)).lineStyle(.init(lineWidth: 1)).accessibilityHidden(true)
                    PointMark(x: .value("", point.day), y: .value("", point.left)).foregroundStyle(Theme.accent).symbolSize(80).accessibilityHidden(true)
                }
            }
            .chartXSelection(value: $picked)
            .chartXScale(domain: burn.start...burn.end)
            .chartYScale(domain: 0...max(burn.all, 4))
            .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { AxisGridLine(); AxisValueLabel() } }
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: .dateTime.day().month().locale(T.locale)) } }
            .frame(height: 160)
            .sensoryFeedback(.selection, trigger: point?.id) { _, _ in Haptics.enabled }
            Text(T.burnHint).font(.footnote).foregroundStyle(.secondary)
        }
    }
}

struct MilestoneEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    var milestone: Milestone?
    var done: (Milestone) -> Void
    @State private var title: String
    @State private var text: String
    @State private var start: String?
    @State private var due: String?
    @State private var picking: Field?
    @State private var busy = false
    @FocusState private var focused: Bool
    private enum Field: String, Identifiable { case start, due; var id: String { rawValue } }

    init(space: Space, milestone: Milestone?, done: @escaping (Milestone) -> Void) {
        self.space = space
        self.milestone = milestone
        self.done = done
        _title = State(initialValue: milestone?.title ?? "")
        _text = State(initialValue: milestone?.description ?? "")
        _start = State(initialValue: milestone?.startDate)
        _due = State(initialValue: milestone?.dueDate)
    }

    var body: some View {
        NavigationStack {
            Grouped {
                Section {
                    TextField(T.issueTitle, text: $title).font(.headline).focused($focused)
                    TextField(T.issueDescription, text: $text, axis: .vertical).lineLimit(3...12)
                }
                Section {
                    row(T.dayStart, .calendar, .teal, .start, start)
                    row(T.issueDue, .calendarDue, .pink, .due, due)
                }
            }
            .screen(milestone == nil ? T.milestoneNew : T.commonEdit)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(milestone == nil ? T.commonCreate : T.commonSave, busy: busy, action: save).disabled(title.allSatisfy(\.isWhitespace)) }
            }
            .sheet(item: $picking) { field in
                switch field { case .start: DayPicker(T.dayStart, chosen: start) { start = $0; return true }; case .due: DayPicker(T.issueDue, chosen: due) { due = $0; return true } }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear { focused = milestone == nil }
    }

    private func row(_ title: String, _ icon: Icon, _ color: Color, _ field: Field, _ value: String?) -> some View {
        Button { picking = field } label: { TileLabel(title, icon, color, value: value.map(Day.words) ?? T.commonNone).contentShape(.rect) }.foregroundStyle(.primary)
    }

    private func save() {
        busy = true
        Task {
            // an empty text takes a day away
            let fields: [String: JSON] = ["title": .string(title), "description": .string(text), "start_date": .string(start ?? ""), "due_date": .string(due ?? "")]
            var one: Milestone?
            let ok = await work.act(milestone == nil ? T.milestoneCreated : nil) {
                one = try await session.gitlab.get(milestone.map { Calls.update(in: space, milestone: $0.id, fields) } ?? Calls.createMilestone(in: space, fields))
            }
            busy = false
            guard ok, let one else { return }
            session.changes += 1
            dismiss()
            done(one)
        }
    }
}
