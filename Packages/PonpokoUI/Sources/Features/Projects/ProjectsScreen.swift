import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// Projects by the groups they are in, the latest ones, the starred ones, and everything the instance shows.
public struct ProjectsScreen: View {
    @Environment(Session.self) private var session
    @State private var projects = Pages<Project>()
    @State private var grove = Loaded<Grove>()
    @State private var top: Grove.Node?
    @State private var search = ""
    @State private var asked = ""
    @State private var making: Newcomers.Kind?
    @Environment(Router.self) private var router
    enum Tab: String { case groups, mine, starred, all }

    public init() {}
    private struct Key: Hashable { var tab: Tab; var search: String; var changes: Int }

    private var tab: Tab { session.grounds.list.flatMap(Tab.init(rawValue:)) ?? .groups }
    private var open: Set<String> { session.grounds.open ?? first }
    /// Before anything was opened by hand: all of a few, and only the names of many.
    private var first: Set<String> {
        guard let top else { return [] }
        let all = Set(top.paths)
        return top.rows(open: all).count <= 24 ? all : top.groups.count == 1 ? Set(top.groups.map(\.path)) : []
    }

    public var body: some View {
        Feed {
            if tab == .groups { tree } else {
                OldNote(from: projects.from, failure: projects.failure)
                ForEach(projects.items) { ProjectRow($0) }
                ListEnd(projects, retry: load) { Blank(tab == .starred ? .star : .folders, asked.isEmpty ? (tab == .starred ? T.projectsEmptyStarred : T.projectsEmpty) : T.searchNothing) }
            }
        }
        .refreshable { await load() }
        .finds($search, T.projectsSearch)
        .topBar {
            Categories(Binding { tab } set: { session.grounds.list = $0.rawValue }, [.init(.groups, T.projectsGroups, .usersGroup, .purple), .init(.mine, T.projectsMine, .userFilled, .blue), .init(.starred, T.projectsStarred, .starFilled, .yellow), .init(.all, T.projectsAll, .world, .teal)])
        }
        .screen(T.projectsTitle, large: true)
        .sheet(item: $making) { what in
            switch what { case .project: ProjectEditor(under: nil) { router.open(.project(ProjectID(path: $0.pathWithNamespace))) }; case .group: GroupEditor(under: nil) { router.open(.group($0.fullPath)) } }
        }
        .toolbar {
            if session.canWrite { ToolbarItem { Newcomers(making: $making) } }
            if tab == .groups, let top, !top.paths.isEmpty {
                ToolbarItem {
                    Menu {
                        Button { withAnimation(.snappy) { session.grounds.open = Set(top.paths) } } label: { Label(T.groveUnfold, .unfold) }
                        Button { withAnimation(.snappy) { session.grounds.open = [] } } label: { Label(T.groveFold, .fold) }
                    } label: { Image(icon: .dots) }
                        .accessibilityLabel(T.commonMore)
                }
            }
        }
        .task(id: search) { if (try? await Task.sleep(for: .milliseconds(search.isEmpty ? 0 : 350))) != nil { asked = search } }
        // the tree is all here already: only the other lists ask the server for a word
        .task(id: Key(tab: tab, search: tab == .groups ? "" : asked, changes: session.changes)) { projects.clear(); await load() }
        .onChange(of: grove.value, initial: true) { top = grove.value?.planted() }
    }

    @ViewBuilder private var tree: some View {
        OldNote(from: grove.from, failure: grove.value == nil ? nil : grove.failure)
        if let top {
            let pinned = search.isEmpty ? session.grounds.pinned.compactMap(top.find) : []
            if !pinned.isEmpty {
                Section(T.grovePinned) { GroveRows(node: Grove.Node(path: "", name: "", groups: pinned), mark: "pinned ", open: open) }
                Section(T.groveRest) { GroveRows(node: top, open: open) }
            } else {
                GroveRows(node: top, word: search, open: open)
                if top.rows(open: open, word: search).isEmpty { Blank(.usersGroup, search.isEmpty ? T.projectsEmptyGroups : T.searchNothing).listRowSeparator(.hidden) }
            }
        } else if let failure = grove.failure, !grove.busy { Trouble(failure, retry: load).listRowSeparator(.hidden) } else { Skeleton() }
    }

    private func load() async {
        if tab == .groups { await grove.load("grove", session) { try await $0.grove() }; return }
        let word = asked.isEmpty ? nil : asked, list: Calls.ProjectList = tab == .mine ? .mine : tab == .starred ? .starred : .all
        await projects.load(word == nil ? "projects \(list.rawValue)" : nil, session) { try await Slice($0.page(Calls.projects(list, search: word), Int($1 ?? "1") ?? 1)) }
    }
}

struct GroupRow: View {
    var group: GitLabAPI.Group
    var body: some View {
        PlaceLink(.group(group.fullPath), web: URL(string: group.webUrl)) {
            NamedRow(group.name, group.description.flatMap { $0.isEmpty ? nil : Prose.summary($0, most: 80) } ?? group.fullPath) { Avatar(group.name, group.avatarUrl, size: 44, square: true) } trail: {
                if group.visibility == "private" { Image(icon: .lock).font(.subheadline).imageScale(.small).foregroundStyle(.secondary).accessibilityLabel(T.projectPrivate) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A group: what is planned in it, its subgroups and projects.
public struct GroupScreen: View {
    /// Epics and a wiki of its own a group has only on a paid tier: the server is asked once whether they are there.
    nonisolated struct Whole: Codable, Sendable { var group: GitLabAPI.Group; var subgroups: [GitLabAPI.Group]; var epics: Bool?; var wiki: Bool?; var level: Int?; var weak: Severities?; var iterates: Bool? }
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    var path: String
    @State private var whole = Loaded<Whole>()
    /// Everything under it, to the bottom. Of a group with thousands of projects the lists below come page by page instead.
    @State private var inside = Loaded<Grove>()
    @State private var top: Grove.Node?
    @State private var projects = Pages<Project>()
    @State private var making: Newcomers.Kind?

    public init(_ path: String) { self.path = path }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            let g = whole.group
            Grouped(glow: Avatar.color(of: g.name)) {
                Section { header(g) }.pageHead()
                Section {
                    DoorRow(T.issuesTitle, .circleDot, .green, to: .groupIssues(g.fullPath))
                    DoorRow(T.reviewsTitle, .gitPullRequest, .purple, to: .groupMergeRequests(g.fullPath))
                    DoorRow(T.boardsTitle, .board, .cyan, to: .board(.group(g.fullPath), nil))
                    if whole.epics == true { DoorRow(T.epicsTitle, .epic, .orange, to: .epics(g.fullPath)) }
                    DoorRow(T.milestonesTitle, .flag, .red, to: .milestones(.group(g.fullPath)))
                    if whole.iterates == true { DoorRow(T.iterationsTitle, .iteration, .blue, to: .iterations(.group(g.fullPath))) }
                    if whole.wiki == true { DoorRow(T.wikiTitle, .wiki, .brown, to: .wiki(.group(g.fullPath), nil)) }
                }
                Section {
                    if let weak = whole.weak { DoorRow(T.weaknessesTitle, .shieldAlert, .red, value: weak.all > 0 ? String(weak.all) : nil, to: .vulnerabilities(.group(g.fullPath))) }
                    DoorRow(T.analyticsTitle, .chart, .indigo, to: .analytics(.group(g.fullPath)))
                }
                Section {
                    DoorRow(T.packagesTitle, .box, .orange, to: .packages(.group(g.fullPath)))
                    DoorRow(T.imagesTitle, .cube, .blue, to: .images(.group(g.fullPath)))
                    DoorRow(T.membersTitle, .users, .blue, to: .members(.group(g.fullPath)))
                    if whole.level ?? 0 >= 40 { DoorRow(T.manageTitle, .settings, .gray, to: .manage(.group(g.fullPath), nil)) }
                }
                if let top, inside.value?.cut == false {
                    Part(T.groveInside) {
                        GroveRows(node: top, open: session.grounds.open ?? [])
                        if top.count == 0, top.groups.isEmpty { Text(T.projectsEmpty).foregroundStyle(.secondary) }
                    }
                } else if inside.value == nil, inside.failure == nil { Part(T.groveInside) { ProgressView().frame(maxWidth: .infinity) } } else {
                    if !whole.subgroups.isEmpty { Part(T.groupSubgroups) { ForEach(whole.subgroups) { GroupRow(group: $0) } } }
                    Part(T.projectsTitle) {
                        ForEach(projects.items) { ProjectRow($0) }
                        ListEnd(projects, retry: load) { Text(T.projectsEmpty).foregroundStyle(.secondary) }
                    }
                }
            }
            .refreshable { await load() }
        }
        .page(named: whole.value?.group.name ?? path.split(separator: "/").last.map(String.init) ?? path)
        .visited(.group(path), whole.value?.group.name)
        .onChange(of: inside.value, initial: true) { top = inside.value?.planted() }
        .toolbar {
            if session.canWrite, whole.value?.level ?? 0 >= 30 { ToolbarItem { Newcomers(making: $making) } }
            if let url = whole.value.flatMap({ URL(string: $0.group.webUrl) }) { ToolbarItem { Menu { WebActions(url) } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } }
        }
        .sheet(item: $making) { what in
            switch what { case .project: ProjectEditor(under: whole.value?.group) { router.open(.project(ProjectID(path: $0.pathWithNamespace))) }; case .group: GroupEditor(under: whole.value?.group) { router.open(.group($0.fullPath)) } }
        }
        .task(id: session.changes) { await load() }
    }

    private func header(_ g: GitLabAPI.Group) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            PageTop(g.name) { Avatar(g.name, g.avatarUrl, size: 104, square: true) } under: {
                if let cut = g.fullPath.lastIndex(of: "/") { Steps(path: String(g.fullPath[..<cut])) } else { Text(g.fullPath).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                let (word, icon): (String, Icon) = switch g.visibility { case "public": (T.projectPublic, .world); case "internal": (T.projectInternal, .shield); default: (T.projectPrivate, .lock) }
                Meta(word, icon).padding(.top, 8)
            }
            if let about = g.description, !about.isEmpty { ProseView(about, in: Whereabouts(project: nil, group: g.fullPath)) }
        }
        .padding(.bottom, 4)
    }

    private func load() async {
        let path = path
        await whole.load("group \(path)", session) { [session] gitlab in
            let group = try await gitlab.get(Endpoint<GitLabAPI.Group>(.get, ["groups", path], query: ["with_projects": "false"]))
            async let subgroups = try? gitlab.all(Calls.subgroups(group.id), most: 200)
            async let level = try? gitlab.level(in: .group(group.fullPath), path: group.fullPath)
            async let epics = try? gitlab.page(Calls.epics(group.fullPath), 1, size: 1)
            async let wiki = try? gitlab.page(Calls.wiki(.group(group.fullPath)), 1, size: 1)
            async let weak = try? gitlab.severities(in: .group(group.fullPath), path: group.fullPath)
            async let iterates = session.iterates(in: .group(group.fullPath))
            return await Whole(group: group, subgroups: subgroups ?? [], epics: epics != nil, wiki: wiki != nil, level: level, weak: weak ?? nil, iterates: iterates)
        }
        guard let group = whole.value?.group else { return }
        await inside.load("grove \(path)", session) { try await $0.grove(under: group) }
        guard inside.value?.cut != false else { return }
        let id = group.id
        await projects.load("group projects \(path)", session) { try await Slice($0.page(Calls.projects(group: id), Int($1 ?? "1") ?? 1)) }
    }
}

/// A person: who they are and what they have been doing.
public struct UserScreen: View {
    @Environment(Session.self) private var session
    var username: String
    @State private var user = Loaded<User>()
    @State private var mood = Loaded<Mood>()
    @State private var events = Pages<Event>()

    public init(_ username: String) { self.username = username }

    public var body: some View {
        Showing(user, retry: load) { user in
            Grouped(glow: Avatar.color(of: user.name)) {
                Section { header(user) }.pageHead()
                Part(T.homeActivity) {
                    ForEach(events.items) { EventRow($0) }
                    ListEnd(events, retry: load) { Text(T.activityEmpty).foregroundStyle(.secondary) }
                }
            }
            .refreshable { await load() }
        }
        .page(named: user.value?.name ?? username)
        .visited(.user(username), user.value?.name)
        .toolbar { if let url = user.value?.webUrl.flatMap(URL.init(string:)) { ToolbarItem { Menu { WebActions(url) } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } } }
        .task { await load() }
    }

    private func header(_ user: User) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            PageTop(user.name) { Avatar(user, size: 84) } under: { Text("@" + user.username).font(.subheadline).foregroundStyle(.secondary).textSelection(.enabled) }
            if let mood = mood.value, !mood.isEmpty {
                VStack(alignment: .leading, spacing: 2) { MoodLine(mood); if let end = mood.clearStatusAt { Text(T.moodUntil(time: Ago.exact(end))).font(.footnote).foregroundStyle(.secondary) } }
            }
            if let bio = user.bio, !bio.isEmpty { Text(bio) }
            let job = user.jobTitle.flatMap { $0.isEmpty ? nil : $0 }, place = user.location.flatMap { $0.isEmpty ? nil : $0 }
            if job != nil || place != nil { Flow(spacing: 12) { if let job { Meta(job, .user) }; if let place { Meta(place, .mapPin) } } }
        }
        .padding(.bottom, 4)
    }

    private func load() async {
        let username = username
        await user.load("user \(username)", session) { gitlab in
            guard let found = try await gitlab.get(Endpoint<[User]>(.get, ["users"], query: ["username": username])).first else { throw Failure.notFound }
            // the list leaves the biography out
            return (try? await gitlab.get(Calls.user(found.id))) ?? found
        }
        guard let id = user.value?.id else { return }
        // a word about oneself is no reason to say that the page failed
        await mood.load("mood \(id)", session) { try await $0.get(Calls.mood(of: id)) }
        await events.load("events \(username)", session) { try await Slice($0.page(Calls.events(of: id), Int($1 ?? "1") ?? 1)) }
    }
}

/// One word after the host is a person or a group, and only the server knows which.
public struct OwnerScreen: View {
    @Environment(Session.self) private var session
    var name: String
    @State private var kind: String?
    public init(_ name: String) { self.name = name }

    public var body: some View {
        ZStack {
            switch kind {
            case "group": GroupScreen(name)
            case nil: Backdrop().overlay { ProgressView() }
            default: UserScreen(name)
            }
        }
        .task { kind = (try? await session.gitlab.get(Endpoint<GitLabAPI.Namespace>(.get, ["namespaces", name])).kind) ?? "user" }
    }
}
