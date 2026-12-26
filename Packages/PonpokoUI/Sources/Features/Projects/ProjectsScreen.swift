import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// Projects and groups the person belongs to, and everything the instance shows.
public struct ProjectsScreen: View {
    @Environment(Session.self) private var session
    @State private var projects = Pages<Project>()
    @State private var groups = Pages<GitLabAPI.Group>()
    @State private var tab = Tab.mine
    @State private var search = ""
    @State private var asked = ""
    enum Tab: Hashable { case mine, starred, groups, all }

    public init() {}
    private struct Key: Hashable { var tab: Tab; var search: String }

    public var body: some View {
        Feed {
            if tab == .groups {
                OldNote(from: groups.from, failure: groups.failure)
                ForEach(groups.items) { GroupRow(group: $0) }
                ListEnd(groups, retry: load) { Blank(.usersGroup, asked.isEmpty ? T.projectsEmptyGroups : T.searchNothing) }
            } else {
                OldNote(from: projects.from, failure: projects.failure)
                ForEach(projects.items) { ProjectRow($0) }
                ListEnd(projects, retry: load) { Blank(tab == .starred ? .star : .folders, asked.isEmpty ? (tab == .starred ? T.projectsEmptyStarred : T.projectsEmpty) : T.searchNothing) }
            }
        }
        .refreshable { await load() }
        .searchable(text: $search, prompt: T.projectsSearch)
        .topBar { Categories($tab, [.init(.mine, T.projectsMine, .userFilled, .blue), .init(.starred, T.projectsStarred, .starFilled, .yellow), .init(.groups, T.projectsGroups, .usersGroup, .purple), .init(.all, T.projectsAll, .world, .teal)]) }
        .screen(T.projectsTitle, large: true)
        .task(id: search) { if (try? await Task.sleep(for: .milliseconds(search.isEmpty ? 0 : 350))) != nil { asked = search } }
        .task(id: Key(tab: tab, search: asked)) { projects.clear(); groups.clear(); await load() }
    }

    private func load() async {
        let word = asked.isEmpty ? nil : asked
        if tab == .groups {
            await groups.load(word == nil ? "groups" : nil, session) { try await Slice($0.page(Calls.groups(search: word), Int($1 ?? "1") ?? 1)) }
        } else {
            let list: Calls.ProjectList = tab == .mine ? .mine : tab == .starred ? .starred : .all
            await projects.load(word == nil ? "projects \(list.rawValue)" : nil, session) { try await Slice($0.page(Calls.projects(list, search: word), Int($1 ?? "1") ?? 1)) }
        }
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
    nonisolated struct Whole: Codable, Sendable { var group: GitLabAPI.Group; var subgroups: [GitLabAPI.Group]; var epics: Bool?; var wiki: Bool? }
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    var path: String
    @State private var whole = Loaded<Whole>()
    @State private var projects = Pages<Project>()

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
                    if whole.wiki == true { DoorRow(T.wikiTitle, .wiki, .brown, to: .wiki(.group(g.fullPath), nil)) }
                }
                if !whole.subgroups.isEmpty { Part(T.groupSubgroups) { ForEach(whole.subgroups) { GroupRow(group: $0) } } }
                Part(T.projectsTitle) {
                    ForEach(projects.items) { ProjectRow($0) }
                    ListEnd(projects, retry: load) { Text(T.projectsEmpty).foregroundStyle(.secondary) }
                }
            }
            .listSectionSpacing(20)
            .refreshable { await load() }
        }
        .screen("")
        .toolbar { if let url = whole.value.flatMap({ URL(string: $0.group.webUrl) }) { ToolbarItem { Menu { WebActions(url) } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } } }
        .task { await load() }
    }

    private func header(_ g: GitLabAPI.Group) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            PageTop(g.name) { Avatar(g.name, g.avatarUrl, size: 104, square: true) } under: {
                // a subgroup leads back up to what it is in
                if let cut = g.fullPath.lastIndex(of: "/") {
                    let above = String(g.fullPath[..<cut])
                    Button { router.open(.group(above)) } label: { Text(above).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }.buttonStyle(.plain)
                } else { Text(g.fullPath).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                let (word, icon): (String, Icon) = switch g.visibility { case "public": (T.projectPublic, .world); case "internal": (T.projectInternal, .shield); default: (T.projectPrivate, .lock) }
                Meta(word, icon).padding(.top, 8)
            }
            if let about = g.description, !about.isEmpty { ProseView(about, in: Whereabouts(project: nil, group: g.fullPath)) }
        }
        .padding(.bottom, 4)
    }

    private func load() async {
        let path = path
        await whole.load("group \(path)", session) { gitlab in
            let group = try await gitlab.get(Endpoint<GitLabAPI.Group>(.get, ["groups", path], query: ["with_projects": "false"]))
            async let subgroups = try? gitlab.all(Calls.subgroups(group.id), most: 200)
            async let epics = try? gitlab.page(Calls.epics(group.fullPath), 1, size: 1)
            async let wiki = try? gitlab.page(Calls.wiki(.group(group.fullPath)), 1, size: 1)
            return await Whole(group: group, subgroups: subgroups ?? [], epics: epics != nil, wiki: wiki != nil)
        }
        guard let id = whole.value?.group.id else { return }
        await projects.load("group projects \(path)", session) { try await Slice($0.page(Calls.projects(group: id), Int($1 ?? "1") ?? 1)) }
    }
}

/// A person: who they are and what they have been doing.
public struct UserScreen: View {
    @Environment(Session.self) private var session
    var username: String
    @State private var user = Loaded<User>()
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
        .screen("")
        .toolbar { if let url = user.value?.webUrl.flatMap(URL.init(string:)) { ToolbarItem { Menu { WebActions(url) } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } } }
        .task { await load() }
    }

    private func header(_ user: User) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            PageTop(user.name) { Avatar(user, size: 84) } under: { Text("@" + user.username).font(.subheadline).foregroundStyle(.secondary).textSelection(.enabled) }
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
