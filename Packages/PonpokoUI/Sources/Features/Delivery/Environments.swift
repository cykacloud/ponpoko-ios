import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// Where a project runs, and what of it runs there now.
public struct EnvironmentsScreen: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    var project: ProjectID
    @State private var pages = Pages<DeployEnvironment>()
    @State private var stopped = false
    @State private var search = ""
    @State private var asked = ""
    @State private var writing = false
    @State private var freezes: [Freeze] = []

    public init(_ project: ProjectID) { self.project = project }
    private nonisolated struct Key: Hashable { var stopped: Bool; var asked: String; var changes: Int }

    public var body: some View {
        // `review/one` and `review/two` stand together under `review`
        let folders = Dictionary(grouping: pages.items) { $0.folder ?? "" }
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            FrostNote(freezes, project, apart: false)
            ForEach(folders[""] ?? []) { EnvironmentRow(environment: $0, project: project) }
            ForEach(folders.keys.filter { !$0.isEmpty }.sorted(), id: \.self) { name in
                Section(name) { ForEach(folders[name] ?? []) { EnvironmentRow(environment: $0, project: project) } }
            }
            ListEnd(pages, retry: load) { if asked.isEmpty, !stopped { Blank(.server, T.environmentsEmpty, T.environmentsEmptyText) } else { Blank(.server, T.searchNothing) } }
        }
        .refreshable { await load() }
        .watches(freezes: $freezes, of: project)
        .looks(for: $search, prompt: T.environmentsSearch, $asked)
        .topBar { Segments($stopped, [(false, T.environmentActive), (true, T.environmentStopped)]) }
        .screen(T.environmentsTitle)
        .toolbar { if session.canWrite { ToolbarItem { Button { writing = true } label: { Image(icon: .plus) }.accessibilityLabel(T.environmentNew) } } }
        .sheet(isPresented: $writing) { EnvironmentEditor(project: project, environment: nil) { router.open(.environment(project, $0.id)) } }
        .keeping(every: 60, id: Key(stopped: stopped, asked: asked, changes: session.changes), load)
        .onChange(of: Key(stopped: stopped, asked: asked, changes: 0)) { pages.clear() }
    }

    private func load() async {
        let (project, stopped, asked) = (project, stopped, asked)
        await pages.load(asked.isEmpty ? "environments \(project.raw) \(stopped)" : nil, session) { [session] gitlab, after in
            // the server looks from three letters on
            var found = try await gitlab.environments(session.path(of: project), stopped: stopped, search: asked, after: after)
            if !asked.isEmpty { found.items = found.items.filter { $0.name.localizedCaseInsensitiveContains(asked) } }
            return found
        }
    }
}

enum Tier {
    static let all = ["production", "staging", "testing", "development", "other"]
    static func words(_ raw: String?) -> String { switch raw { case "production": T.tierProduction; case "staging": T.tierStaging; case "testing": T.tierTesting; case "development": T.tierDevelopment; default: T.tierOther } }
    static func color(_ raw: String?) -> Color { switch raw { case "production": .green; case "staging": .orange; case "testing": .purple; case "development": .blue; default: .gray } }
}

struct EnvironmentRow: View {
    @Environment(Session.self) private var session
    var environment: DeployEnvironment
    var project: ProjectID

    var body: some View {
        let last = environment.lastDeployment, commit = last?.deployable?.commit
        PlaceLink(.environment(project, environment.id), web: session.web(.project(project), "-/environments/\(environment.id)")) {
            FeedRow(environment.folder.map { String(environment.name.dropFirst($0.count + 1)) } ?? environment.name, over: environment.tier == environment.name ? environment.externalUrl.flatMap(URL.init(string:))?.host() ?? "" : Tier.words(environment.tier), date: last?.updatedAt ?? last?.createdAt, text: commit?.title ?? (last == nil ? T.environmentNever : nil), dim: environment.isStopped) {
                IconTile(.server, environment.isStopped ? .gray : Tier.color(environment.tier))
            } foot: {
                Flow(spacing: 10) {
                    if environment.state == "stopping" { Mark(T.environmentStopping, .progress, Theme.warn) }
                    if let ref = last?.ref { Meta(ref, last?.tag == true ? .tag : .gitBranch) }
                    if let date = environment.autoStopAt, !environment.isStopped { Mark(T.environmentAutoStop(time: Ago.words(date)), .clock, Theme.warn) }
                    if let name = last?.user?.name { Meta(name, .user) }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// An environment: its address, and everything that was ever put there. Any of it can be put there again.
public struct EnvironmentScreen: View {
    nonisolated struct Whole: Codable, Sendable { var environment: DeployEnvironment; var deployments: [Deployment]; var guarded: ProtectedEnvironment? }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var id: Int
    @State private var whole = Loaded<Whole>()
    @State private var editing = false
    @State private var asks: Asks?
    @State private var freezes: [Freeze] = []
    private enum Asks: Hashable { case stop, force, delete, again(Deployment) }

    public init(_ project: ProjectID, _ id: Int) { self.project = project; self.id = id }

    /// What stands there now: the last one that went well.
    private var current: Deployment? { whole.value?.deployments.first { $0.status == "success" } }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            let e = whole.environment
            Grouped(glow: e.isStopped ? .gray : Tier.color(e.tier)) {
                Section {
                    OldNote(from: self.whole.from, failure: self.whole.failure)
                    header(e)
                }
                .pageHead()
                FrostNote(freezes, project)
                if let about = e.description, !about.allSatisfy(\.isWhitespace) { Section { ProseView(about, in: Whereabouts(project: project.raw)).padding(.vertical, 4) } }
                if let g = whole.guarded {
                    Part(T.placeTitle) {
                        LabeledContent(T.placeWhoDeploys) { Text(g.who).multilineTextAlignment(.trailing) }
                        if let judges = g.judges { LabeledContent(T.placeWhoAgrees) { Text(judges).multilineTextAlignment(.trailing) } }
                    }
                }
                Part(T.deploymentsTitle, footer: session.canWrite && whole.deployments.count > 1 ? T.deploymentsHint : nil) {
                    ForEach(whole.deployments) { row($0) }
                    if whole.deployments.isEmpty { Text(T.environmentNever).foregroundStyle(.secondary) }
                }
            }
            .refreshable { await load() }
        }
        .screen(whole.value?.environment.name ?? "")
        .toolbar { ToolbarItem { menu } }
        .sheet(isPresented: $editing) { EnvironmentEditor(project: project, environment: whole.value?.environment) { _ in } }
        .confirmationDialog(question.0, isPresented: Binding { asks != nil } set: { if !$0 { asks = nil } }, titleVisibility: .visible, presenting: asks) { asks in
            switch asks {
            case .stop: Button(T.environmentStop, role: .destructive) { Task { await stop() } }
            case .force: Button(T.environmentStop, role: .destructive) { Task { await stop(force: true) } }
            case .delete: Button(T.commonDelete, role: .destructive) { Task { await delete() } }
            case let .again(d): Button(d.id == current?.id ? T.deploymentAgain : T.deploymentBack) { Task { await again(d) } }
            }
        } message: { _ in Text(question.1) }
        .keeping(every: whole.value?.deployments.contains { Status($0.status).going } == true ? 8 : 60, id: session.changes, load)
    }

    private var question: (String, String) {
        switch asks {
        case .stop: (T.environmentStopAsk, T.environmentStopText)
        case .force: (T.environmentStopAsk, T.environmentForceText)
        case .delete: (T.environmentDeleteAsk, T.commonNoReturn)
        case let .again(d): (d.id == current?.id ? T.deploymentAgainAsk : T.deploymentBackAsk(commit: d.deployable?.commit?.title ?? String((d.sha ?? "").prefix(8))), [freezes.end().map { T.freezeUntil(time: Ago.exact($0)) + "." }, T.deploymentBackText].compactMap(\.self).joined(separator: " "))
        case nil: ("", "")
        }
    }

    private func header(_ e: DeployEnvironment) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Flow(spacing: 8) {
                e.isStopped ? StatePill(T.environmentStoppedOne, .playerStop, .gray) : e.state == "stopping" ? StatePill(T.environmentStopping, .hourglass, Theme.warn) : StatePill(T.environmentRuns, .circleCheckFilled, Theme.ok)
                if e.tier != nil, e.tier != e.name { StatePill(Tier.words(e.tier), .server, Tier.color(e.tier)) }
            }
            Text(e.name).font(.title.weight(.bold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            if let date = e.autoStopAt, !e.isStopped { Meta(T.environmentAutoStop(time: Ago.words(date)), .clock) }
            if let url = e.externalUrl.flatMap(URL.init(string:)), !e.isStopped {
                Button { openURL(url) } label: { Label(url.host() ?? T.commonBrowser, .browser).lineLimit(1) }.mainButton(.regular).contextMenu { WebActions(url) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func row(_ d: Deployment) -> some View {
        let commit = d.deployable?.commit, job = d.deployable
        let can = session.canWrite && job?.id != 0 && job != nil && !Status(d.status).going && d.status != "blocked"
        let content = FeedRow(commit?.title ?? "#\(d.iid)", over: [d.ref, commit?.shortId ?? d.sha.map { String($0.prefix(8)) }].compactMap(\.self).joined(separator: " · "), date: d.createdAt, dim: d.status != "success" && !Status(d.status).going) {
            StatusMark(Status(d.status), size: 26)
        } foot: {
            Flow(spacing: 10) {
                if d.id == current?.id { Mark(T.deploymentNow, .mapPin, Theme.ok) }
                if let name = d.user?.name { Meta(name, .user) }
                if d.status == "blocked", let n = d.pendingApprovalCount, n > 0 { Mark(T.deploymentWaits(count: n), .hourglass, Theme.warn) }
            }
        }
        SwiftUI.Group {
            if let job, job.id != 0 { NavigationLink(value: Place.job(project, job.id)) { content } } else { content }
        }
        .accessibilityElement(children: .combine)
        .swipeActions(edge: .leading) { if can { Button { asks = .again(d) } label: { Label(d.id == current?.id ? T.deploymentAgain : T.deploymentBack, .history) }.tint(Theme.accent) } }
        .contextMenu { if can { Button { asks = .again(d) } label: { Label(d.id == current?.id ? T.deploymentAgain : T.deploymentBack, .history) } } }
        if d.status == "blocked", d.pendingApprovalCount ?? 0 > 0, session.canWrite {
            HStack(spacing: 12) {
                Button(T.deploymentApprove) { Task { await judge(d, true) } }.softButton()
                Button(T.deploymentReject) { Task { await judge(d, false) } }.softButton(bad: true)
            }
        }
    }

    private var menu: some View {
        Menu {
            if let e = whole.value?.environment {
                if let url = session.web(.project(project), "-/environments/\(e.id)") { WebActions(url) }
                if session.canWrite {
                    Divider()
                    if let current, current.deployable != nil { Button { asks = .again(current) } label: { Label(T.deploymentAgain, .refresh) } }
                    Button { editing = true } label: { Label(T.commonEdit, .pencil) }
                    if e.isStopped { Button(role: .destructive) { asks = .delete } label: { Label(T.environmentDelete, .trash) } } else {
                        Button(role: .destructive) { asks = .stop } label: { Label(T.environmentStop, .playerStop) }
                        if e.state == "stopping" { Button(role: .destructive) { asks = .force } label: { Label(T.environmentForce, .playerStop) } }
                    }
                }
            }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    private func load() async {
        let (project, id) = (project, id)
        await whole.load("environment \(project.raw) \(id)", session) { gitlab in
            let e = try await gitlab.get(Calls.environment(project, id))
            // 404 says it isn't protected, or that there is nothing of the kind here
            async let guarded = try? gitlab.get(Calls.protectedEnvironment(project, e.name))
            return try await Whole(environment: e, deployments: gitlab.page(Calls.deployments(project, environment: e.name), 1, size: 40).items, guarded: guarded)
        }
        freezes = await session.freezes(in: project)
    }

    private func again(_ d: Deployment) async {
        guard let job = d.deployable?.id else { return }
        if await work.act(T.deploymentStarted, { _ = try await session.gitlab.get(Calls.act(project, job: job, .retry)) }) { session.changes += 1 }
    }
    private func judge(_ d: Deployment, _ yes: Bool) async { if await work.act(nil, { try await session.gitlab.run(Calls.judge(project, deployment: d.id, approve: yes)) }) { session.changes += 1 } }
    private func stop(force: Bool = false) async { if await work.act(T.environmentStoppedDone, { try await session.gitlab.run(Calls.stop(project, environment: id, force: force)) }) { session.changes += 1 } }
    private func delete() async {
        guard await work.act(T.environmentDeleted, { try await session.gitlab.run(Calls.delete(project, environment: id)) }) else { return }
        dismiss()
        session.changes += 1
    }
}

private struct EnvironmentEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var environment: DeployEnvironment?
    var done: (DeployEnvironment) -> Void
    @State private var name: String
    @State private var url: String
    @State private var about: String
    @State private var tier: String

    init(project: ProjectID, environment: DeployEnvironment?, done: @escaping (DeployEnvironment) -> Void) {
        self.project = project
        self.environment = environment
        self.done = done
        _name = State(initialValue: environment?.name ?? "")
        _url = State(initialValue: environment?.externalUrl ?? "")
        _about = State(initialValue: environment?.description ?? "")
        _tier = State(initialValue: environment?.tier ?? "other")
    }

    var body: some View {
        EditSheet(environment == nil ? T.environmentNew : T.commonEdit, confirm: environment == nil ? T.commonCreate : T.commonSave, ready: !name.isEmpty && (url.isEmpty || url.asAddress != nil), save: save) {
            Section {
                // the name is what jobs call it by, and stays
                if environment == nil { CodeField(T.environmentName, "staging", text: $name) }
                CodeField(T.commonAddress, "https://", text: $url).keyboardType(.URL)
                Picker(T.environmentTier, selection: $tier) { ForEach(Tier.all, id: \.self) { Text(Tier.words($0)).tag($0) } }
            }
            Section { TextField(T.issueDescription, text: $about, axis: .vertical).lineLimit(3...10) }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() async -> Bool {
        var one: DeployEnvironment?
        var fields: [String: JSON] = ["external_url": .string(url.asAddress ?? ""), "tier": .string(tier)]
        if environment != nil || !about.isEmpty { fields["description"] = .string(about) }
        let ok = await work.act(environment == nil ? T.environmentCreated : nil) {
            one = try await session.gitlab.get(environment.map { Calls.update(project, environment: $0.id, fields) } ?? Calls.createEnvironment(project, fields.merging(["name": .string(name)]) { $1 }))
        }
        guard ok, let one else { return false }
        session.changes += 1
        done(one)
        return true
    }
}
