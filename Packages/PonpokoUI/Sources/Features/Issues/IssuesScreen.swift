import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// My issues, wherever they are.
public struct IssuesScreen: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    @State private var pages = Pages<Issue>()
    @State private var scope = Calls.Scope.assigned
    @State private var filter = IssueFilter()
    @State private var search = ""
    @State private var writing = false
    @State private var picks = Picks()

    public init() {}
    private struct Key: Hashable { var scope: Calls.Scope; var filter: IssueFilter; var changes: Int }

    public var body: some View {
        Feed(picks) {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { IssueRow($0).pick($0.thing.id, picks) }
            ListEnd(pages, retry: load) { Blank(.circleDot, !filter.search.isEmpty || filter.count > 0 ? T.searchNothing : scope == .assigned ? T.issuesEmptyAssigned : T.issuesEmptyCreated) }
        }
        .refreshable { await load() }
        .looks(for: $search, prompt: T.issuesSearch, $filter.search)
        .topBar { Segments($scope, [(.assigned, T.issuesAssigned), (.created, T.issuesCreated)]) }
        .screen(picks.title(T.issuesTitle), large: true)
        .toolbar {
            if !picks.on {
                if session.canWrite, !pages.items.isEmpty { ToolbarItem { SelectButton(picks) } }
                ToolbarItem { FilterButton($filter, scope == .created ? .created : .assigned) }
                if session.canWrite { ToolbarItem { Button { writing = true } label: { Image(icon: .plus) }.accessibilityLabel(T.issueNew) } }
            }
        }
        .picks(picks, of: pages.items.map(\.thing), in: session)
        .sheet(isPresented: $writing) { NewIssue(project: nil) { router.open(.issue(ProjectID(path: $0.path), $0.iid)) } }
        .task(id: Key(scope: scope, filter: filter, changes: session.changes)) { pages.clear(); await load() }
    }

    private func load() async {
        let (scope, filter) = (scope, filter)
        await pages.load(filter == IssueFilter() ? "issues \(scope.rawValue)" : nil, session) { try await Slice($0.page(Calls.issues(scope, filter), Int($1 ?? "1") ?? 1)) }
    }
}

/// The issues of a project, or of everything in a group.
public struct SpaceIssuesScreen: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    var space: Space
    @State private var pages = Pages<Issue>()
    @State private var filter = IssueFilter()
    @State private var search = ""
    @State private var writing = false
    @State private var picks = Picks()

    public init(_ space: Space) { self.space = space }
    private struct Key: Hashable { var filter: IssueFilter; var changes: Int }

    public var body: some View {
        Feed(picks) {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { IssueRow($0, showsProject: space.isGroup).pick($0.thing.id, picks) }
            ListEnd(pages, retry: load) { Blank(.circleDot, filter.search.isEmpty && filter.count == 0 ? T.issuesEmptyProject : T.searchNothing) }
        }
        .refreshable { await load() }
        .looks(for: $search, prompt: T.issuesSearch, $filter.search)
        .topBar { Segments($filter.state, [("opened", T.reviewsOpen), ("closed", T.reviewsClosed), ("all", T.commonAll)]) }
        .screen(picks.title(T.issuesTitle))
        .toolbar {
            if !picks.on {
                if session.canWrite, !pages.items.isEmpty { ToolbarItem { SelectButton(picks) } }
                ToolbarItem { FilterButton($filter, in: space) }
                if session.canWrite { ToolbarItem { Button { writing = true } label: { Image(icon: .plus) }.accessibilityLabel(T.issueNew) } }
            }
        }
        .picks(picks, of: pages.items.map(\.thing), in: session)
        .sheet(isPresented: $writing) { NewIssue(project: space.project, group: space.isGroup ? space.raw : nil, labels: filter.labels) { router.open(.issue(ProjectID(path: $0.path), $0.iid)) } }
        .task(id: Key(filter: filter, changes: session.changes)) { pages.clear(); await load() }
    }

    private func load() async {
        let (space, filter) = (space, filter)
        let plain = filter == IssueFilter(state: filter.state)
        await pages.load(plain ? Asked.issues(space, filter.state) : nil, session) { try await Slice($0.page(Calls.issues(in: space, filter), Int($1 ?? "1") ?? 1)) }
    }
}
