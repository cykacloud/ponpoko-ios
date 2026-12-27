import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// The settings of one project, group or instance on the screen: a change is seen at once and taken back when the server refuses.
@Observable
final class Console {
    let space: Space
    let loaded = Loaded<Setup>()
    private let key: String
    private let ask: Endpoint<Setup>
    private let tell: ([String: JSON]) -> Endpoint<Setup>

    init(_ space: Space) { self.space = space; key = "setup \(space.key)"; ask = Calls.settings(space); tell = { Calls.update(space, settings: $0) } }
    /// How the instance looks is asked for apart from the rest of it.
    init(looksOf space: Space) { self.space = space; key = "looks \(space.key)"; ask = Calls.appearance; tell = { Calls.update(appearance: $0) } }

    func load(_ session: Session) async { await loaded.load(key, session) { [ask] in try await $0.get(ask) } }

    @discardableResult
    func set(_ fields: [String: JSON], _ session: Session, _ work: Workspace) async -> Bool {
        let before = loaded.value
        for (key, value) in fields { loaded.value?[key] = value }
        var fresh: Setup?
        let ok = await work.act(nil) { fresh = try await session.gitlab.get(tell(fields)) }
        if ok { if let fresh { loaded.value = fresh }; session.changes += 1 } else { loaded.value = before }
        return ok
    }
}

/// A page of settings. What a server doesn't have, by its version or tier, it doesn't say, and that row isn't there.
struct SetupPage<Content: View>: View {
    @Environment(Session.self) private var session
    var title: String
    var desk: Console
    @ViewBuilder var content: (Setup) -> Content

    var body: some View {
        Showing(desk.loaded, retry: { await desk.load(session) }) { setup in
            Grouped {
                OldNote(from: desk.loaded.from, failure: desk.loaded.failure)
                content(setup)
            }
            .refreshable { await desk.load(session) }
            .disabled(!session.canWrite)
        }
        .screen(title)
        .task { await desk.load(session) }
    }
}

struct SetupSwitch: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var title: String
    var text: String?
    var key: String
    var desk: Console
    init(_ title: String, _ text: String? = nil, _ key: String, _ desk: Console) { self.title = title; self.text = text; self.key = key; self.desk = desk }
    var body: some View {
        if let on = desk.loaded.value?.on(key) { Switch(title, text, Binding { on } set: { new in Task { await desk.set([key: .bool(new)], session, work) } }) }
    }
}

struct SetupChoice: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var title: String
    var key: String
    var options: [(String, String)]
    var desk: Console
    init(_ title: String, _ key: String, _ options: [(String, String)], _ desk: Console) { self.title = title; self.key = key; self.options = options; self.desk = desk }
    var body: some View {
        if let now = desk.loaded.value?.text(key) {
            Picker(title, selection: Binding { now } set: { new in Task { await desk.set([key: .string(new)], session, work) } }) {
                ForEach(options, id: \.0) { Text($0.1).tag($0.0) }
                // a word of a newer server is shown as it is
                if !options.contains(where: { $0.0 == now }) { Text(now).tag(now) }
            }
        }
    }
}

/// A line that opens a sheet to write in.
struct SetupText: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var title: String
    var prompt: String
    var key: String
    var text: String?
    var long: Bool
    var number: Bool
    var desk: Console
    @State private var writing = false
    init(_ title: String, _ prompt: String = "", _ key: String, long: Bool = false, number: Bool = false, about text: String? = nil, _ desk: Console) { self.title = title; self.prompt = prompt; self.key = key; self.long = long; self.number = number; self.text = text; self.desk = desk }

    var body: some View {
        // an empty text comes as nothing at all, so a long one is offered wherever its page is
        if desk.loaded.value?.has(key) == true || long {
            let now = desk.loaded.value?.text(key) ?? ""
            Button { writing = true } label: { LabeledContent(title) { Text(now.isEmpty ? T.setupUsual : long ? now.split(separator: "\n").first.map(String.init) ?? "" : now).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }.contentShape(.rect) }
                .foregroundStyle(.primary)
                .sheet(isPresented: $writing) { Writer(title: title, prompt: prompt, about: text, long: long, number: number, text: now) { new in await desk.set([key: number ? Int(new).map(JSON.int) ?? .null : .string(new)], session, work) } }
        }
    }

    private struct Writer: View {
        var title: String
        var prompt: String
        var about: String?
        var long: Bool
        var number: Bool
        @State var text: String
        var done: (String) async -> Bool
        @FocusState private var focused: Bool
        var body: some View {
            EditSheet(title, ready: !number || text.isEmpty || Int(text) != nil) { await done(text) } content: {
                Section {
                    TextField(title, text: $text, prompt: Text(verbatim: prompt), axis: .vertical).font(Mono.body).lineLimit(long ? 6...16 : 1...3)
                        .autocorrectionDisabled().textInputAutocapitalization(.never).keyboardType(number ? .numberPad : .default).focused($focused)
                } footer: { if let about { Text(about) } }
            }
            .presentationDetents([.medium, .large])
            .onAppear { focused = true }
        }
    }
}

// MARK: pages

struct FeaturesScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var desk: Console
    init(project: ProjectID) { _desk = State(initialValue: Console(.project(project))) }

    var body: some View {
        SetupPage(title: T.manageFeatures, desk: desk) { setup in
            Part(footer: T.featuresHint) {
                row(T.featureCode, .code, .blue, "repository", setup)
                row(T.reviewsTitle, .gitPullRequest, .purple, "merge_requests", setup)
                row(T.projectForks, .gitFork, .gray, "forking", setup)
                row(T.pipelinesTitle, .rocket, .teal, "builds", setup)
            }
            Section {
                row(T.issuesTitle, .circleDot, .green, "issues", setup)
                row(T.wikiTitle, .wiki, .orange, "wiki", setup)
                row(T.snippetsTitle, .snippet, .purple, "snippets", setup)
            }
            Section {
                row(T.releasesTitle, .gift, .pink, "releases", setup)
                row(T.environmentsTitle, .server, .green, "environments", setup)
                row(T.packagesTitle, .box, .orange, "package_registry", setup)
                row(T.imagesTitle, .cube, .blue, "container_registry", setup)
                row(T.flagsTitle, .toggle, .green, "feature_flags", setup)
                row(T.statesTitle, .blocks, .purple, "infrastructure", setup)
                row(T.sitesTitle, .browser, .blue, "pages", setup)
            }
            Section {
                row(T.featureAnalytics, .activity, .indigo, "analytics", setup)
                row(T.featureSecurity, .shieldLock, .red, "security_and_compliance", setup)
                row(T.featureMonitor, .stopwatch, .cyan, "monitor", setup)
                SetupSwitch("Git LFS", T.featureLFS, "lfs_enabled", desk)
            }
        }
    }

    @ViewBuilder private func row(_ title: String, _ icon: Icon, _ color: Color, _ name: String, _ setup: Setup) -> some View {
        let key = name + "_access_level"
        if let now = setup.text(key) {
            // of a private project "everybody" are its members just as well
            let all = setup.text("visibility") != "private"
            Picker(selection: Binding { now } set: { new in Task { await desk.set([key: .string(new)], session, work) } }) {
                if name == "pages" { Text(T.featurePublic).tag("public") }
                Text(all || name == "pages" ? T.featureEverybody : T.featureOn).tag("enabled")
                if all || now == "private" { Text(T.featureMembers).tag("private") }
                Text(T.featureOff).tag("disabled")
            } label: { TileLabel(title, icon, color) }
        }
    }
}

struct MergingScreen: View {
    @State private var desk: Console
    init(project: ProjectID) { _desk = State(initialValue: Console(.project(project))) }

    var body: some View {
        SetupPage(title: T.manageMerging, desk: desk) { _ in
            Section {
                SetupChoice(T.mergingMethod, "merge_method", [("merge", T.mergingMerge), ("rebase_merge", T.mergingRebase), ("ff", T.mergingFast)], desk)
                SetupChoice(T.mergingSquash, "squash_option", [("never", T.squashNever), ("default_off", T.squashOff), ("default_on", T.squashOn), ("always", T.squashAlways)], desk)
            }
            Part(T.mergingBefore) {
                SetupSwitch(T.mergingPipeline, nil, "only_allow_merge_if_pipeline_succeeds", desk)
                SetupSwitch(T.mergingSkipped, nil, "allow_merge_on_skipped_pipeline", desk)
                SetupSwitch(T.mergingThreads, nil, "only_allow_merge_if_all_discussions_are_resolved", desk)
            }
            Section {
                SetupSwitch(T.mergingBranch, T.mergingBranchText, "remove_source_branch_after_merge", desk)
                SetupSwitch(T.mergingOutdated, T.mergingOutdatedText, "resolve_outdated_diff_discussions", desk)
                SetupSwitch(T.mergingIssues, T.mergingIssuesText, "autoclose_referenced_issues", desk)
                SetupSwitch(T.mergingLink, T.mergingLinkText, "printing_merge_request_link_enabled", desk)
                SetupSwitch(T.mergingResults, nil, "merge_pipelines_enabled", desk)
                SetupSwitch(T.mergingTrains, nil, "merge_trains_enabled", desk)
            }
            Part(T.mergingTemplates, footer: T.mergingTemplatesHint) {
                SetupText(T.mergingMergeText, "Merge branch '%{source_branch}' into '%{target_branch}'", "merge_commit_template", long: true, desk)
                SetupText(T.mergingSquashText, "%{title}", "squash_commit_template", long: true, desk)
                SetupText(T.mergingSuggestionText, "Apply %{suggestions_count} suggestion(s)", "suggestion_commit_message", long: true, desk)
            }
        }
    }
}

struct CIScreen: View {
    @State private var desk: Console
    init(project: ProjectID) { _desk = State(initialValue: Console(.project(project))) }

    var body: some View {
        SetupPage(title: T.manageCi, desk: desk) { _ in
            Section {
                SetupText(T.ciFile, ".gitlab-ci.yml", "ci_config_path", about: T.ciFileText, desk)
                SetupText(T.ciTimeout, "3600", "build_timeout", number: true, about: T.ciTimeoutText, desk)
                SetupText(T.ciDepth, "20", "ci_default_git_depth", number: true, about: T.ciDepthText, desk)
            }
            Section {
                SetupSwitch(T.ciPublic, T.ciPublicText, "public_jobs", desk)
                Cancelling(desk: desk)
                SetupSwitch(T.ciForward, T.ciForwardText, "ci_forward_deployment_enabled", desk)
                SetupSwitch(T.ciRollback, nil, "ci_forward_deployment_rollback_allowed", desk)
                SetupSwitch(T.ciArtifacts, T.ciArtifactsText, "keep_latest_artifact", desk)
                SetupSwitch(T.ciCaches, nil, "ci_separated_caches", desk)
                SetupSwitch(T.ciForks, nil, "ci_allow_fork_pipelines_to_run_in_parent_project", desk)
            }
            Part(T.runnersTitle) {
                SetupSwitch(T.ciShared, nil, "shared_runners_enabled", desk)
                SetupSwitch(T.ciGroup, nil, "group_runners_enabled", desk)
            }
            Part(footer: T.ciAutoText) { SetupSwitch("Auto DevOps", nil, "auto_devops_enabled", desk) }
        }
    }

    /// The one switch the server keeps as a word.
    private struct Cancelling: View {
        @Environment(Session.self) private var session
        @Environment(Workspace.self) private var work
        var desk: Console
        var body: some View {
            if let now = desk.loaded.value?.text("auto_cancel_pending_pipelines") {
                Switch(T.ciCancel, T.ciCancelText, Binding { now == "enabled" } set: { on in Task { await desk.set(["auto_cancel_pending_pipelines": .string(on ? "enabled" : "disabled")], session, work) } })
            }
        }
    }
}

// MARK: general

enum Reach {
    static let all = ["private", "internal", "public"]
    static func words(_ raw: String?) -> String { switch raw { case "public": T.projectPublic; case "internal": T.projectInternal; default: T.projectPrivate } }
    static func text(_ raw: String?) -> String { switch raw { case "public": T.reachPublic; case "internal": T.reachInternal; default: T.reachPrivate } }
    static func icon(_ raw: String?) -> Icon { switch raw { case "public": .world; case "internal": .shield; default: .lock } }
}

struct GeneralScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(Router.self) private var router
    var space: Space
    @State private var desk: Console
    @State private var editing = false
    @State private var branch = false
    @State private var moving = false
    @State private var level = 0
    @State private var asks: Asks?
    @State private var typed = ""
    private enum Asks: Hashable { case reach(String), archive, delete, move(GitLabAPI.Namespace) }

    init(space: Space) { self.space = space; _desk = State(initialValue: Console(space)) }

    var body: some View {
        SetupPage(title: T.manageGeneral, desk: desk) { setup in
            Section {
                Button { editing = true } label: {
                    HStack(spacing: 12) {
                        NamedRow(setup.text("name") ?? "", setup.text("description") ?? T.setupNoAbout) { Avatar(setup.text("name") ?? "", setup.text("avatar_url"), size: 56, square: true) }
                        Text(T.commonEdit).foregroundStyle(Theme.accent)
                    }
                    .contentShape(.rect)
                }
                .foregroundStyle(.primary)
            }
            Section {
                Picker(T.projectAccess, selection: Binding { setup.text("visibility") ?? "private" } set: { asks = .reach($0) }) { ForEach(Reach.all, id: \.self) { Label(Reach.words($0), Reach.icon($0)).tag($0) } } currentValueLabel: { Text(Reach.words(setup.text("visibility") ?? "private")) }
                if space.project != nil, let now = setup.text("default_branch") { Button { branch = true } label: { LabeledContent(T.setupMainBranch, value: now).contentShape(.rect) }.foregroundStyle(.primary) }
            } footer: { Text(Reach.text(setup.text("visibility"))) }
            Section {
                SetupSwitch(T.setupRequests, nil, "request_access_enabled", desk)
                SetupSwitch(T.setupEmails, nil, "emails_enabled", desk)
                if space.isGroup {
                    SetupChoice(T.setupMakesProjects, "project_creation_level", [("noone", T.rankNobody), ("owner", T.rankOwners), ("maintainer", T.rankMaintainers), ("developer", T.rankDevelopers)], desk)
                    SetupChoice(T.setupMakesGroups, "subgroup_creation_level", [("owner", T.rankOwners), ("maintainer", T.rankMaintainers)], desk)
                    SetupSwitch(T.setupTwoFactor, nil, "require_two_factor_authentication", desk)
                    SetupSwitch(T.setupShareLock, nil, "share_with_group_lock", desk)
                    SetupSwitch(T.setupMentions, nil, "mentions_disabled", desk)
                }
            }
            danger(setup)
        }
        .sheet(isPresented: $editing) { AboutEditor(desk: desk) }
        .sheet(isPresented: $branch) { if let id = space.project { BranchPicker(T.setupMainBranch, project: id, chosen: desk.loaded.value?.text("default_branch")) { new in Task { await desk.set(["default_branch": .string(new)], session, work) } } } }
        .sheet(isPresented: $moving) { MoveSheet { asks = .move($0); return true } }
        .confirmationDialog(question.0, isPresented: Binding { asks != nil && asks != .delete } set: { if !$0 { asks = nil } }, titleVisibility: .visible, presenting: asks) { asks in
            switch asks {
            case let .reach(new): Button(Reach.words(new), role: new == "public" ? .destructive : nil) { Task { await desk.set(["visibility": .string(new)], session, work) } }
            case .archive: Button(isArchived ? T.setupUnarchive : T.setupArchive) { Task { await archive() } }
            case let .move(to): Button(T.setupMove, role: .destructive) { Task { await move(to) } }
            case .delete: EmptyView()
            }
        } message: { _ in Text(question.1) }
        // such a thing isn't done by one tap: its name is typed, as on the web
        .alert(space.isGroup ? T.setupDeleteGroup : T.setupDeleteProject, isPresented: Binding { asks == .delete } set: { if !$0 { asks = nil } }) {
            TextField(name, text: $typed).autocorrectionDisabled().textInputAutocapitalization(.never)
            Button(T.commonDelete, role: .destructive) { Task { await delete() } }.disabled(typed != name)
            Button(T.commonCancel, role: .cancel) {}
        } message: { Text(T.setupDeleteText(name: name)) }
        .task { level = (try? await session.gitlab.level(in: space, path: path())) ?? 0 }
    }

    private var name: String { desk.loaded.value?.text("path") ?? "" }
    private var isArchived: Bool { desk.loaded.value?.on("archived") == true }
    private func path() async throws -> String { if let id = space.project { try await session.path(of: id) } else { space.raw } }
    private var question: (String, String) {
        switch asks {
        case let .reach(new): (T.reachAsk(reach: Reach.words(new)), Reach.text(new))
        case .archive: (isArchived ? T.setupUnarchiveAsk : T.setupArchiveAsk, isArchived ? T.setupUnarchiveText : T.setupArchiveText)
        case let .move(to): (T.setupMoveAsk(place: to.fullPath ?? to.name), T.setupMoveText)
        default: ("", "")
        }
    }

    @ViewBuilder private func danger(_ setup: Setup) -> some View {
        if level >= 50 {
            if let day = setup.text("marked_for_deletion_on") {
                Section { Button(T.setupRestore) { Task { await restore() } } } header: { Text(T.setupGoing(day: Day.words(day))).foregroundStyle(Theme.bad) }
            } else {
                Section {
                    if space.project != nil {
                        Button(isArchived ? T.setupUnarchive : T.setupArchive) { asks = .archive }
                        Button(T.setupMove) { moving = true }
                    }
                    Button(space.isGroup ? T.setupDeleteGroup : T.setupDeleteProject, role: .destructive) { typed = ""; asks = .delete }
                }
            }
        }
    }

    private func archive() async {
        guard let id = space.project else { return }
        let on = !isArchived
        if await work.act(nil, { try await session.gitlab.run(Calls.archive(id, on)) }) { desk.loaded.value?["archived"] = .bool(on); session.changes += 1 }
    }
    private func move(_ to: GitLabAPI.Namespace) async {
        var moved: Project?
        guard let id = space.project, await work.act(T.setupMoved, { moved = try await session.gitlab.get(Calls.transfer(id, to: String(to.id))) }), let moved else { return }
        session.changes += 1
        // its address is another one now, and the screens under this one are of the old
        router.path = NavigationPath()
        router.open(.project(ProjectID(path: moved.pathWithNamespace)))
    }
    private func restore() async {
        guard await work.act(T.setupRestored, { try await session.gitlab.run(Calls.restore(space)) }) else { return }
        // what waits to be deleted lives at another address, and with this it goes back to its own
        router.path = NavigationPath()
        session.changes += 1
    }
    private func delete() async {
        guard await work.act(T.setupDeleted, { try await session.gitlab.run(Calls.delete(space)) }) else { return }
        router.path = NavigationPath()
        session.changes += 1
    }
}

private struct AboutEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var desk: Console
    @State private var name: String
    @State private var about: String
    @State private var topics: String

    init(desk: Console) {
        self.desk = desk
        let s = desk.loaded.value
        _name = State(initialValue: s?.text("name") ?? "")
        _about = State(initialValue: s?.text("description") ?? "")
        _topics = State(initialValue: s?.words("topics").joined(separator: ", ") ?? "")
    }

    var body: some View {
        EditSheet(T.commonEdit, ready: !name.allSatisfy(\.isWhitespace), save: save) {
            Section {
                TextField(T.setupName, text: $name).font(.headline)
                TextField(T.issueDescription, text: $about, axis: .vertical).lineLimit(3...12)
            }
            if !desk.space.isGroup { Section { TextField(T.setupTopics, text: $topics).autocorrectionDisabled().textInputAutocapitalization(.never) } footer: { Text(T.setupTopicsHint) } }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() async -> Bool {
        var fields: [String: JSON] = ["name": .string(name), "description": .string(about)]
        if !desk.space.isGroup { fields["topics"] = .list(topics.split(separator: ",").map { .string($0.trimmingCharacters(in: .whitespaces)) }) }
        return await desk.set(fields, session, work)
    }
}

private struct MoveSheet: View {
    var choose: (GitLabAPI.Namespace) async -> Bool
    var body: some View {
        Choosing(T.setupMoveTo) { gitlab, word, n in try await gitlab.page(Calls.namespaces(word), n) } choose: { await choose($0) } row: { (n: GitLabAPI.Namespace) in
            NamedRow(n.name, n.fullPath ?? "") { Avatar(n.name, n.avatarUrl, size: 36, square: true) }
        }
    }
}
