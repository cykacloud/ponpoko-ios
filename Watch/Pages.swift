import GitLabAPI
import Rounds
import Signs
import SwiftUI
import Texts
import WatchKit

/// One to-do: who wants what, and it is done.
struct ErrandPage: View {
    @Environment(Band.self) private var band
    @Environment(\.dismiss) private var dismiss
    var errand: Wrist.Errand
    @State private var busy = false
    @State private var trouble: (any Error)?

    var body: some View {
        List {
            VStack(alignment: .leading, spacing: 4) {
                Text([errand.author?.name, Ago.words(errand.createdAt)].compactMap(\.self).joined(separator: " · ")).font(.caption2).foregroundStyle(.secondary)
                Text(Todo.phrase(errand.actionName)).font(.footnote).foregroundStyle(.secondary)
                Text(errand.title).font(.headline)
                // for a mention it is the comment itself, and otherwise the title once more
                if let body = errand.body, body != errand.title, !body.isEmpty { Text(plain(body)).font(.body) }
                if let path = errand.project?.pathWithNamespace { Text(path).font(.caption2).foregroundStyle(.secondary) }
            }
            .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            if let trouble { TroubleRow(trouble) }
            if let (project, iid) = errand.review { NavigationLink(value: Page.review(project.raw, iid)) { Label(T.fileOpen, .gitMerge) } }
            Button { Task { await done() } } label: { Label(T.inboxMarkDone, .check) }.disabled(busy).tint(Theme.ok)
        }
    }

    private func done() async {
        guard let account = band.account else { return }
        busy = true; defer { busy = false }
        do {
            let id = errand.id
            try await band.asking(account) { _ = try await $0.run(Calls.done(errand: id)) }
            WKInterfaceDevice.current().play(.success); dismiss()
        } catch { trouble = error; WKInterfaceDevice.current().play(.failure) }
    }
}

/// A merge request: whether it is well, and the word it waits for.
struct ReviewPage: View {
    private struct Whole: Sendable { var mr: Wrist.Review; var approvals: Approvals? }
    @Environment(Band.self) private var band
    @Environment(\.scenePhase) private var phase
    var project: ProjectID
    var iid: Int
    @State private var whole: Whole?
    @State private var busy = false
    @State private var trouble: (any Error)?

    var body: some View {
        SwiftUI.Group {
            if let whole { page(whole) } else if let trouble { Word(trouble) { await load() } } else { ProgressView() }
        }
        .navigationTitle("!\(iid)")
        .task(id: phase) { if phase == .active { await load() } }
    }

    private func page(_ whole: Whole) -> some View {
        let mr = whole.mr, state = ReviewState(mr.state, draft: mr.draft ?? false)
        return List {
            VStack(alignment: .leading, spacing: 4) {
                Label(state.word, state.icon).font(.footnote.weight(.semibold)).foregroundStyle(state.color)
                Text(mr.title).font(.headline)
                if let name = mr.author?.name { Text(name).font(.footnote).foregroundStyle(.secondary) }
                Text("\(mr.sourceBranch) → \(mr.targetBranch)").font(.caption2.monospaced()).foregroundStyle(.secondary).lineLimit(2)
            }
            .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            if let trouble { TroubleRow(trouble) }
            if let status = mr.headPipeline.map({ Status($0.status) }) { HStack { StatusMark(status, size: 20); Text(status.word) }.accessibilityElement(children: .combine) }
            if mr.hasConflicts == true { Label(T.mrConflicts, .alertTriangle).foregroundStyle(Theme.warn) }
            if let n = mr.changesCount.flatMap({ Int($0.filter(\.isNumber)) }) { Label(T.watchFiles(count: n), .fileDiff) }
            if let a = whole.approvals {
                let names = (a.approvedBy ?? []).map(\.user.name)
                if !names.isEmpty { HStack { Image(icon: .approved).foregroundStyle(Theme.ok); Text(names.joined(separator: ", ")) }.accessibilityElement(children: .combine).accessibilityLabel(T.mrApproved + ": " + names.joined(separator: ", ")) }
                if let left = a.approvalsLeft, left > 0 { Label(T.mrApprovalsLeft(count: left), .hourglass).foregroundStyle(.secondary) }
                if mr.state == "opened" {
                    if a.userHasApproved == true { Button(T.mrUnapprove, role: .destructive) { Task { await say(false) } }.disabled(busy) } else if a.userCanApprove != false {
                        Button { Task { await say(true) } } label: { Label(T.mrApprove, .check).frame(maxWidth: .infinity).fontWeight(.semibold) }
                            .buttonStyle(.borderedProminent).tint(Theme.ok).disabled(busy).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                    }
                }
            }
            if let text = mr.description, !text.allSatisfy(\.isWhitespace) { Text(plain(text)).font(.footnote).foregroundStyle(.secondary) }
        }
    }

    private func load() async {
        guard let account = band.account else { return }
        let (project, iid) = (project, iid)
        do {
            let new = try await band.asking(account) { gitlab in
                async let approvals = try? gitlab.get(Calls.approvals(project, iid))
                return try await Whole(mr: gitlab.get(Calls.look(project, iid)), approvals: approvals)
            }
            withAnimation { whole = new; trouble = nil }
        } catch { if !Task.isCancelled { trouble = error } }
    }

    /// For what was shown, and not for what was pushed since.
    private func say(_ yes: Bool) async {
        guard let account = band.account, let sha = whole?.mr.sha else { return }
        busy = true; defer { busy = false }
        let (project, iid) = (project, iid)
        do {
            try await band.asking(account) { _ = try await $0.run(yes ? Calls.approve(project, iid, sha: sha) : Calls.unapprove(project, iid)) }
            WKInterfaceDevice.current().play(.success)
            await load()
        } catch { WKInterfaceDevice.current().play(.failure); await load(); trouble = error }
    }
}

/// A pipeline stage by stage, renewed while it goes.
struct PipelinePage: View {
    @Environment(Band.self) private var band
    @Environment(\.scenePhase) private var phase
    var beat: Wrist.Beat
    @State private var course: Wrist.Course?
    @State private var trouble: (any Error)?

    var body: some View {
        SwiftUI.Group {
            if let course {
                let status = Status(course.status)
                List {
                    HStack(spacing: 10) {
                        StatusMark(status, size: 30)
                        VStack(alignment: .leading) {
                            Text(status.word).font(.headline)
                            if let start = course.startedAt, course.going { Text(start, style: .timer).monospacedDigit().font(.footnote).foregroundStyle(.secondary) } else if let d = course.duration { Text(Ago.length(d)).font(.footnote).foregroundStyle(.secondary) }
                        }
                    }
                    .accessibilityElement(children: .combine).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                    if let trouble { TroubleRow(trouble) }
                    if let commit = course.commit { Text(commit).font(.footnote).foregroundStyle(.secondary).listRowBackground(Color.clear).listRowInsets(EdgeInsets()) }
                    ForEach(Array(course.stages.enumerated()), id: \.offset) { _, stage in
                        Section(stage.name) {
                            ForEach(Array(stage.jobs.enumerated()), id: \.offset) { _, job in
                                HStack {
                                    StatusMark(Status(job.status), size: 18)
                                    Text(job.name).lineLimit(2)
                                    Spacer(minLength: 4)
                                    if let d = job.duration { Text(Ago.length(d)).font(.footnote).monospacedDigit().foregroundStyle(.secondary) }
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }
            } else if let trouble { Word(trouble) { await load() } } else { ProgressView() }
        }
        .navigationTitle(beat.name)
        .task(id: phase) {
            guard phase == .active else { return }
            await load()
            while course?.going == true, !Task.isCancelled { try? await Task.sleep(for: .seconds(8)); if !Task.isCancelled { await load() } }
        }
    }

    private func load() async {
        guard let account = band.account else { return }
        let beat = beat
        do { let new = try await band.asking(account) { try await $0.course(beat) }; withAnimation { course = new; trouble = nil } } catch { if !Task.isCancelled { trouble = error } }
    }
}

/// Markdown's marks say nothing on a watch.
func plain(_ text: String) -> AttributedString {
    (try? AttributedString(markdown: String(text.prefix(1200)), options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text.prefix(1200))
}
