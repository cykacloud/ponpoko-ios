import Design
import GitLabAPI
import Kit
import Rounds
import SwiftUI
import Texts

/// One pipeline: its stages in order and the jobs of each.
public struct PipelineScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var id: Int
    @State private var flow = Loaded<GitLabAPI.Flow>()
    @State private var path: String?
    @State private var busy = false
    /// How many things its scanners have found; nil where they found nothing or there are none.
    @State private var findings: Int?
    @State private var tests: TestSummary?
    /// The jobs that have left files.
    @State private var files: [Job] = []
    @State private var ended = -1
    @State private var freezes: [Freeze] = []

    public init(_ project: ProjectID, _ id: Int) { self.project = project; self.id = id }

    public var body: some View {
        Showing(flow, retry: load) { flow in
            Grouped(glow: Status(flow.pipeline.status).glow) {
                Section {
                    OldNote(from: self.flow.from, failure: self.flow.failure)
                    header(flow)
                    if flow.going { follow(flow) }
                }
                .pageHead()
                // a job waits for a hand, and the hand should know that it isn't the time
                if flow.stages.contains(where: { $0.jobs.contains(where: \.playable) }) { FrostNote(freezes, project) }
                ForEach(flow.stages) { stage in StagePart(stage: stage, project: ProjectID(path: path ?? project.raw)) { job, action in await act(job, action) } }
                if let tests { Section { DoorRow(T.testsTitle, .checklist, tests.bad > 0 ? .red : .green, value: tests.bad > 0 ? T.testsFailedCount(count: tests.bad) : T.testsPassedCount(count: tests.total.success ?? tests.total.count), to: .tests(ProjectID(path: path ?? project.raw), id)) } }
                FilesPart(project: ProjectID(path: path ?? project.raw), jobs: files)
                if let findings { Section { DoorRow(T.findingsTitle, .shieldAlert, .red, value: String(findings), to: .findings(ProjectID(path: path ?? project.raw), id)) } }
                if !flow.downstream.isEmpty {
                    Part(T.pipelineDownstream) {
                        ForEach(flow.downstream) { child in
                            NavigationLink(value: Place.pipeline(ProjectID(path: child.project), child.id)) { HStack(spacing: 12) { StatusMark(Status(child.status), size: 24); Text(child.name) } }
                        }
                    }
                }
                Section {
                    if let ref = flow.pipeline.ref { LabeledContent(T.pipelineBranch) { Text(Ref.short(ref)).font(Mono.body).lineLimit(1).truncationMode(.middle) } }
                    if !flow.pipeline.sha.isEmpty {
                        NavigationLink(value: Place.commit(ProjectID(path: path ?? project.raw), flow.pipeline.sha)) { LabeledContent(T.pipelineCommit) { Text(flow.pipeline.sha.prefix(8)).font(Mono.body) } }
                    }
                    if let user = flow.pipeline.user { LabeledContent(T.pipelineBy) { HStack { Avatar(user, size: 24); Text(user.name) } } }
                    if let start = flow.pipeline.startedAt ?? flow.pipeline.createdAt { ValueRow(T.pipelineWhen, Ago.full(start)) }
                }
            }
            .refreshable { await load() }
            .toolbar {
                if session.canWrite, flow.retryable || flow.cancelable {
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    if flow.cancelable { ToolbarItem(placement: .bottomBar) { Button { act(nil, Calls.cancel(project, pipeline: id)) } label: { Text(T.pipelineStop).fontWeight(.semibold) }.tint(Theme.bad).disabled(busy) } }
                    if flow.retryable { ToolbarItem(placement: .bottomBar) { Button { act(T.pipelineRetried, Calls.retry(project, pipeline: id)) } label: { Text(T.pipelineRetry).fontWeight(.semibold) }.buttonStyle(.glassProminent).disabled(busy) } }
                }
            }
        }
        .ownBar()
        .watches(freezes: $freezes, of: project)
        .screen("#\(id)")
        .visited(.pipeline(path.map(ProjectID.init(path:)) ?? project, id), path == nil ? nil : flow.value.map { T.mrPipeline + " #\(id)" + ($0.pipeline.ref.map { " · " + Ref.short($0) } ?? "") })
        .navigationSubtitle(path?.split(separator: "/").last.map(String.init) ?? "")
        .toolbar { if let url = web { ToolbarItem { Menu { WebActions(url) } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } } }
        .keeping(session.server.has(.livePipelines) ? [.pipeline(id)] : [], every: flow.value?.going != false ? 8 : nil, load)
    }

    private var web: URL? { path.map { session.instance.page(ProjectID(path: $0), "-/pipelines/\(id)") } }

    private func load() async {
        let (project, id, session) = (project, id, session)
        path = try? await session.path(of: project)
        await flow.load("flow \(project.raw) \(id)", session) { try await $0.flow(session.path(of: project), pipeline: id) }
        await look()
        // the scanners report when everything is over
        if findings == nil, flow.value?.going == false, let path, let iid = flow.value?.pipeline.iid, let found = try? await session.gitlab.findings(path, pipeline: iid), !found.items.isEmpty { findings = found.items.count }
    }

    /// Asked again only when another job has ended.
    private func look() async {
        guard let flow = flow.value else { return }
        let done = flow.stages.flatMap(\.jobs).count { !Status($0.status).going }
        guard done != ended else { return }
        ended = done
        async let sum = try? session.gitlab.get(Calls.testSummary(project, pipeline: id))
        async let jobs = try? session.gitlab.all(Calls.jobs(project, pipeline: id))
        if let sum = await sum { tests = sum.total.count > 0 ? sum : nil }
        if let jobs = await jobs { files = jobs.filter { $0.artifactsFile != nil } }
    }

    private func header(_ flow: GitLabAPI.Flow) -> some View {
        let status = Status(flow.pipeline.status)
        return HStack(spacing: 16) {
            Ring(flow: flow)
            VStack(alignment: .leading, spacing: 2) {
                Text(status.word).font(.title.weight(.bold)).accessibilityAddTraits(.isHeader)
                if let start = flow.pipeline.startedAt, flow.going {
                    TimelineView(.periodic(from: .now, by: 1)) { Text(Ago.length(max(0, $0.date.timeIntervalSince(start)))).contentTransition(.numericText()) }.font(.title3).monospacedDigit().foregroundStyle(.secondary)
                } else if let length = flow.pipeline.duration { Text(Ago.length(length)).font(.title3).monospacedDigit().foregroundStyle(.secondary) }
                if let title = flow.pipeline.name ?? flow.commit { Text(title).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    /// Watched after the app is left, with a card on the lock screen and a word when it is over.
    private func follow(_ flow: GitLabAPI.Flow) -> some View {
        let followed = work.courier.follows(id, session.id)
        return Button {
            Haptics.tap()
            if let followed { work.courier.unfollow(followed); return }
            Task {
                guard let path else { return }
                let name = path.split(separator: "/").last.map(String.init) ?? path
                await work.courier.follow(Run(project: path, name: name, flow: flow, typical: try? await session.gitlab.typical(path, ref: flow.pipeline.ref)), session.account, work)
                if work.courier.follows(id, session.id) != nil { work.notice = Notice(T.followStarted, .follow, .good) }
            }
        } label: { Label(followed == nil ? T.followStart : T.followStop, followed == nil ? .follow : .unfollow).frame(maxWidth: .infinity).contentTransition(.symbolEffect(.replace)) }
            .softButton()
            .disabled(path == nil)
    }

    private func act(_ done: String?, _ call: Endpoint<Nothing>) {
        busy = true
        Task { await work.act(done) { _ = try await session.gitlab.run(call) }; await load(); session.changes += 1; busy = false }
    }
    private func act(_ job: Int, _ action: Calls.JobAction) async {
        await work.act { _ = try await session.gitlab.get(Calls.act(project, job: job, action)) }
        await load()
    }
}

/// How much of the pipeline is behind, as the rings of Fitness; what went wrong is a red part of it.
private struct Ring: View {
    @ScaledMetric(relativeTo: .title) private var side: CGFloat = 84
    var flow: GitLabAPI.Flow
    var body: some View {
        let jobs = flow.stages.flatMap(\.jobs).filter { !["manual", "skipped"].contains($0.status) }
        let all = Double(max(1, jobs.count))
        let good = Double(jobs.count { $0.status == "success" }) / all, bad = Double(jobs.count { ["failed", "canceled"].contains($0.status) }) / all
        let status = Status(flow.pipeline.status)
        ZStack {
            Circle().stroke(status.glow.opacity(0.18), lineWidth: 9)
            Circle().trim(from: 0, to: good).stroke(status.raw == "success" || status.raw == "failed" ? Theme.ok : status.glow, style: .init(lineWidth: 9, lineCap: .round)).rotationEffect(.degrees(-90))
            if bad > 0 { Circle().trim(from: good, to: good + bad).stroke(Theme.bad, style: .init(lineWidth: 9, lineCap: .round)).rotationEffect(.degrees(-90)) }
            StatusMark(status, size: side * 0.42)
        }
        .animation(.smooth(duration: 0.6), value: good + bad)
        .frame(width: side, height: side).padding(5)
        .accessibilityHidden(true)
    }
}

private struct StagePart: View {
    @Environment(Session.self) private var session
    var stage: GitLabAPI.Flow.Stage
    var project: ProjectID
    var act: (Int, Calls.JobAction) async -> Void

    // the failed ones first: they are what the screen is opened for
    private var jobs: [GitLabAPI.Flow.Step] { stage.jobs.filter { $0.status == "failed" } + stage.jobs.filter { $0.status != "failed" } }

    var body: some View {
        Section {
            ForEach(jobs) { job in
                NavigationLink(value: Place.job(project, job.id)) {
                    HStack(spacing: 12) {
                        StatusMark(Status(job.status), size: 24)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(job.name).lineLimit(2)
                            if job.allowFailure, job.status == "failed" { Text(T.jobMayFail).font(.footnote).foregroundStyle(.secondary) }
                        }
                        Spacer(minLength: 0)
                        if let start = job.startedAt, Status(job.status).spins {
                            TimelineView(.periodic(from: .now, by: 1)) { Text(Ago.length(max(0, $0.date.timeIntervalSince(start)))) }.monospacedDigit().foregroundStyle(.secondary)
                        } else if job.playable, session.canWrite {
                            Button(T.jobPlay) { Haptics.tap(); Task { await act(job.id, .play) } }.softButton(.small)
                        } else if let length = job.duration { Text(Ago.length(length)).monospacedDigit().foregroundStyle(.secondary) }
                    }
                }
                .accessibilityElement(children: .combine)
                .swipeActions { if let a = action(job) { Button { Haptics.tap(); Task { await act(job.id, a.2) } } label: { Label(a.0, a.1) }.tint(a.2 == .cancel ? .red : .blue) } }
                .contextMenu { if let a = action(job) { Button { Task { await act(job.id, a.2) } } label: { Label(a.0, a.1) } } }
            }
        } header: { HStack { Text(stage.name); Spacer(); if stage.status != "success" { Text(Status(stage.status).word).foregroundStyle(Status(stage.status).color) } } }
    }

    private func action(_ job: GitLabAPI.Flow.Step) -> (String, Icon, Calls.JobAction)? {
        guard session.canWrite else { return nil }
        if job.playable { return (T.jobPlay, .playerPlay, .play) }
        if job.cancelable, Status(job.status).going { return (T.pipelineStop, .playerStop, .cancel) }
        return job.retryable ? (T.pipelineRetry, .refresh, .retry) : nil
    }
}
