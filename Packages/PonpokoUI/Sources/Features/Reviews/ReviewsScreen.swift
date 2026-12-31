import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// Merge requests that wait for me, and mine that wait for others.
public struct ReviewsScreen: View {
    @Environment(Session.self) private var session
    @State private var lists = Loaded<Reviews>()
    @State private var tab = Tab.review
    @State private var picks = Picks()
    enum Tab: Hashable { case review, assigned, created }

    public init() {}

    private var shown: [Brief]? { lists.value.map { switch tab { case .review: $0.toReview; case .assigned: $0.assigned; case .created: $0.created } } }

    public var body: some View {
        Feed(picks) {
            OldNote(from: lists.from, failure: lists.failure)
            if let shown {
                if shown.isEmpty { empty } else { ForEach(shown) { BriefRow($0).pick($0.thing.id, picks) } }
            } else if let failure = lists.failure, !lists.busy { Trouble(failure, retry: load) } else { Skeleton() }
        }
        .animation(.snappy, value: shown?.map(\.id))
        .refreshable { await load() }
        .topBar {
            Categories($tab, [.init(.review, T.reviewsToReview, .eye, .indigo, count: lists.value?.toReview.count), .init(.assigned, T.reviewsAssigned, .userFilled, .green, count: lists.value?.assigned.count),
                              .init(.created, T.reviewsCreated, .pencil, .orange, count: lists.value?.created.count)])
        }
        .screen(picks.title(T.reviewsTitle), large: true)
        .toolbar { if !picks.on, session.canWrite, shown?.isEmpty == false { ToolbarItem { SelectButton(picks) } } }
        .picks(picks, of: (shown ?? []).map(\.thing), in: session)
        .keeping(every: 90, id: session.changes, load)
    }

    @ViewBuilder private var empty: some View {
        switch tab {
        case .review: Blank(.checks, T.reviewsEmptyReview, T.reviewsEmptyReviewText)
        case .assigned: Blank(.gitPullRequest, T.reviewsEmptyAssigned)
        case .created: Blank(.gitPullRequest, T.reviewsEmptyCreated)
        }
    }

    private func load() async { await lists.load("reviews", session) { try await $0.reviews() } }
}

/// The merge requests of a project, or of everything in a group.
public struct SpaceReviewsScreen: View {
    @Environment(Session.self) private var session
    var space: Space
    @State private var pages = Pages<Brief>()
    @State private var state = "opened"
    @State private var search = ""
    @State private var asked = ""
    @State private var writing = false
    @State private var picks = Picks()

    public init(_ space: Space) { self.space = space }

    private struct Key: Hashable { var state: String; var search: String; var changes: Int }

    public var body: some View {
        Feed(picks) {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { BriefRow($0, showsProject: space.isGroup).pick($0.thing.id, picks) }
            ListEnd(pages, retry: load) { Blank(.gitPullRequest, asked.isEmpty ? T.reviewsEmptyProject : T.searchNothing) }
        }
        .refreshable { await load() }
        .finds($search, T.reviewsSearch)
        .topBar { Segments($state, [("opened", T.reviewsOpen), ("merged", T.reviewsMerged), ("closed", T.reviewsClosed), ("all", T.commonAll)]) }
        .screen(picks.title(T.reviewsTitle))
        .toolbar {
            if !picks.on, session.canWrite {
                if !pages.items.isEmpty { ToolbarItem { SelectButton(picks) } }
                if !space.isGroup { ToolbarItem { Button { writing = true } label: { Image(icon: .plus) }.accessibilityLabel(T.mrNew) } }
            }
        }
        .picks(picks, of: pages.items.map(\.thing), in: session)
        .sheet(isPresented: $writing) { if let project = space.project { NewMergeRequest(project) } }
        .task(id: search) { if (try? await Task.sleep(for: .milliseconds(search.isEmpty ? 0 : 350))) != nil { asked = search } }
        .task(id: Key(state: state, search: asked, changes: session.changes)) { pages.clear(); await load() }
    }

    private func load() async {
        let (state, asked, session, space) = (state, asked, session, space)
        await pages.load(asked.isEmpty ? Asked.reviews(space, state) : nil, session) { gitlab, after in
            if let project = space.project { return try await gitlab.mergeRequests(in: session.path(of: project), state: state, search: asked.isEmpty ? nil : asked, after: after) }
            if asked.isEmpty { return try await gitlab.mergeRequests(group: space.raw, state: state, after: after) }
            // a group's list in GraphQL can't look for words
            let page = try await gitlab.page(Calls.mergeRequests(in: space, state: state, search: asked), Int(after ?? "1") ?? 1)
            return Slice(page.items.map(Brief.init), next: page.next.map(String.init))
        }
    }
}
