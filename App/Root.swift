import Assistant
import Code
import CoreSpotlight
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
    /// Where this window has been asked to go.
    @State var door: Door?
    @State private var invitation: Invitation?

    var body: some View {
        let turn = Speech.shared.turn
        ZStack {
            if let session = work.session {
                Main(session, work, door: $door)
                    .environment(session)
                    // another account is another set of screens
                    .id(session.id)
            } else { WelcomeScreen().id(turn) }
        }
        .background { Notices() }
        .background { Lock().id(turn) }
        .onOpenURL(perform: open)
        .onContinueUserActivity(CSSearchableItemActionType) { if let id = $0.userInfo?[CSSearchableItemActivityIdentifier] as? String, let url = URL(string: id) { open(url) } }
        .onContinueUserActivity(Door.activity) { if let url = $0.webpageURL { door = .page(url, account: nil) } }
        .sheet(item: $invitation) { i in
            NavigationStack { SignInScreen(i) { invitation = nil }.toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } } }.environment(work)
        }
        .task {
            #if DEBUG
            invitation = Launch.value("-add").flatMap(URL.init).flatMap(Invitation.init)
            if Launch.arguments.contains("-demo"), work.session?.account.demo != true { work.enterDemo() }
            if Launch.arguments.contains("-neighbour") { work.preferences.allInboxes = true; work.enterNeighbour() } else if Launch.arguments.contains("-demo") { work.leaveNeighbour() }
            // a run against a real server: SIMCTL_CHILD_PONPOKO_URL and SIMCTL_CHILD_PONPOKO_TOKEN, never as arguments
            let environment = ProcessInfo.processInfo.environment
            if let address = environment["PONPOKO_URL"], let token = environment["PONPOKO_TOKEN"], let instance = try? Instance(typed: address) {
                do { try await work.enter(instance.root, .token(token)) } catch { print("sign-in failed: \(error)") }
            }
            #endif
        }
    }

    /// `ponpoko://add?url=…` brings an instance, `ponpoko://texts?preview=…` a translation in progress; the rest are doors into the app.
    private func open(_ url: URL) {
        if let code = Speech.code(url) { Task { await look(code) }; return }
        if let i = Invitation(url) { invitation = i } else if let to = Door(url) { door = to }
    }

    private func look(_ code: String) async {
        do {
            try await Speech.shared.look(at: code)
            work.notice = Notice(T.languageLooking, .language)
        } catch { work.notice = Notice(error.words, .language, .bad) }
    }
}

struct Main: View {
    @Environment(Workspace.self) private var work
    @Environment(Session.self) private var session
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.scenePhase) private var phase
    @Environment(\.openWindow) private var openWindow
    @Environment(\.supportsMultipleWindows) private var windows
    @Binding private var door: Door?
    @State private var helm: Helm
    #if DEBUG
    @State private var asksQuestion = false
    #endif

    init(_ session: Session, _ work: Workspace, door: Binding<Door?>) { _door = door; _helm = State(initialValue: Helm(session, work)) }

    var body: some View {
        @Bindable var helm = helm
        let turn = Speech.shared.turn
        TabView(selection: $helm.tab) {
            ForEach(helm.tabs, id: \.self) { spot in
                SwiftUI.Tab(value: Helm.Tab.spot(spot)) {
                    switch spot {
                    case let .place(p): Way(helm.router(.spot(spot)), list: p.isList ? p.icon : nil) { Destination.section(p) }
                    case .filter: Way(helm.router(.spot(spot)), list: .filter) { if let sieve = helm.sieve(spot) { SieveScreen(sieve) } }
                    }
                } label: { Label { Text(helm.title(spot)) } icon: { Image(icon: spot.place?.icon ?? .filter) } }
                    .badge(spot == .place(.inbox) ? work.waiting : 0)
            }
            SwiftUI.Tab(value: Helm.Tab.search, role: .search) { Way(helm.router(.search)) { SearchScreen() } } label: { Label { Text(T.searchTitle) } icon: { Image(icon: .search) } }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tabBarMinimizeBehavior(work.preferences.folds ? .onScrollDown : .never)
        .background { if !helm.isWide { SearchHold { withAnimation(.snappy(duration: 0.2)) { helm.seeks = true } } } }
        .modifier(ChangesBar(count: session.desk.count) { helm.showsChanges = true })
        // another language: the screens are drawn anew under the sheet it was chosen in, and in the sheet, which stays
        .id(turn)
        .overlay { if helm.seeks { Palette(helm.commands, here: helm.router.here) { helm.router.open($0) } close: { withAnimation(.snappy(duration: 0.2)) { helm.seeks = false } } } }
        .sheet(isPresented: $helm.showsChanges) { ChangesSheet { helm.router.open($0) } }
        .sheet(isPresented: $helm.writesIssue) { NewIssue(project: nil) { helm.router.open(.issue(ProjectID(path: $0.path), $0.iid)) } }
        #if DEBUG
        .sheet(isPresented: $asksQuestion) { QuestionEditor(session.questions.first) }
        #endif
        // the sheets above stand outside every way, and what is shown in them may still lead somewhere
        .environment(helm.router)
        .environment(\.destinations, Destination.all)
        .environment(\.sections, Sections(helm.show))
        .environment(\.commands, Told { helm.commands })
        .focusedSceneValue(\.helm, helm)
        .sheet(isPresented: Bindable(work).addsAccount) { AddAccount() }
        .sheet(item: $helm.over) { over in
            // the large title stands where a sheet has its cross, and the system would fold the cross into a menu
            Way(over.router) { Destination.section(over.place).toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } } }
                .id(turn)
                .environment(\.destinations, Destination.all)
        }
        .onChange(of: width, initial: true) { helm.isWide = width == .regular }
        .onAppear(perform: start)
        // a tab that has been taken away isn't stood on
        .onChange(of: helm.tabs) { helm.settle() }
        .onChange(of: door) { enter() }
        .onChange(of: work.door) { enter() }
        .task { await work.refresh() }
        // what was written without a connection goes out with the first one
        .task(id: Reach.shared.online && phase == .active) {
            guard Reach.shared.online, phase == .active, !session.post.letters.isEmpty else { return }
            let sent = await session.post.send()
            if sent > 0 { session.changes += 1; work.notice = Notice(T.postSent(count: sent), .send, .good) }
        }
        .onChange(of: phase, initial: true) { if phase == .active { Front.shared.helm = helm } else { session.desk.save() } }
    }

    /// Goes where this window was asked to, or where a widget, a notification or Siri has asked the app.
    private func enter() {
        guard let to = door ?? work.door else { return }
        // another account's screens come in place of these, and find the door still open
        guard helm.enter(to) else { return }
        if door != nil { door = nil } else { work.door = nil }
    }

    private func start() {
        if windows { helm.newWindow = { openWindow(id: Door.window) }; helm.openWindow = { openWindow(id: Door.window, value: $0.url) } }
        if let place = work.lands { work.lands = nil; if helm.places.contains(place) { helm.tab = .spot(.place(place)) } }
        enter()
        #if DEBUG
        guard !Launch.used else { return }
        Launch.used = true
        if Launch.arguments.contains("-changed") { changeSomething() }
        if Launch.value("-sheet") == "changes" { helm.showsChanges = true }
        if let name = Launch.value("-section") {
            if name == "search" { helm.tab = .search } else if let p = Preferences.Place(rawValue: name) { helm.show(p) }
        }
        // `-page code` is for scripts/shots.sh
        if let name = Launch.value("-page"), let page = SettingsPage.named.first(where: { $0.id == name }) { (helm.over?.router ?? helm.router).path.append(page) }
        if Launch.value("-sheet") == "query" { asksQuestion = true }
        if Launch.value("-sheet") == "palette" { helm.seeks = true }
        if Launch.value("-sheet") == "digest" { helm.router.open(.digest) }
        if Launch.value("-sheet") == "owners" { helm.router.open(.mergeRequestPart(ProjectID(path: "hoshi/planetarium"), 214, .owners)) }
        if Launch.arguments.contains("-main") { work.preferences.watchesMain = true }
        if Launch.arguments.contains("-news") { Task { try? await Task.sleep(for: .seconds(4)); await work.courier.pretend(work) } }
        if let door = Launch.value("-door").flatMap(URL.init).flatMap(Door.init) { work.door = door }
        if let address = Launch.value("-open"), let url = URL(string: address), let place = Place(url: url, on: session.instance) { helm.router.open(place) }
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
    static let all = Destinations(place: { AnyView(view($0)) }, section: { AnyView(section($0)) }, question: { AnyView(QuestionScreen($0)) }, filter: { AnyView(SieveScreen($0)) }, settings: { AnyView(SettingsPageScreen($0) { AddAccount(instance: $0) }) })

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
        case let .train(p, branch): TrainScreen(p, branch)
        case let .issue(p, iid): IssueScreen(p, iid)
        case let .issues(p): SpaceIssuesScreen(.project(p))
        case let .desk(p): DeskScreen(p)
        case let .faults(p): FaultsScreen(p)
        case let .fault(p, id): FaultScreen(p, id)
        case let .groupIssues(g): SpaceIssuesScreen(.group(g))
        case let .epics(g): EpicsScreen(g)
        case let .epic(g, iid): EpicScreen(g, iid)
        case let .board(space, id): BoardScreen(space, id)
        case let .milestones(space): MilestonesScreen(space)
        case let .milestone(space, iid): MilestoneScreen(space, iid)
        case let .iterations(space): IterationsScreen(space)
        case let .iteration(space, id): IterationScreen(space, id)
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
        case let .tests(p, id): TestsScreen(p, id)
        case let .analytics(space): AnalyticsScreen(space)
        case let .duo(subject): DuoScreen(subject)
        case let .taken(p): TakenScreen(p)
        case let .own(part): OwnScreen(part)
        case .digest: DigestScreen()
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
