import Design
import GitLabAPI
import Home
import Inbox
import Issues
import Kit
import Pipelines
import Projects
import Reviews
import Search
import Settings
import SwiftUI
import Texts
import Vault
import Welcome

/// Who is here: nobody yet, or somebody whose GitLab is open.
struct Root: View {
    @Environment(Workspace.self) private var work
    @Binding var opened: Place?

    var body: some View {
        ZStack {
            if let session = work.session {
                Main(opened: $opened)
                    .environment(session)
                    // another account or another language is another set of screens
                    .id("\(session.id) \(work.words)")
            } else { WelcomeScreen().id(work.words) }
        }
        .overlay(alignment: .bottom) { NoticeView().padding(.bottom, 96) }
        .overlay { Lock() }
        .task {
            #if DEBUG
            if Launch.arguments.contains("-demo"), work.session?.account.demo != true { work.enterDemo() }
            // a run against a real server: SIMCTL_CHILD_PONPOKO_URL and SIMCTL_CHILD_PONPOKO_TOKEN, never as arguments
            let environment = ProcessInfo.processInfo.environment
            if let address = environment["PONPOKO_URL"], let token = environment["PONPOKO_TOKEN"], let instance = try? Instance(typed: address) {
                do { try await work.enter(instance.root, .token(token)) } catch { print("sign-in failed: \(error)") }
            }
            #endif
        }
    }
}

struct Main: View {
    enum Tab: Hashable { case place(Preferences.Place), search }

    @Environment(Workspace.self) private var work
    @Environment(Session.self) private var session
    @Environment(\.horizontalSizeClass) private var width
    @Binding var opened: Place?
    @State private var tab = Tab.place(.home)
    @State private var routers: [Tab: Router] = [:]

    // a phone has room for the chosen four; the sidebar of an iPad shows everything
    private var places: [Preferences.Place] {
        let chosen = work.preferences.tabs
        return width == .regular ? chosen + Preferences.Place.allCases.filter { !chosen.contains($0) } : chosen
    }

    var body: some View {
        TabView(selection: $tab) {
            ForEach(places, id: \.self) { place in
                SwiftUI.Tab(value: Tab.place(place)) { way(.place(place)) { Destination.section(place) } } label: { Label { Text(place.title) } icon: { Image(icon: place.icon) } }
                    .badge(place == .inbox ? session.waiting : 0)
            }
            SwiftUI.Tab(value: Tab.search, role: .search) { way(.search) { SearchScreen() } } label: { Label { Text(T.searchTitle) } icon: { Image(icon: .search) } }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tabBarMinimizeBehavior(.onScrollDown)
        .environment(\.destinations, Destinations(place: { AnyView(Destination.view($0)) }, section: { AnyView(Destination.section($0)) }))
        .environment(\.sections, Sections(show))
        .onAppear(perform: start)
        .onChange(of: opened) { if let place = opened { router(tab).open(place); opened = nil } }
        .task { await work.refresh() }
    }

    private func router(_ tab: Tab) -> Router { routers[tab] ?? Router() }
    private func way(_ tab: Tab, @ViewBuilder _ root: () -> some View) -> some View { Way(router(tab)) { root() } }

    private func show(_ place: Preferences.Place) { if places.contains(place) { tab = .place(place) } else { router(tab).open(place) } }

    private func start() {
        for t in Preferences.Place.allCases.map(Tab.place) + [.search] where routers[t] == nil { routers[t] = Router() }
        let first = work.preferences.start
        tab = .place(places.contains(first) ? first : places[0])
        if let place = opened { router(tab).open(place); opened = nil }
        #if DEBUG
        if let name = Launch.value("-section") {
            if name == "search" { tab = .search } else if let p = Preferences.Place(rawValue: name) { show(p) }
        }
        if let address = Launch.value("-open"), let url = URL(string: address), let place = Place(url: url, on: session.instance) { router(tab).open(place) }
        #endif
    }
}

/// The one place that knows which feature draws what.
enum Destination {
    @ViewBuilder static func view(_ place: Place) -> some View {
        switch place {
        case let .project(id): ProjectScreen(id)
        case let .owner(name): OwnerScreen(name)
        case let .group(path): GroupScreen(path)
        case let .user(name): UserScreen(name)
        case let .mergeRequest(p, iid): MergeRequestScreen(p, iid)
        case let .mergeRequests(p): ProjectReviewsScreen(p)
        case let .issue(p, iid): IssueScreen(p, iid)
        case let .issues(p): ProjectIssuesScreen(p)
        case let .pipeline(p, id): PipelineScreen(p, id)
        case let .pipelines(p): ProjectPipelinesScreen(p)
        case let .job(p, id): JobScreen(p, id)
        case let .commit(p, sha): CommitScreen(p, sha)
        case let .commits(p, ref): CommitsScreen(p, ref: ref)
        case let .branches(p): BranchesScreen(p)
        case let .tree(p, ref, path): TreeScreen(p, ref: ref, path: path)
        case let .file(p, ref, path, line): FileScreen(p, ref: ref, path: path, line: line)
        }
    }

    @ViewBuilder static func section(_ place: Preferences.Place) -> some View {
        switch place {
        case .home: HomeScreen()
        case .inbox: InboxScreen()
        case .reviews: ReviewsScreen()
        case .issues: IssuesScreen()
        case .projects: ProjectsScreen()
        case .pipelines: PipelinesScreen()
        case .activity: ActivityScreen()
        case .settings: SettingsScreen { AddAccount(instance: $0) }
        }
    }
}

/// Signing in while already signed in: another account, or the same one again.
private struct AddAccount: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Workspace.self) private var work
    var instance: Instance?
    @State private var before: Int?

    var body: some View {
        SwiftUI.Group {
            if let instance { NavigationStack { SignInScreen(Invitation(instance: instance)) { dismiss() }.toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } } } } else {
                WelcomeScreen().overlay(alignment: .topLeading) { CloseButton().glassButton().padding(16) }
            }
        }
        .onChange(of: work.session?.id) { dismiss() }
    }
}
