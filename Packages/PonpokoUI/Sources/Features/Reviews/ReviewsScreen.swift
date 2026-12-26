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
    enum Tab: Hashable { case review, assigned, created }

    public init() {}

    private var shown: [Brief]? { lists.value.map { switch tab { case .review: $0.toReview; case .assigned: $0.assigned; case .created: $0.created } } }

    public var body: some View {
        GlassList {
            OldNote(from: lists.from, failure: lists.failure)
            if let shown {
                if shown.isEmpty { empty } else { ForEach(shown) { BriefRow($0) } }
            } else if let failure = lists.failure, !lists.busy { Trouble(failure, retry: load) } else { Skeleton() }
        }
        .animation(.snappy, value: shown?.map(\.id))
        .refreshable { await load() }
        .topBar {
            Chips($tab, [.init(.review, T.reviewsToReview, count: lists.value?.toReview.count), .init(.assigned, T.reviewsAssigned, count: lists.value?.assigned.count),
                         .init(.created, T.reviewsCreated, count: lists.value?.created.count)])
        }
        .screen(T.reviewsTitle, large: true)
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

/// A project's merge requests.
public struct ProjectReviewsScreen: View {
    @Environment(Session.self) private var session
    var project: ProjectID
    @State private var pages = Pages<Brief>()
    @State private var state = "opened"
    @State private var search = ""
    @State private var asked = ""

    public init(_ project: ProjectID) { self.project = project }

    private struct Key: Hashable { var state: String; var search: String; var changes: Int }

    public var body: some View {
        GlassList {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { BriefRow($0, showsProject: false) }
            ListEnd(pages, retry: load) { Blank(.gitPullRequest, asked.isEmpty ? T.reviewsEmptyProject : T.searchNothing) }
        }
        .refreshable { await load() }
        .searchable(text: $search, prompt: T.reviewsSearch)
        .topBar { Chips($state, [.init("opened", T.stateOpen), .init("merged", T.stateMerged), .init("closed", T.stateClosed), .init("all", T.commonAll)]) }
        .screen(T.reviewsTitle)
        .task(id: search) { if (try? await Task.sleep(for: .milliseconds(search.isEmpty ? 0 : 350))) != nil { asked = search } }
        .task(id: Key(state: state, search: asked, changes: session.changes)) { pages.clear(); await load() }
    }

    private func load() async {
        let (state, asked, session, project) = (state, asked, session, project)
        await pages.load(asked.isEmpty ? "reviews \(project.raw) \(state)" : nil, session) { gitlab, after in
            try await gitlab.mergeRequests(in: session.path(of: project), state: state, search: asked.isEmpty ? nil : asked, after: after)
        }
    }
}
