import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// A project's front page: what it is, the ways into it, its readme.
public struct ProjectScreen: View {
    nonisolated struct Whole: Codable, Sendable { var project: Project; var pipeline: Pipeline?; var readme: String? }
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var id: ProjectID
    @State private var whole = Loaded<Whole>()
    @State private var starred: Bool?
    @State private var isGroup = false

    public init(_ id: ProjectID) { self.id = id }

    public var body: some View {
        if isGroup { GroupScreen(id.raw) } else { page }
    }

    private var page: some View {
        Showing(whole, retry: load) { whole in
            let p = whole.project, pid = ProjectID(path: p.pathWithNamespace)
            GlassList {
                Section {
                    header(p)
                    if let run = whole.pipeline { PipelineRow(run, project: p.pathWithNamespace) }
                }
                Section {
                    if p.emptyRepo != true { DoorRow(T.projectFiles, .folder, Color(hex: 0x1D5FD1), value: p.defaultBranch, to: .tree(pid, ref: p.defaultBranch, path: "")) }
                    if p.mergeRequestsEnabled != false { DoorRow(T.reviewsTitle, .gitPullRequest, Color(hex: 0x6D2FDB), to: .mergeRequests(pid)) }
                    if p.issuesEnabled != false { DoorRow(T.issuesTitle, .circleDot, Color(hex: 0x15803D), value: p.openIssuesCount.flatMap { $0 > 0 ? String($0) : nil }, to: .issues(pid)) }
                    if p.jobsEnabled != false { DoorRow(T.pipelinesTitle, .rocket, Color(hex: 0xC2410C), to: .pipelines(pid)) }
                    if p.emptyRepo != true {
                        DoorRow(T.projectCommits, .gitCommit, Color(hex: 0x0B7285), to: .commits(pid, ref: p.defaultBranch))
                        DoorRow(T.projectBranches, .gitBranch, Color(hex: 0xBE185D), to: .branches(pid))
                    }
                }
                if let readme = whole.readme { Part(p.readmePath ?? "README") { ProseView(readme, in: Whereabouts(project: p.pathWithNamespace, ref: p.defaultBranch, folder: folder(p.readmePath))).padding(.vertical, 8) } }
            }
            .refreshable { await load() }
        }
        .screen(whole.value?.project.name ?? "")
        .toolbar { if let p = whole.value?.project { ToolbarItem { menu(p) } } }
        .task { await load() }
    }

    private func folder(_ path: String?) -> String { path?.split(separator: "/").dropLast().joined(separator: "/") ?? "" }

    private func header(_ p: Project) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 14) {
                Avatar(p.name, p.avatarUrl, size: 60, square: true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(p.name).font(Onest.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
                    if let space = p.namespace?.fullPath {
                        Text(space).font(Onest.footnote).foregroundStyle(Theme.text2)
                    }
                }
            }
            if let about = p.description, !about.isEmpty { ProseView(about, in: Whereabouts(project: p.pathWithNamespace)) }
            Flow(spacing: 10) {
                switch p.visibility {
                case "private": Meta(T.projectPrivate, .lock)
                case "internal": Meta(T.projectInternal, .shield)
                default: Meta(T.projectPublic, .world)
                }
                if let n = p.starCount, n > 0 { Meta(n.formatted(.number.notation(.compactName).locale(T.locale)), .star) }
                if let n = p.forksCount, n > 0 { Meta(String(n), .gitFork) }
                if p.archived == true { Pill(T.projectArchived, .archive, color: Theme.warn) }
                if let parent = p.forkedFromProject { Meta(T.projectForkOf(project: parent.pathWithNamespace), .gitFork) }
            }
            if let topics = p.topics, !topics.isEmpty { Flow { ForEach(topics, id: \.self) { Pill($0, color: Theme.accent) } } }
        }
        .padding(.vertical, 8)
    }

    private func menu(_ p: Project) -> some View {
        Menu {
            if session.canWrite { Button { Task { await star(p) } } label: { MenuLabel(starred == true ? T.projectUnstar : T.projectStar, starred == true ? .starFilled : .star) } }
            if let space = p.namespace?.fullPath { NavigationLink(value: p.namespace?.kind == "user" ? Place.user(space) : .group(space)) { MenuLabel(space, .usersGroup) } }
            if let url = URL(string: p.webUrl) { WebActions(url) }
            Divider()
            if let ssh = p.sshUrlToRepo { Button { UIPasteboard.general.string = ssh; Haptics.tap() } label: { MenuLabel(T.projectCopySSH, .terminal2) } }
            if let http = p.httpUrlToRepo { Button { UIPasteboard.general.string = http; Haptics.tap() } label: { MenuLabel(T.projectCopyHTTP, .copy) } }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    private func star(_ p: Project) async {
        let on = starred != true
        // 304 means it was so already
        if await work.act(on ? T.projectStarredDone : nil, { _ = try await session.gitlab.run(Calls.star(id, on)) }) { starred = on }
    }

    private func load() async {
        let id = id
        await whole.load("project \(id.raw)", session) { gitlab in
            let p = try await gitlab.get(Calls.project(id))
            async let runs = p.jobsEnabled == false ? nil : try? gitlab.page(Calls.pipelines(id, ref: p.defaultBranch), 1, size: 1).items.first
            var readme: String?
            if let path = p.readmePath, let branch = p.defaultBranch, let file = try? await gitlab.get(Calls.file(id, path, ref: branch)), let data = file.data { readme = String(decoding: data, as: UTF8.self) }
            return Whole(project: p, pipeline: await runs, readme: readme)
        }
        // an address with several words may be a group's
        if whole.value == nil, whole.failure == .notFound, id.raw.contains("/"), (try? await session.gitlab.get(Endpoint<GitLabAPI.Namespace>(.get, ["namespaces", id.raw])).kind) == "group" { isGroup = true }
    }
}
