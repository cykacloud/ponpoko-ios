import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// The newest pipeline of every project the person works in.
public struct PipelinesScreen: View {
    @Environment(Session.self) private var session
    @State private var pulses = Loaded<[Pulse]>()
    @State private var kind = Kind.all
    enum Kind: Hashable { case all, going, failed }

    public init() {}

    private var shown: [Pulse] {
        (pulses.value ?? []).filter { kind == .all || (kind == .failed ? $0.pipeline.status == "failed" : Status($0.pipeline.status).going) }
    }

    public var body: some View {
        Feed {
            OldNote(from: pulses.from, failure: pulses.failure)
            if let all = pulses.value {
                ForEach(shown) { PipelineRow($0.pipeline, project: $0.project, name: $0.name) }
                if shown.isEmpty { Blank(.rocket, all.isEmpty ? T.pipelinesEmpty : T.pipelinesNone) }
            } else if let failure = pulses.failure, !pulses.busy { Trouble(failure, retry: load) } else { Skeleton() }
        }
        .animation(.snappy, value: shown.map(\.id))
        .refreshable { await load() }
        .topBar { Segments($kind, [(.all, T.commonAll), (.going, T.pipelinesRunning), (.failed, T.pipelinesFailed)]) }
        .screen(T.pipelinesTitle, large: true)
        .keeping(every: (pulses.value ?? []).contains { Status($0.pipeline.status).going } ? 15 : 60, id: session.changes, load)
    }

    private func load() async { await pulses.load("pulses", session) { try await $0.pulses(30) } }
}

/// A project's pipelines.
public struct ProjectPipelinesScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    @State private var pages = Pages<Pipeline>()
    @State private var status = ""
    @State private var path: String?
    @State private var starting = false

    public init(_ project: ProjectID) { self.project = project }

    private struct Key: Hashable { var status: String; var changes: Int }

    public var body: some View {
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { PipelineRow($0, project: path ?? project.raw) }
            ListEnd(pages, retry: load) { Blank(.rocket, T.pipelinesEmpty) }
        }
        .refreshable { await load() }
        .topBar { Categories($status, [.init("", T.commonAll, .list, .blue), .init("running", T.pipelinesRunning, .progress, .teal), .init("failed", T.pipelinesFailed, .x, .red), .init("success", T.pipelinesPassed, .check, .green), .init("manual", T.pipelinesManual, .playerPlay, .gray)]) }
        .screen(T.pipelinesTitle)
        .toolbar { if session.canWrite { ToolbarItem { Button { starting = true } label: { Image(icon: .plus) }.accessibilityLabel(T.pipelineRun) } } }
        .sheet(isPresented: $starting) { RunSheet(project: project) { await load() } }
        .task(id: Key(status: status, changes: session.changes)) { pages.clear(); await load() }
        .keeping(every: 20) { if pages.items.contains(where: { Status($0.status).going }) { await load() } }
    }

    private func load() async {
        let (project, status) = (project, status)
        path = try? await session.path(of: project)
        await pages.load("pipelines \(project.raw) \(status)", session) { try await Slice($0.page(Calls.pipelines(project, status: status.isEmpty ? nil : status), Int($1 ?? "1") ?? 1)) }
    }
}

struct RunSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var done: () async -> Void
    @State private var ref = ""
    @State private var variables: [Variable] = []
    @State private var freezes: [Freeze] = []
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Grouped {
                FrostNote(freezes, project, leads: false)
                Part(T.pipelineBranch) { TextField("main", text: $ref).font(Mono.body).textInputAutocapitalization(.never).autocorrectionDisabled() }
                VariablesPart(variables: $variables)
            }
            .screen(T.pipelineRun)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.pipelineRun, busy: busy, action: run).disabled(ref.isEmpty) }
            }
        }
        .presentationDetents([.medium, .large])
        .watches(freezes: $freezes, of: project)
        .task { if ref.isEmpty, let branch = try? await session.gitlab.get(Calls.project(project)).defaultBranch { ref = branch } }
    }

    private func run() {
        busy = true
        Task {
            let ok = await work.act(T.pipelineStarted) { _ = try await session.gitlab.get(Calls.run(project, ref: ref, variables: variables.filled)) }
            busy = false
            if ok { dismiss(); await done() }
        }
    }
}

struct Variable: Identifiable { let id = UUID(); var key = ""; var value = "" }
extension [Variable] { var filled: [(String, String)] { filter { !$0.key.isEmpty }.map { ($0.key, $0.value) } } }

struct VariablesPart: View {
    @Binding var variables: [Variable]
    var body: some View {
        Part(T.pipelineVariables) {
            ForEach($variables) { $v in
                VStack(alignment: .leading, spacing: 6) {
                    TextField("KEY", text: $v.key).font(Mono.body.weight(.semibold)).textInputAutocapitalization(.characters).autocorrectionDisabled()
                    TextField(T.pipelineValue, text: $v.value).font(Mono.body).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
            }
            .onDelete { variables.remove(atOffsets: $0) }
            Button { variables.append(Variable()) } label: { Label(T.pipelineAddVariable, .plus) }.tint(Theme.accent)
        }
    }
}
