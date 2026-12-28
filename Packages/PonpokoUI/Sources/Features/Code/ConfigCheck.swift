import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// What the server makes of a `.gitlab-ci.yml` before it is committed: what is wrong with it, and what would run.
struct ConfigCheck: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    var project: ProjectID
    var branch: String
    var text: String
    /// Takes the person to a line of the file.
    var go: (Int) -> Void
    @State private var found = Loaded<Lint>()
    /// As a push to the branch: with the rules, and with what the server would refuse to make a pipeline of.
    @State private var imitates = false

    var body: some View {
        NavigationStack {
            Showing(found, retry: load) { lint in
                Grouped(glow: lint.valid ? Theme.ok : Theme.bad) {
                    Section {
                        Label { Text(lint.valid ? T.configFine : T.configBroken).fontWeight(.semibold) } icon: { Image(icon: lint.valid ? .circleCheckFilled : .circleXFilled).foregroundStyle(lint.valid ? Theme.ok : Theme.bad) }
                        ForEach(lint.errors, id: \.self) { problem($0, .circleXFilled, Theme.bad) }
                        ForEach(lint.warnings, id: \.self) { problem($0, .alertTriangle, Theme.warn) }
                    }
                    Part(footer: T.configImitateText(branch: branch)) { Toggle(T.configImitate, isOn: $imitates) }
                    ForEach(stages(lint.jobs ?? []), id: \.0) { stage, jobs in
                        Part(stage) { ForEach(jobs) { ConfigJob(job: $0) } }
                    }
                    if let whole = lint.mergedYaml, !whole.isEmpty {
                        Part(footer: T.configWholeText) { NavigationLink { CodeFileView(whole, path: ".gitlab-ci.yml").screen(T.configWhole) } label: { Label(T.configWhole, .fileText) } }
                    }
                }
            }
            .screen(T.configTitle)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
        .task(id: imitates) { await load() }
    }

    private func problem(_ words: String, _ icon: Icon, _ color: Color) -> some View {
        let line = words.firstMatch(of: /line (\d+)/).flatMap { Int($0.1) }
        return Button { if let line { dismiss(); go(line) } } label: {
            Label { Text(words.replacing("(<unknown>): ", with: "")).font(.subheadline).foregroundStyle(Color.primary).frame(maxWidth: .infinity, alignment: .leading) } icon: { Image(icon: icon).foregroundStyle(color) }
        }
        .disabled(line == nil).accessibilityHint(line == nil ? "" : T.editorLine)
    }

    /// Stages in the order they come in, as the server lists the jobs.
    private func stages(_ jobs: [Lint.Job]) -> [(String, [Lint.Job])] {
        var out: [(String, [Lint.Job])] = []
        for job in jobs { if let i = out.firstIndex(where: { $0.0 == job.stage }) { out[i].1.append(job) } else { out.append((job.stage, [job])) } }
        return out
    }

    private func load() async {
        let (project, text, branch, imitates) = (project, text, branch, imitates)
        await found.load(nil, session) { try await $0.get(Calls.lint(project, text, jobs: true, imitating: imitates ? branch : nil)) }
    }
}

private struct ConfigJob: View {
    var job: Lint.Job
    @State private var open = false

    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            Text(verbatim: ((job.beforeScript ?? []) + (job.script ?? []) + (job.afterScript ?? [])).map { "$ " + $0 }.joined(separator: "\n"))
                .font(Mono.footnote).foregroundStyle(.secondary).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: job.name).foregroundStyle(Color.primary)
                Flow(spacing: 8) {
                    if job.when == "manual" { Meta(T.configManual, .playerPlay) } else if job.when == "delayed" { Meta(T.configDelayed, .clock) } else if job.when == "on_failure" { Meta(T.configOnFailure, .alertTriangle) }
                    if job.allowFailure == true { Meta(T.jobMayFail, .alertTriangle) }
                    if let place = job.environment?.text ?? job.environment?["name"]?.text { Meta(place, .rocket) }
                    if let tags = job.tagList, !tags.isEmpty { Meta(tags.joined(separator: ", "), .tag) }
                }
            }
        }
    }
}
