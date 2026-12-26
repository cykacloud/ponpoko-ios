import Design
import GitLabAPI
import Kit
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

    public init(_ project: ProjectID, _ id: Int) { self.project = project; self.id = id }

    public var body: some View {
        Showing(flow, retry: load) { flow in
            ScrollView {
                LazyVStack(spacing: 14) {
                    OldNote(from: self.flow.from, failure: self.flow.failure)
                    header(flow)
                    ForEach(flow.stages) { stage in StageCard(stage: stage, project: ProjectID(path: path ?? project.raw)) { job, action in await act(job, action) } }
                    if !flow.downstream.isEmpty {
                        Card(T.pipelineDownstream) {
                            ForEach(flow.downstream) { child in
                                NavigationLink(value: Place.pipeline(ProjectID(path: child.project), child.id)) {
                                    HStack(spacing: 11) { StatusMark(Status(child.status)); Text(child.name).font(Onest.body); Spacer(); IconView(.chevronRight, size: 15).foregroundStyle(Theme.text3) }.frame(minHeight: 34).contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
                .page()
            }
            .refreshable { await load() }
            .background { Backdrop() }
        }
        .screen("#\(id)")
        .toolbar { if let url = web { ToolbarItem { Menu { WebActions(url) } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } } }
        .keeping(session.server.has(.livePipelines) ? [.pipeline(id)] : [], every: flow.value?.going != false ? 8 : nil, load)
    }

    private var web: URL? { path.map { session.instance.page(ProjectID(path: $0), "-/pipelines/\(id)") } }

    private func load() async {
        let (project, id, session) = (project, id, session)
        path = try? await session.path(of: project)
        await flow.load("flow \(project.raw) \(id)", session) { try await $0.flow(session.path(of: project), pipeline: id) }
    }

    private func header(_ flow: GitLabAPI.Flow) -> some View {
        let status = Status(flow.pipeline.status)
        return Card {
            HStack(spacing: 13) {
                StatusMark(status, size: 36)
                VStack(alignment: .leading, spacing: 3) {
                    Text(status.word).font(Onest.title3.weight(.bold)).foregroundStyle(status.color)
                    if let title = flow.pipeline.name ?? flow.commit { Text(title).font(Onest.subheadline).foregroundStyle(Theme.text).lineLimit(3) }
                }
            }
            .accessibilityElement(children: .combine)
            StageBar(stages: flow.stages)
            Design.Flow(spacing: 10) {
                if let ref = flow.pipeline.ref { Meta(Ref.short(ref), .gitBranch) }
                if !flow.pipeline.sha.isEmpty {
                    NavigationLink(value: Place.commit(ProjectID(path: path ?? project.raw), flow.pipeline.sha)) { Meta(String(flow.pipeline.sha.prefix(8)), .gitCommit) }.buttonStyle(.plain)
                }
                if let start = flow.pipeline.startedAt ?? flow.pipeline.createdAt { Meta(Ago.words(start), .calendar) }
                if let start = flow.pipeline.startedAt, flow.going {
                    TimelineView(.periodic(from: .now, by: 1)) { Meta(Ago.length(max(0, $0.date.timeIntervalSince(start))), .clock) }
                } else if let length = flow.pipeline.duration { Meta(Ago.length(length), .clock) }
                if let user = flow.pipeline.user { Meta(user.name, .user) }
            }
            if session.canWrite, flow.retryable || flow.cancelable {
                HStack(spacing: 10) {
                    if flow.retryable { Button { act(T.pipelineRetried, Calls.retry(project, pipeline: id)) } label: { Label(T.pipelineRetry, .refresh, size: 18).frame(maxWidth: .infinity) }.glassButton(.large) }
                    if flow.cancelable { Button { act(nil, Calls.cancel(project, pipeline: id)) } label: { Label(T.commonCancel, .playerStop, size: 18).frame(maxWidth: .infinity) }.glassButton(.large, bad: true) }
                }
                .disabled(busy)
            }
        }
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

/// The whole pipeline in one line: a piece for each stage.
private struct StageBar: View {
    var stages: [GitLabAPI.Flow.Stage]
    var body: some View {
        HStack(spacing: 4) {
            ForEach(stages) { s in Capsule().fill(Status(s.status).color.opacity(["created", "skipped"].contains(s.status) ? 0.35 : 1)).frame(height: 6) }
        }
        .accessibilityHidden(true)
    }
}

private struct StageCard: View {
    @Environment(Session.self) private var session
    var stage: GitLabAPI.Flow.Stage
    var project: ProjectID
    var act: (Int, Calls.JobAction) async -> Void

    // the failed ones first: they are what the screen is opened for
    private var jobs: [GitLabAPI.Flow.Step] { stage.jobs.filter { $0.status == "failed" } + stage.jobs.filter { $0.status != "failed" } }

    var body: some View {
        Card(stage.name) { StatusMark(Status(stage.status), size: 20) } content: {
            VStack(spacing: 4) {
                ForEach(jobs) { job in
                    HStack(spacing: 4) {
                        NavigationLink(value: Place.job(project, job.id)) {
                            HStack(spacing: 11) {
                                StatusMark(Status(job.status))
                                Text(job.name).font(Onest.body).foregroundStyle(Theme.text).lineLimit(2).multilineTextAlignment(.leading)
                                if job.allowFailure, job.status == "failed" { Pill(T.jobMayFail, color: Theme.warn) }
                                Spacer(minLength: 0)
                                if let start = job.startedAt, Status(job.status).spins {
                                    TimelineView(.periodic(from: .now, by: 1)) { Text(Ago.length(max(0, $0.date.timeIntervalSince(start)))) }.font(Onest.caption).monospacedDigit().foregroundStyle(Theme.text3)
                                } else if let length = job.duration { Text(Ago.length(length)).font(Onest.caption).monospacedDigit().foregroundStyle(Theme.text3) }
                            }
                            .frame(minHeight: 42).contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        if session.canWrite {
                            if job.playable { button(.playerPlay, T.jobPlay, job.id, .play) } else if job.cancelable, Status(job.status).going { button(.playerStop, T.commonCancel, job.id, .cancel) } else if job.retryable { button(.refresh, T.pipelineRetry, job.id, .retry) }
                        }
                    }
                }
            }
        }
    }

    private func button(_ icon: Icon, _ name: String, _ job: Int, _ action: Calls.JobAction) -> some View {
        Button { Haptics.tap(); Task { await act(job, action) } } label: { IconView(icon, size: 18).foregroundStyle(Theme.accent).frame(width: 40, height: 40).contentShape(.rect) }
            .buttonStyle(.plain).accessibilityLabel(name)
    }
}
