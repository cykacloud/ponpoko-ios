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
        GlassList {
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
        .topBar { Chips($tab, [.init(.mine, T.projectsMine), .init(.starred, T.projectsStarred), .init(.groups, T.projectsGroups), .init(.all, T.projectsAll)]) }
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
            HStack(spacing: 12) {
                Avatar(group.name, group.avatarUrl, size: 40, square: true)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(group.name).font(Onest.body.weight(.medium)).foregroundStyle(Theme.text).lineLimit(1)
                        if group.visibility == "private" { IconView(.lock, size: 14, relativeTo: .caption).foregroundStyle(Theme.text3) }
                    }
                    Text(group.description.flatMap { $0.isEmpty ? nil : Prose.summary($0, most: 80) } ?? group.fullPath).font(Onest.caption).foregroundStyle(Theme.text2).lineLimit(1)
                }
            }
            .padding(.vertical, 2)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A group: its subgroups and projects.
public struct GroupScreen: View {
    nonisolated struct Whole: Codable, Sendable { var group: GitLabAPI.Group; var subgroups: [GitLabAPI.Group] }
    @Environment(Session.self) private var session
    var path: String
    @State private var whole = Loaded<Whole>()
    @State private var projects = Pages<Project>()

    public init(_ path: String) { self.path = path }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            GlassList {
                Section {
                    HStack(spacing: 14) {
                        Avatar(whole.group.name, whole.group.avatarUrl, size: 60, square: true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(whole.group.name).font(Onest.title3.weight(.bold))
                            Text(whole.group.fullPath).font(Onest.footnote).foregroundStyle(Theme.text2)
                        }
                    }
                    .padding(.vertical, 6)
                    if let about = whole.group.description, !about.isEmpty { ProseView(about, in: Whereabouts(project: nil)) }
                }
                if !whole.subgroups.isEmpty { Part(T.groupSubgroups) { ForEach(whole.subgroups) { GroupRow(group: $0) } } }
                Part(T.projectsTitle) {
                    ForEach(projects.items) { ProjectRow($0) }
                    ListEnd(projects, retry: load) { Text(T.projectsEmpty).font(Onest.subheadline).foregroundStyle(Theme.text2) }
                }
            }
            .refreshable { await load() }
        }
        .screen(whole.value?.group.name ?? "")
        .toolbar { if let url = whole.value.flatMap({ URL(string: $0.group.webUrl) }) { ToolbarItem { Menu { WebActions(url) } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } } }
        .task { await load() }
    }

    private func load() async {
        let path = path
        await whole.load("group \(path)", session) { gitlab in
            let group = try await gitlab.get(Endpoint<GitLabAPI.Group>(.get, ["groups", path], query: ["with_projects": "false"]))
            return Whole(group: group, subgroups: (try? await gitlab.all(Calls.subgroups(group.id), most: 200)) ?? [])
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
            GlassList {
                Section {
                    HStack(spacing: 15) {
                        Avatar(user, size: 68)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(user.name).font(Onest.title2.weight(.bold))
                            Text("@" + user.username).font(Onest.subheadline).foregroundStyle(Theme.text2).textSelection(.enabled)
                        }
                    }
                    .padding(.vertical, 6)
                    if let bio = user.bio, !bio.isEmpty { Text(bio).font(Onest.body) }
                    if let job = user.jobTitle, !job.isEmpty { Meta(job, .user) }
                    if let place = user.location, !place.isEmpty { Meta(place, .mapPin) }
                }
                Part(T.homeActivity) {
                    ForEach(events.items) { EventRow($0) }
                    ListEnd(events, retry: load) { Text(T.activityEmpty).font(Onest.subheadline).foregroundStyle(Theme.text2) }
                }
            }
            .refreshable { await load() }
        }
        .screen("@" + username)
        .toolbar { if let url = user.value?.webUrl.flatMap(URL.init(string:)) { ToolbarItem { Menu { WebActions(url) } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } } }
        .task { await load() }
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
