import Assistant
import Code
import Delivery
import Design
import GitLabAPI
import Home
import Inbox
import Insights
import Issues
import Kit
import Manage
import Pipelines
import Planning
import Projects
import Reviews
import Rounds
import Scans
import Search
import Settings
import Snippets
import SwiftUI
import Texts
import Vault
import Welcome
import Wiki

/// Who is here: nobody yet, or somebody whose GitLab is open.
struct Root: View {
    @Environment(Workspace.self) private var work

    var body: some View {
        ZStack {
            if let session = work.session {
                Main()
                    .environment(session)
                    // another account is another set of screens
                    .id(session.id)
            } else { WelcomeScreen() }
        }
        .background { Notices() }
        .background { Lock() }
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
    /// A section in a sheet of its own.
    struct Over: Identifiable { let id = UUID(); let place: Preferences.Place; let router = Router() }

    @Environment(Workspace.self) private var work
    @Environment(Session.self) private var session
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.scenePhase) private var phase
    @State private var tab = Tab.place(.home)
    @State private var routers: [Tab: Router] = [:]
    @State private var over: Over?
    @State private var showsChanges = false
    @State private var writesIssue = false
    #if DEBUG
    @State private var asksQuestion = false
    #endif

    // a phone has room for the chosen four; the sidebar of an iPad shows everything
    private var places: [Preferences.Place] {
        // a tab chosen on one server may be of no use on another
        let offers = session.offers, chosen = work.preferences.tabs.filter(offers.contains)
        return width == .regular || chosen.isEmpty ? chosen + offers.filter { !chosen.contains($0) } : chosen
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
        .tabBarMinimizeBehavior(work.preferences.folds ? .onScrollDown : .never)
        .modifier(ChangesBar(count: session.desk.count) { showsChanges = true })
        .sheet(isPresented: $showsChanges) { ChangesSheet { router(tab).open($0) } }
        .sheet(isPresented: $writesIssue) { NewIssue(project: nil) { router(tab).open(.issue(ProjectID(path: $0.path), $0.iid)) } }
        #if DEBUG
        .sheet(isPresented: $asksQuestion) { QuestionEditor(session.questions.first) }
        #endif
        .environment(\.destinations, Destination.all)
        .environment(\.sections, Sections(show))
        .sheet(isPresented: Bindable(work).addsAccount) { AddAccount() }
        .sheet(item: $over) { over in
            // the large title stands where a sheet has its cross, and the system would fold the cross into a menu
            Way(over.router) { Destination.section(over.place).toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } } }
                .environment(\.destinations, Destination.all)
        }
        .onAppear(perform: start)
        .onChange(of: work.door) { enter() }
        .task { await work.refresh() }
        // what was written without a connection goes out with the first one
        .task(id: Reach.shared.online && phase == .active) {
            guard Reach.shared.online, phase == .active, !session.post.letters.isEmpty else { return }
            let sent = await session.post.send()
            if sent > 0 { session.changes += 1; work.notice = Notice(T.postSent(count: sent), .send, .good) }
        }
        .onChange(of: phase) { if phase != .active { session.desk.save() } }
    }

    private func router(_ tab: Tab) -> Router { routers[tab] ?? Router() }
    private func way(_ tab: Tab, @ViewBuilder _ root: () -> some View) -> some View { Way(router(tab)) { root() } }

    private func show(_ place: Preferences.Place) {
        // the person and the settings come over whatever is open, as an account does in the App Store
        if places.contains(place) { tab = .place(place) } else if place == .settings || place == .profile { over = Over(place: place) } else { router(tab).open(place) }
    }

    /// Goes where a link, a widget, a notification or Siri has asked to.
    private func enter() {
        guard let door = work.door else { return }
        func mine(_ account: UUID?) -> Bool {
            guard let other = work.book.accounts.first(where: { $0.id == account }), other.id != session.id else { return true }
            // its own screens come in place of these, and find the door still open
            work.open(other)
            return false
        }
        switch door {
        case let .page(url, account):
            let owner = account ?? ([session.account] + work.book.accounts).first { Place(url: url, on: $0.instance) != nil }?.id
            guard mine(owner) else { return }
            // what the app has no screen for opens where it does have one
            if let place = Place(url: url, on: session.instance) { router(tab).open(place) } else if url.scheme?.hasPrefix("http") == true { UIApplication.shared.open(url) }
        case let .section(place, account): guard mine(account) else { return }; show(place)
        case .search: tab = .search
        case .newIssue: writesIssue = true
        case let .question(id, account): guard mine(account) else { return }; if let question = session.questions.first(where: { $0.id == id }) { router(tab).open(question) }
        }
        over = nil
        work.door = nil
    }

    private func start() {
        for t in Preferences.Place.allCases.map(Tab.place) + [.search] where routers[t] == nil { routers[t] = Router() }
        let first = work.preferences.start
        tab = .place(places.contains(first) ? first : places[0])
        enter()
        #if DEBUG
        if Launch.arguments.contains("-changed") { changeSomething() }
        if Launch.value("-sheet") == "changes" { showsChanges = true }
        if let name = Launch.value("-section") {
            if name == "search" { tab = .search } else if let p = Preferences.Place(rawValue: name) { show(p) }
        }
        if Launch.value("-sheet") == "query" { asksQuestion = true }
        if Launch.arguments.contains("-news") { Task { try? await Task.sleep(for: .seconds(4)); await work.courier.pretend(work) } }
        if let door = Launch.value("-door").flatMap(URL.init).flatMap(Door.init) { work.door = door }
        if let address = Launch.value("-open"), let url = URL(string: address), let place = Place(url: url, on: session.instance) { router(tab).open(place) }
        #endif
    }
}

#if DEBUG
private extension Main {
    /// For pictures of a branch with changes in it.
    func changeSomething() {
        session.desk.change("hoshi/planetarium", "main") { set in
            guard set.isEmpty else { return }
            set.write("# Changelog\n\n## 3.2\n\n- The sky is drawn in tiles, four times faster\n- Names of constellations in twelve languages\n", to: "CHANGELOG.md", before: "# Changelog\n\n## 3.1\n\n- Names of constellations in twelve languages\n", seen: nil)
            set.create("Sources/Sky/Tile.swift", text: "/// A piece of the sky with the stars in it.\nstruct Tile: Hashable {\n    var x: Int\n    var y: Int\n    var stars: Range<Int>\n}\n")
            set.delete("LICENSE", before: "MIT\n", seen: nil)
        }
    }
}
#endif

/// Over the tabs while something is changed and not committed, where Music keeps what is playing.
private struct ChangesBar: ViewModifier {
    @Environment(Session.self) private var session
    var count: Int
    var open: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 26.1, *) { content.tabViewBottomAccessory(isEnabled: count > 0) { bar } } else { content }
    }

    private var bar: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                Image(icon: .fileDiff).font(.body.weight(.semibold)).foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 0) {
                    Text(T.changesCount(count: count)).font(.subheadline.weight(.semibold))
                    if let set = session.desk.sets.first { Text("\(set.project.split(separator: "/").last ?? "") · \(set.branch)").font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
                }
                Spacer(minLength: 0)
                Text(T.commitTitle).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
            }
            .padding(.horizontal, 16)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

extension Router: @retroactive Identifiable {}

/// The one place that knows which feature draws what.
enum Destination {
    static let all = Destinations(place: { AnyView(view($0)) }, section: { AnyView(section($0)) }, question: { AnyView(QuestionScreen($0)) })

    @ViewBuilder static func view(_ place: Place) -> some View {
        switch place {
        case let .project(id): ProjectScreen(id)
        case let .owner(name): OwnerScreen(name)
        case let .group(path): GroupScreen(path)
        case let .user(name): UserScreen(name)
        case let .mergeRequest(p, iid): MergeRequestScreen(p, iid)
        case let .mergeRequestPart(p, iid, part): MergeRequestScreen(p, iid, part)
        case let .mergeRequests(p): SpaceReviewsScreen(.project(p))
        case let .groupMergeRequests(g): SpaceReviewsScreen(.group(g))
        case let .issue(p, iid): IssueScreen(p, iid)
        case let .issues(p): SpaceIssuesScreen(.project(p))
        case let .groupIssues(g): SpaceIssuesScreen(.group(g))
        case let .epics(g): EpicsScreen(g)
        case let .epic(g, iid): EpicScreen(g, iid)
        case let .board(space, id): BoardScreen(space, id)
        case let .milestones(space): MilestonesScreen(space)
        case let .milestone(space, iid): MilestoneScreen(space, iid)
        case let .wiki(space, slug): WikiScreen(space, slug)
        case let .snippets(p): SnippetsScreen(p)
        case let .snippet(p, id): SnippetScreen(p, id)
        case let .pipeline(p, id): PipelineScreen(p, id)
        case let .pipelines(p): ProjectPipelinesScreen(p)
        case let .job(p, id): JobScreen(p, id)
        case let .commit(p, sha): CommitScreen(p, sha)
        case let .commits(p, ref): CommitsScreen(p, ref: ref)
        case let .branches(p): BranchesScreen(p)
        case let .tags(p): TagsScreen(p)
        case let .compare(p, from, to): CompareScreen(p, from: from, to: to)
        case let .blame(p, ref, path): BlameScreen(p, ref: ref, path: path)
        case let .tree(p, ref, path): TreeScreen(p, ref: ref, path: path)
        case let .file(p, ref, path, line): FileScreen(p, ref: ref, path: path, line: line)
        case let .releases(p): ReleasesScreen(p)
        case let .release(p, tag): ReleaseScreen(p, tag)
        case let .environments(p): EnvironmentsScreen(p)
        case let .environment(p, id): EnvironmentScreen(p, id)
        case let .packages(space): PackagesScreen(space)
        case let .package(p, id): PackageScreen(p, id)
        case let .images(space): ImagesScreen(space)
        case let .image(p, id): ImageScreen(p, id)
        case let .members(space): MembersScreen(space)
        case let .manage(space, part): ManageScreen(space, part)
        case let .hook(space, id): HookScreen(space, id)
        case let .runner(space, id): RunnerScreen(space, id)
        case let .admin(part): AdminScreen(part)
        case let .account(name): AccountScreen(name)
        case let .vulnerabilities(space): WeaknessesScreen(space)
        case let .vulnerability(p, id): WeaknessScreen(p, id)
        case let .findings(p, id): FindingsScreen(p, id)
        case let .dependencies(space): DependenciesScreen(space)
        case let .analytics(space): AnalyticsScreen(space)
        case let .duo(subject): DuoScreen(subject)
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
        case .snippets: SnippetsScreen(large: true)
        case .duo: DuoScreen(nil)
        case .admin: AdminScreen()
        case .profile: ProfileScreen { AddAccount(instance: $0) }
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
                NewAccountScreen()
            }
        }
        .onChange(of: work.session?.id) { dismiss() }
    }
}
