import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// The stretches of time a team plans its work in, each cadence by itself.
public struct IterationsScreen: View {
    @Environment(Session.self) private var session
    var space: Space
    @State private var pages = Pages<Iteration>()
    @State private var state = "opened"
    @State private var search = ""
    @State private var asked = ""

    public init(_ space: Space) { self.space = space }
    private struct Key: Hashable { var state: String; var asked: String; var changes: Int }
    private struct Row: Identifiable { var cadence: Iteration.Cadence?; var items: [Iteration]; var id: Int { cadence?.id ?? 0 } }
    /// The server gives them cadence after cadence.
    private var rows: [Row] {
        pages.items.reduce(into: []) { rows, i in
            if let n = rows.firstIndex(where: { $0.id == i.cadence?.id ?? 0 }) { rows[n].items.append(i) } else { rows.append(Row(cadence: i.cadence, items: [i])) }
        }
    }

    public var body: some View {
        Grouped {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(rows) { row in Part(row.cadence?.title) { ForEach(row.items) { IterationRow(iteration: $0, space: space) } } }
            ListEnd(pages, retry: load) { Blank(.iteration, asked.isEmpty ? T.iterationsEmpty : T.searchNothing) }
        }
        .refreshable { await load() }
        .looks(for: $search, prompt: T.iterationsSearch, $asked)
        .topBar { Segments($state, [("opened", T.iterationNow), ("closed", T.reviewsClosed), ("all", T.commonAll)]) }
        .screen(T.iterationsTitle)
        .task(id: Key(state: state, asked: asked, changes: session.changes)) { pages.clear(); await load() }
    }

    private func load() async {
        let (space, state, asked) = (space, state, asked)
        await pages.load(asked.isEmpty ? "iterations \(space.key) \(state)" : nil, session) { [session] gitlab, after in
            try await gitlab.iterations(in: space, path: session.way(to: space), state: state, search: asked, after: after)
        }
    }
}

private struct IterationRow: View {
    var iteration: Iteration
    var space: Space
    var body: some View {
        let now = iteration.state == "current"
        PlaceLink(.iteration(space, iteration.id), web: iteration.webUrl.flatMap(URL.init(string:))) {
            VStack(alignment: .leading, spacing: 4) {
                Text(iteration.name).font(.headline).foregroundStyle(iteration.state == "closed" ? .secondary : .primary)
                // its days, when it isn't called by them
                Text([iteration.title?.isEmpty == false ? Day.span(iteration.startDate, iteration.dueDate) : nil, iteration.when].compactMap(\.self).joined(separator: " · ")).font(.subheadline).foregroundStyle(now ? AnyShapeStyle(Theme.ok.ink) : AnyShapeStyle(.secondary))
            }
            .padding(.vertical, 4).contentShape(.rect)
        }
        .accessibilityElement(children: .combine)
    }
}

/// An iteration: what is planned for it and how far that has come.
public struct IterationScreen: View {
    nonisolated struct Whole: Codable, Sendable { var iteration: Iteration; var issues: [Issue] }
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    var id: Int
    @State private var whole = Loaded<Whole>()
    @State private var closed = false
    @State private var adding = false

    public init(_ space: Space, _ id: Int) { self.space = space; self.id = id }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            let i = whole.iteration, done = whole.issues.count { $0.state == "closed" }
            Grouped(glow: i.state == "current" ? Theme.ok : i.state == "closed" ? Theme.merged : .blue) {
                Section {
                    OldNote(from: self.whole.from, failure: self.whole.failure)
                    header(i)
                }
                .pageHead()
                if let text = i.description, !text.allSatisfy(\.isWhitespace) { Section { ProseView(text, in: Whereabouts(project: space.project?.raw, group: space.isGroup ? space.raw : nil)).padding(.vertical, 4) } }
                if !whole.issues.isEmpty { Section { Advance(issues: whole.issues, start: i.startDate, due: i.dueDate) } }
                Section {
                    let shown = whole.issues.filter { ($0.state == "closed") == closed }
                    if shown.isEmpty { Text(T.issuesEmptyProject).foregroundStyle(.secondary) } else { ForEach(shown) { IssueRow($0, showsProject: space.isGroup) } }
                } header: {
                    Picker("", selection: $closed) {
                        Text("\(T.reviewsOpen) \(whole.issues.count - done)").tag(false)
                        Text("\(T.reviewsClosed) \(done)").tag(true)
                    }
                    .pickerStyle(.segmented).labelsHidden().textCase(nil).listRowInsets(.init(top: 8, leading: 0, bottom: 8, trailing: 0))
                }
            }
            .refreshable { await load() }
        }
        .screen(T.issueIteration)
        .navigationSubtitle(space.raw.split(separator: "/").last.map(String.init) ?? "")
        .toolbar {
            if session.canWrite, let i = whole.value?.iteration, i.state != "closed" { ToolbarItem { Button { adding = true } label: { Image(icon: .plus) }.accessibilityLabel(T.milestoneAddIssue) } }
            ToolbarItem { Menu { if let url = whole.value?.iteration.webUrl.flatMap(URL.init(string:)) { WebActions(url) } } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) }
        }
        .sheet(isPresented: $adding) { IssuePicker(T.milestoneAddIssue, in: space) { await add($0) } }
        .keeping(every: 120, id: session.changes, load)
    }

    private func header(_ i: Iteration) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Flow(spacing: 8) {
                switch i.state {
                case "current": StatePill(T.iterationCurrent, .iteration, Theme.ok)
                case "upcoming": StatePill(T.iterationUpcoming, .iteration, .blue)
                default: StatePill(T.stateClosed, .circleCheckFilled, Theme.merged)
                }
                if i.state == "current", let left = i.dueDate.flatMap(Day.left) { StatePill(Deadline.words(left), .calendar, left < 0 ? Theme.bad : left < 3 ? Theme.warn : .gray) }
            }
            Text(i.name).font(.title.weight(.bold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Flow(spacing: 12) {
                if let cadence = i.cadence, !cadence.title.isEmpty { Meta(cadence.title, .iteration) }
                if i.title?.isEmpty == false, let span = Day.span(i.startDate, i.dueDate) { Meta(span, .calendar) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func load() async {
        let (space, id) = (space, id)
        await whole.load("iteration \(space.key) \(id)", session) { [session] gitlab in
            let one = try await gitlab.iteration(in: space, path: session.way(to: space), id)
            var filter = IssueFilter(state: "all")
            filter.iteration = .one(one)
            return try await Whole(iteration: one, issues: gitlab.all(Calls.issues(in: space, filter), most: 500))
        }
    }

    private func add(_ issue: Issue) async -> Bool {
        guard let one = whole.value?.iteration, await work.act(nil, {
            let standing = try await session.gitlab.standing(session.path(of: ProjectID(issue.projectId)), issue.iid)
            try await session.gitlab.set(standing, iteration: one)
        }) else { return false }
        session.changes += 1
        return true
    }
}
