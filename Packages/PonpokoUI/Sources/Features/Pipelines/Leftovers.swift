import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// What the jobs of a pipeline have left: an archive for each.
struct FilesPart: View {
    var project: ProjectID
    var jobs: [Job]
    var body: some View {
        if !jobs.isEmpty { Part(T.artifactsTitle) { ForEach(jobs) { job in ArchiveRow(project: project, job: job, title: T.artifactsOf(job: job.name)) } } }
    }
}

/// The archive of a job, brought here by a tap.
private struct ArchiveRow: View {
    var project: ProjectID
    var job: Job
    var title: String
    var body: some View {
        let size = job.artifactsFile?.size.map(bytes), life = job.artifactsExpireAt.map { T.artifactsUntil(day: Day.words(Day.text($0))) } ?? T.artifactsKept
        FileRow(job.artifactsFile?.filename ?? "artifacts.zip") { try await $0.file(Calls.artifacts(project, job: job.id)) } label: {
            NamedRow(title, [size, life].compactMap(\.self).joined(separator: " · ")) { IconTile(.archive, .brown, size: 30) }
        }
    }
}

/// The files of one job, and how long they are kept.
struct FilesSheet: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var job: Job
    var changed: () async -> Void
    @State private var deleting = false

    var body: some View {
        // the log lies among them, and its own page shows it
        let reports = (job.artifacts ?? []).filter { !["archive", "trace", "metadata"].contains($0.fileType) }
        NavigationStack {
            Grouped {
                if let file = job.artifactsFile { Section { ArchiveRow(project: project, job: job, title: file.filename ?? T.artifactsTitle) } }
                if !reports.isEmpty { Part(T.artifactsReports) { ForEach(reports, id: \.self) { r in ValueRow(r.fileType.replacing("_", with: " "), r.size.map(bytes) ?? "") } } }
                if job.artifactsFile == nil, reports.isEmpty { Blank(.archive, T.artifactsNone) }
                if session.canWrite, job.artifactsFile != nil {
                    Section {
                        if job.artifactsExpireAt != nil { Button { Task { await change(Calls.keep(project, artifactsOf: job.id)) } } label: { Label(T.artifactsKeep, .pin) } }
                        Button(role: .destructive) { deleting = true } label: { Label(T.artifactsDelete, .trash) }.tint(Theme.bad)
                            .confirmationDialog(T.artifactsDeleteAsk, isPresented: $deleting, titleVisibility: .visible) { Button(T.commonDelete, role: .destructive) { Task { await change(Calls.delete(project, artifactsOf: job.id)) } } }
                    }
                }
            }
            .screen(T.artifactsTitle)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
        .presentationDetents([.medium, .large])
    }

    private func change(_ call: Endpoint<Nothing>) async {
        await work.act { _ = try await session.gitlab.run(call) }
        await changed()
    }
}
