import Design
import GitLabAPI
import Kit
import Markup
import Rounds
import SwiftUI
import Texts

/// A project's front page: what it is, the ways into it, its readme.
public struct ProjectScreen: View {
    nonisolated struct Whole: Codable, Sendable { var project: Project; var pipeline: Pipeline?; var readme: String?; var level: Int?; var weak: Severities?; var iterates: Bool? }
    @Environment(Router.self) private var router
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var id: ProjectID
    @State private var whole = Loaded<Whole>()
    @State private var starred: Bool?
    @State private var isGroup = false
    @State private var forking = false
    /// What is asked for after the page: it isn't worth waiting for.
    @State private var extras = Loaded<Extras>()
    nonisolated struct Extras: Codable, Sendable { var letters: Int; var tracks: Bool }

    public init(_ id: ProjectID) { self.id = id }

    public var body: some View {
        if isGroup { GroupScreen(id.raw) } else { page }
    }

    private var page: some View {
        Showing(whole, retry: load) { whole in
            let p = whole.project, pid = ProjectID(path: p.pathWithNamespace)
            Grouped(glow: Avatar.color(of: p.name)) {
                Section { header(p) }.pageHead()
                if let run = whole.pipeline { Section { PipelineRow(run, project: p.pathWithNamespace) } }
                if p.emptyRepo != true {
                    Section {
                        DoorRow(T.projectFiles, .folderFilled, .blue, value: p.defaultBranch, to: .tree(pid, ref: p.defaultBranch, path: ""))
                        DoorRow(T.projectCommits, .gitCommit, .indigo, to: .commits(pid, ref: p.defaultBranch))
                        DoorRow(T.projectBranches, .gitBranch, .pink, to: .branches(pid))
                        DoorRow(T.projectTags, .tag, .brown, to: .tags(pid))
                        DoorRow(T.compareTitle, .compare, .gray, to: .compare(pid, from: p.defaultBranch, to: nil))
                    }
                }
                Section {
                    if p.mergeRequestsEnabled != false { DoorRow(T.reviewsTitle, .gitPullRequest, .purple, to: .mergeRequests(pid)) }
                    if p.mergeTrainsEnabled == true { DoorRow(T.trainTitle, .train, .indigo, to: .train(pid, branch: nil)) }
                    if p.issuesEnabled != false { DoorRow(T.issuesTitle, .circleDot, .green, value: p.openIssuesCount.flatMap { $0 > 0 ? String($0) : nil }, to: .issues(pid)) }
                    if p.serviceDeskEnabled == true, let n = extras.value?.letters, n > 0 { DoorRow(T.deskTitle, .desk, .teal, value: String(n), to: .desk(pid)) }
                    if p.issuesEnabled != false {
                        DoorRow(T.boardsTitle, .board, .cyan, to: .board(.project(pid), nil))
                        DoorRow(T.milestonesTitle, .flag, .red, to: .milestones(.project(pid)))
                        if whole.iterates == true { DoorRow(T.iterationsTitle, .iteration, .blue, to: .iterations(.project(pid))) }
                    }
                    if p.jobsEnabled != false { DoorRow(T.pipelinesTitle, .rocket, .teal, to: .pipelines(pid)) }
                }
                if p.wikiEnabled != false || p.snippetsEnabled != false {
                    Section {
                        if p.wikiEnabled != false { DoorRow(T.wikiTitle, .wiki, .orange, to: .wiki(.project(pid), nil)) }
                        if p.snippetsEnabled != false { DoorRow(T.snippetsTitle, .snippet, .purple, to: .snippets(pid)) }
                    }
                }
                Section {
                    // what a project gives out, as far as it uses it
                    if p.emptyRepo != true, p.uses(\.releasesAccessLevel) { DoorRow(T.releasesTitle, .gift, .pink, to: .releases(pid)) }
                    if p.jobsEnabled != false, p.uses(\.environmentsAccessLevel) { DoorRow(T.environmentsTitle, .server, .green, to: .environments(pid)) }
                    if p.packagesEnabled != false, p.uses(\.packageRegistryAccessLevel) { DoorRow(T.packagesTitle, .box, .orange, to: .packages(.project(pid))) }
                    if p.containerRegistryEnabled == true, p.uses(\.containerRegistryAccessLevel) { DoorRow(T.imagesTitle, .cube, .blue, to: .images(.project(pid))) }
                }
                Section {
                    if let weak = whole.weak {
                        DoorRow(T.weaknessesTitle, .shieldAlert, .red, value: weak.all > 0 ? String(weak.all) : nil, to: .vulnerabilities(.project(pid)))
                        DoorRow(T.dependenciesTitle, .blocks, .brown, to: .dependencies(.project(pid)))
                    }
                    if extras.value?.tracks == true { DoorRow(T.faultsTitle, .bugReport, .red, to: .faults(pid)) }
                    if p.emptyRepo != true { DoorRow(T.analyticsTitle, .chart, .indigo, to: .analytics(.project(pid))) }
                }
                Section {
                    DoorRow(T.membersTitle, .users, .blue, to: .members(.project(pid)))
                    if whole.level ?? 0 >= 30 { DoorRow(T.manageTitle, .settings, .gray, to: .manage(.project(pid), nil)) }
                }
                if let readme = whole.readme { Part(p.readmePath ?? "README") { ProseView(readme, in: Whereabouts(project: p.pathWithNamespace, ref: p.defaultBranch, folder: folder(p.readmePath))).padding(.vertical, 8) } }
            }
            .refreshable { await load() }
        }
        .page(named: whole.value?.project.name ?? id.raw.split(separator: "/").last.map(String.init) ?? id.raw)
        .visited(.project((whole.value?.project.pathWithNamespace).map(ProjectID.init(path:)) ?? id), whole.value?.project.name)
        .toolbar { if let p = whole.value?.project { ToolbarItem { menu(p) } } }
        .sheet(isPresented: $forking) { if let p = whole.value?.project { ForkEditor(project: p) { router.open(.project(ProjectID(path: $0.pathWithNamespace))) } } }
        .task(id: session.changes) { await load() }
    }

    private func folder(_ path: String?) -> String { path?.split(separator: "/").dropLast().joined(separator: "/") ?? "" }

    /// Laid out as an app's page in the App Store.
    private func header(_ p: Project) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            PageTop(p.name) { Avatar(p.name, p.avatarUrl, size: 104, square: true) } under: {
                if let space = p.namespace, let path = space.fullPath { Steps(path: path, isPerson: space.kind == "user") }
                if session.canWrite {
                    Button { Task { await star(p) } } label: { Label(starred == true ? T.projectStarred : T.projectStar, starred == true ? .starFilled : .star).font(.subheadline.weight(.semibold)).contentTransition(.symbolEffect(.replace)) }
                        .buttonStyle(.bordered).buttonBorderShape(.capsule).tint(starred == true ? .yellow : Theme.accent)
                        .padding(.top, 12)
                }
            }
            if let about = p.description, !about.isEmpty { ProseView(about, in: Whereabouts(project: p.pathWithNamespace)) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    if p.archived == true { fact(T.projectState, .archive, T.projectArchived) }
                    switch p.visibility {
                    case "private": fact(T.projectAccess, .lock, T.projectPrivate)
                    case "internal": fact(T.projectAccess, .shield, T.projectInternal)
                    default: fact(T.projectAccess, .world, T.projectPublic)
                    }
                    if let n = p.starCount { fact(T.projectStars, .star, n.formatted(.number.notation(.compactName).locale(T.locale))) }
                    if let n = p.forksCount { fact(T.projectForks, .gitFork, String(n)) }
                    if let date = p.lastActivityAt { fact(T.projectUpdated, .clock, Ago.words(date), last: true) }
                }
            }
            .scrollClipDisabled()
            if let parent = p.forkedFromProject { NavigationLink(value: Place.project(ProjectID(path: parent.pathWithNamespace))) { Meta(T.projectForkOf(project: parent.pathWithNamespace), .gitFork) }.buttonStyle(.plain) }
            if let topics = p.topics, !topics.isEmpty { Flow { ForEach(topics, id: \.self) { Pill($0) } } }
        }
        .padding(.bottom, 4)
    }

    private func fact(_ title: String, _ icon: Icon, _ value: String, last: Bool = false) -> some View { Fact(title, icon, value, last: last) }

    private func menu(_ p: Project) -> some View {
        Menu {
            if let space = p.namespace?.fullPath { NavigationLink(value: p.namespace?.kind == "user" ? Place.user(space) : .group(space)) { Label(space, space.isEmpty ? .user : .usersGroup) } }
            if let url = URL(string: p.webUrl) { WebActions(url) }
            Divider()
            if session.canWrite, p.emptyRepo != true, p.uses(\.repositoryAccessLevel) { Button { forking = true } label: { Label(T.projectFork, .gitFork) } }
            if p.emptyRepo != true, let ref = p.defaultBranch { TakeItems(p.pathWithNamespace, ref: ref); inFiles(p); Divider() }
            if let ssh = p.sshUrlToRepo { Button { UIPasteboard.general.string = ssh; Haptics.tap() } label: { Label(T.projectCopySSH, .terminal2) } }
            if let http = p.httpUrlToRepo { Button { UIPasteboard.general.string = http; Haptics.tap() } label: { Label(T.projectCopyHTTP, .copy) } }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    /// The system's Files: the repository as a folder there.
    @ViewBuilder private func inFiles(_ p: Project) -> some View {
        if work.drawers.serves(session.account) {
            if work.drawers.holds(p.id, of: session.id) {
                Button { work.drawers.take(p.id, of: session.id); work.notice = Notice(T.filesHidden, .check, .good) } label: { Label(T.filesHide, .folder) }
            } else {
                Button {
                    do { try work.drawers.put(p, of: session.id); work.notice = Notice(T.filesShown, .folder, .good) } catch { work.notice = Notice(T.filesFull(count: Drawer.most), .alertTriangle, .bad) }
                } label: { Label(T.filesShow, .folder); Text(T.filesHint) }
            }
        }
    }

    private func star(_ p: Project) async {
        let on = starred != true
        // 304 means it was so already
        if await work.act(on ? T.projectStarredDone : nil, { _ = try await session.gitlab.run(Calls.star(id, on)) }) { starred = on }
    }

    private func load() async {
        let id = id
        await whole.load("project \(id.raw)", session) { [session] gitlab in
            let p = try await gitlab.get(Calls.project(id))
            async let level = try? gitlab.level(in: .project(id), path: p.pathWithNamespace)
            async let runs = p.jobsEnabled == false ? nil : try? gitlab.page(Calls.pipelines(id, ref: p.defaultBranch), 1, size: 1).items.first
            async let weak = try? gitlab.severities(in: .project(id), path: p.pathWithNamespace)
            async let iterates = p.issuesEnabled == false ? nil : session.iterates(in: .project(ProjectID(path: p.pathWithNamespace)))
            var readme: String?
            if let path = p.readmePath, let branch = p.defaultBranch, let file = try? await gitlab.get(Calls.file(id, path, ref: branch)), let data = file.data { readme = String(decoding: data, as: UTF8.self) }
            return Whole(project: p, pipeline: await runs, readme: readme, level: await level ?? p.permissions?.level, weak: await weak ?? nil, iterates: await iterates)
        }
        if let p = whole.value?.project, whole.value?.level ?? 0 >= 20 {
            await extras.load("extras \(id.raw)", session) { [session] gitlab in
                async let tracks = session.tracks(id)
                let letters = p.serviceDeskEnabled == true ? try? await gitlab.page(Calls.letters(in: id, state: "opened", search: ""), 1, size: 1) : nil
                return await Extras(letters: letters?.total ?? letters?.items.count ?? 0, tracks: tracks)
            }
        }
        // an address with several words may be a group's
        if whole.value == nil, whole.failure == .notFound, id.raw.contains("/"), (try? await session.gitlab.get(Endpoint<GitLabAPI.Namespace>(.get, ["namespaces", id.raw])).kind) == "group" { isGroup = true }
    }
}

/// One of the short facts under a page's name, as in the App Store.
struct Fact: View {
    var title: String
    var icon: Icon
    var value: String
    var last: Bool
    init(_ title: String, _ icon: Icon, _ value: String, last: Bool = false) { self.title = title; self.icon = icon; self.value = value; self.last = last }
    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 6) {
                Text(title.uppercased(with: T.locale)).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                Image(icon: icon).font(.title3.weight(.semibold)).foregroundStyle(.secondary).frame(height: 24)
                Text(value).font(.footnote).foregroundStyle(.secondary)
            }
            .lineLimit(1).padding(.horizontal, 16).frame(minWidth: 88)
            if !last { Divider().frame(height: 40) }
        }
        .accessibilityElement(children: .combine)
    }
}
