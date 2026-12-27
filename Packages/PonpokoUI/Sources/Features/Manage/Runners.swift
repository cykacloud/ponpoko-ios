import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

extension Runner {
    /// paused, online, offline, stale, never_contacted
    var state: (String, Icon, Color) {
        if paused == true { return (T.runnerPaused, .playerStop, Theme.warn) }
        return switch status {
        case "online": (T.runnerOnline, .circleCheckFilled, Theme.ok)
        case "never_contacted": (T.runnerNew, .circleDashed, .gray)
        case "stale": (T.runnerStale, .circleXFilled, .gray)
        default: (T.runnerOffline, .circleXFilled, .gray)
        }
    }
    var whose: Icon { switch runnerType { case "instance_type": .world; case "group_type": .usersGroup; default: .folders } }
}

/// The machines that do the jobs: the project's own, those of its groups, those of the whole instance.
struct RunnersScreen: View {
    @Environment(Session.self) private var session
    var space: Space
    @State private var pages = Pages<Runner>()
    @State private var making = false

    var body: some View {
        Grouped {
            ForEach(["project_type", "group_type", "instance_type"], id: \.self) { type in
                let some = pages.items.filter { $0.runnerType == type }
                if !some.isEmpty { Part(type == "project_type" ? T.runnersProject : type == "group_type" ? T.runnersGroup : T.runnersInstance) { ForEach(some) { row($0) } } }
            }
            ListEnd(pages, retry: load) { Blank(.runner, T.runnersEmpty, T.runnersAbout) }
        }
        .refreshable { await load() }
        .screen(T.runnersTitle)
        .toolbar { if session.canWrite { ToolbarItem { Button { making = true } label: { Image(icon: .plus) }.accessibilityLabel(T.runnerNewOne) } } }
        .sheet(isPresented: $making) { RunnerEditor(space: space, runner: nil) }
        .keeping(every: 60, id: session.changes, load)
    }

    private func row(_ r: Runner) -> some View {
        NavigationLink(value: Place.runner(space, r.id)) {
            NamedRow(r.title, "#\(r.id)") { IconTile(.runner, r.paused == true || r.status != "online" ? .gray : .green) } trail: { Mark(r.state.0, r.state.1, r.state.2) }
        }
        .accessibilityElement(children: .combine)
    }

    private func load() async { let space = space; await pages.load(nil, session) { gitlab, _ in try await Slice(gitlab.all(Calls.runners(in: space), most: 300)) } }
}

/// One runner: whether it is alive, what it takes, what it has done.
public struct RunnerScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    var id: Int
    @State private var runner = Pages<Runner>()
    @State private var jobs = Pages<Job>()
    @State private var editing = false
    @State private var deleting = false

    public init(_ space: Space, _ id: Int) { self.space = space; self.id = id }

    /// Only of a project's or a group's own one can anything be changed here.
    private var mine: Bool { guard let r = runner.items.first else { return false }; return session.canWrite && (space.isGroup ? r.runnerType == "group_type" : r.runnerType == "project_type") }
    private var shared: Bool { (runner.items.first?.projects?.count ?? 0) > 1 }

    public var body: some View {
        Grouped(glow: runner.items.first.map(\.state.2)) {
            if let r = runner.items.first {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        StatePill(r.state.0, r.state.1, r.state.2)
                        Text(r.title).font(.title.weight(.bold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        if let date = r.contactedAt { Meta(T.runnerSeen(time: Ago.words(date)), .clock) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .pageHead()
                if let note = r.maintenanceNote, !note.isEmpty { Section { Text(note) } }
                Section {
                    if let tags = r.tagList, !tags.isEmpty { VStack(alignment: .leading, spacing: 8) { Text(T.projectTags); Flow { ForEach(tags, id: \.self) { Pill($0, .tag) } } } }
                    if let on = r.runUntagged { ValueRow(T.runnerUntagged, on ? T.commonYes : T.commonNo) }
                    ValueRow(T.runnerGuarded, r.accessLevel == "ref_protected" ? T.commonYes : T.commonNo)
                    if let s = r.maximumTimeout { ValueRow(T.runnerTimeout, Ago.length(Double(s))) }
                    if let v = r.version, !v.isEmpty { ValueRow(T.runnerVersion, [v, r.platform, r.architecture].compactMap(\.self).joined(separator: " · ")) }
                }
                if mine { Section { Button { Task { await pause(r) } } label: { Label(r.paused == true ? T.runnerResume : T.runnerPause, r.paused == true ? .playerPlay : .playerStop) } } }
                if !jobs.items.isEmpty {
                    Part(T.runnerJobs) { ForEach(jobs.items) { job($0) }; ListEnd(jobs, retry: load) { EmptyView() } }
                }
            } else { ListEnd(runner, retry: load) { EmptyView() } }
        }
        .refreshable { await load() }
        .screen(T.runnerTitle)
        .toolbar {
            if mine {
                ToolbarItem {
                    Menu {
                        Button { editing = true } label: { Label(T.commonEdit, .pencil) }
                        Button(role: .destructive) { deleting = true } label: { Label(shared ? T.runnerDetach : T.runnerDelete, .trash) }
                    } label: { Image(icon: .dots) }
                        .accessibilityLabel(T.commonMore)
                }
            }
        }
        .sheet(isPresented: $editing) { RunnerEditor(space: space, runner: runner.items.first) }
        .confirmationDialog(shared ? T.runnerDetachAsk : T.runnerDeleteAsk, isPresented: $deleting, titleVisibility: .visible) { Button(shared ? T.runnerDetach : T.commonDelete, role: .destructive) { Task { await delete() } } } message: { if !shared { Text(T.runnerDeleteText) } }
        .keeping(every: 30, id: session.changes, load)
    }

    @ViewBuilder private func job(_ j: Job) -> some View {
        // `…/group/project/-/jobs/12`
        let project = j.webUrl?.components(separatedBy: "/-/").first?.split(separator: "/").last.map(String.init)
        let content = NamedRow(j.name, [project, j.ref].compactMap(\.self).joined(separator: " · ")) { StatusMark(Status(j.status), size: 24) } trail: { if let date = j.startedAt ?? j.createdAt { Text(Ago.words(date)).font(.subheadline).foregroundStyle(.secondary) } }
        if let home = j.webUrl.flatMap(URL.init(string:)).flatMap({ Place(url: $0, on: session.instance) }) { NavigationLink(value: home) { content }.accessibilityElement(children: .combine) } else { content }
    }

    private func load() async {
        let id = id
        await runner.load(nil, session) { gitlab, _ in try await Slice([gitlab.get(Calls.runner(id))]) }
        await jobs.load(nil, session) { try await Slice($0.page(Calls.jobs(runner: id), Int($1 ?? "1") ?? 1, size: 20)) }
    }
    private func pause(_ r: Runner) async { if await work.act(nil, { _ = try await session.gitlab.get(Calls.update(runner: id, ["paused": .bool(r.paused != true)])) }) { session.changes += 1 } }
    private func delete() async {
        let ok = await work.act(nil) { if shared, let project = space.project { try await session.gitlab.run(Calls.detach(project, runner: id)) } else { try await session.gitlab.run(Calls.delete(runner: id)) } }
        guard ok else { return }
        dismiss()
        session.changes += 1
    }
}

private struct RunnerEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    var runner: Runner?
    @State private var about: String
    @State private var tags: String
    @State private var untagged: Bool
    @State private var guarded: Bool
    @State private var locked: Bool
    @State private var timeout: String
    @State private var secret: Secret?

    init(space: Space, runner: Runner?) {
        self.space = space
        self.runner = runner
        _about = State(initialValue: runner?.description ?? "")
        _tags = State(initialValue: runner?.tagList?.joined(separator: ", ") ?? "")
        _untagged = State(initialValue: runner?.runUntagged ?? true)
        _guarded = State(initialValue: runner?.accessLevel == "ref_protected")
        _locked = State(initialValue: runner?.locked ?? true)
        _timeout = State(initialValue: runner?.maximumTimeout.map(String.init) ?? "")
    }
    private var list: [String] { tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }

    var body: some View {
        // one without tags that refuses jobs without tags would never do anything
        EditSheet(runner == nil ? T.runnerNewOne : T.commonEdit, confirm: runner == nil ? T.commonCreate : T.commonSave, ready: (untagged || !list.isEmpty) && (timeout.isEmpty || (Int(timeout) ?? 0) >= 600), secret: secret, save: save) {
            Section { TextField(T.issueDescription, text: $about); CodeField(T.projectTags, "macos, xcode", text: $tags) } footer: { Text(T.runnerTagsHint) }
            Section {
                Switch(T.runnerUntagged, nil, $untagged)
                Switch(T.runnerGuarded, T.runnerGuardedText, $guarded)
                if !space.isGroup { Switch(T.runnerLocked, T.runnerLockedText, $locked) }
                CodeField(T.runnerTimeout, "3600", text: $timeout).keyboardType(.numberPad)
            } footer: { Text(T.runnerTimeoutText) }
        }
    }

    private func save() async -> Bool {
        var fields: [String: JSON] = ["description": .string(about), "tag_list": .list(list.map(JSON.string)), "run_untagged": .bool(untagged), "access_level": .string(guarded ? "ref_protected" : "not_protected")]
        if !space.isGroup { fields["locked"] = .bool(locked) }
        if let s = Int(timeout) { fields["maximum_timeout"] = .int(s) } else if runner?.maximumTimeout != nil { fields["maximum_timeout"] = .string("") }
        if let runner {
            guard await work.act(nil, { _ = try await session.gitlab.get(Calls.update(runner: runner.id, fields)) }) else { return false }
            session.changes += 1
            return true
        }
        var made: Runner.Made?
        let ok = await work.act(nil) {
            let gitlab = session.gitlab
            if let project = space.project { fields["runner_type"] = "project_type"; fields["project_id"] = .int(try await gitlab.get(Calls.project(project)).id) } else {
                fields["runner_type"] = "group_type"
                fields["group_id"] = .int(try await gitlab.get(Calls.settings(space)).number("id") ?? 0)
            }
            made = try await gitlab.get(Calls.createRunner(fields))
        }
        guard ok, let made else { return false }
        session.changes += 1
        secret = Secret(.init(T.tokenWord, made.token), .init(T.runnerCommand, "gitlab-runner register --url \(session.instance.url.absoluteString) --token \(made.token)"))
        return false
    }
}
