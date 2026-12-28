import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// A job that failed beside the same job when it last passed: what the log says now and didn't then, what has been
/// committed in between, and whether it ran in the same place.
struct JobTwin: View {
    nonisolated struct Found: Codable, Sendable { var pair: Pair? }
    nonisolated struct Said: Codable, Sendable, Identifiable { var id: Int; var text: String }
    nonisolated struct Pair: Codable, Sendable {
        var failed: Job
        var passed: Job
        var news: [Said]
        var moved: [Difference]
        var between: Comparison?
    }
    nonisolated struct Difference: Codable, Sendable, Hashable { var kind: Kind; var was: String; var now: String; enum Kind: Codable, Sendable { case runner, version, image } }

    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    var project: ProjectID
    var job: Job
    /// Shows a line of the log, by its number.
    var reveal: (Int) -> Void
    @State private var found = Loaded<Found>()

    var body: some View {
        Showing(found, retry: load) { found in
            if let pair = found.pair { page(pair) } else { ScrollView { Blank(.clockBack, T.twinNone, T.twinNoneText(ref: Ref.short(job.ref ?? ""))).padding(.top, 80) }.background { Backdrop() } }
        }
        .screen(T.twinTitle)
        .navigationSubtitle(job.name)
        .task { await load() }
    }

    private func page(_ pair: Pair) -> some View {
        Grouped(glow: Theme.bad) {
            Section {
                side(pair.failed)
                side(pair.passed)
            }
            Section {
                if pair.news.isEmpty { Text(T.twinNoNews).foregroundStyle(.secondary) }
                ForEach(pair.news.prefix(40)) { line in
                    Button { dismiss(); reveal(line.id) } label: { Text(verbatim: line.text).font(Mono.footnote).foregroundStyle(Color.primary).lineLimit(4).frame(maxWidth: .infinity, alignment: .leading) }
                        .listRowInsets(.vertical, 6).accessibilityHint(T.twinShow)
                }
            } header: { Text(T.twinNews) } footer: { Text(T.twinNewsText) }
            if !pair.moved.isEmpty {
                Part(T.twinPlace) {
                    ForEach(pair.moved, id: \.self) { d in
                        LabeledContent(d.kind == .runner ? T.twinRunner : d.kind == .version ? T.twinVersion : T.twinImage) { Text(verbatim: "\(d.was) → \(d.now)").multilineTextAlignment(.trailing) }
                    }
                }
            }
            let commits = pair.between?.commits ?? []
            Section {
                if commits.isEmpty { Text(T.twinSame).foregroundStyle(.secondary) }
                ForEach(commits.reversed().prefix(5)) { CommitRow($0, project: project) }
                if !commits.isEmpty, let from = pair.passed.commit?.id, let to = pair.failed.commit?.id {
                    PlaceLink(.compare(project, from: from, to: to)) { Label(T.twinChanges(count: pair.between?.diffs.count ?? 0), .fileDiff) }
                }
            } header: { Text(T.twinBetween) }
        }
    }

    private func side(_ side: Job) -> some View {
        PlaceLink(.job(project, side.id)) {
            HStack(spacing: 12) {
                StatusMark(Status(side.status), size: 22)
                VStack(alignment: .leading, spacing: 4) {
                    Text(side.commit?.title ?? "#\(side.id)").foregroundStyle(Color.primary).lineLimit(2)
                    Flow(spacing: 8) {
                        if let date = side.finishedAt ?? side.startedAt ?? side.createdAt { Meta(Ago.words(date), .calendar) }
                        if let length = side.duration { Meta(Ago.length(length), .clock) }
                        if let ref = side.ref { Meta(Ref.short(ref), .gitBranch) }
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func load() async {
        let (project, job) = (project, job)
        await found.load(nil, session) { gitlab in
            guard let passed = try await Self.passed(gitlab, project, job) else { return Found() }
            async let mine = gitlab.get(Calls.job(project, job.id))
            async let now = gitlab.text(Calls.log(project, job: job.id), from: 0).0
            async let then = try? gitlab.text(Calls.log(project, job: passed.id), from: 0).0
            let failed = try await mine
            var between: Comparison?
            if let from = passed.commit?.id, let to = failed.commit?.id, from != to { between = try? await gitlab.get(Calls.compare(project, from: from, to: to)) }
            let (news, moved) = await Self.read(try await now, await then ?? "")
            return Found(pair: Pair(failed: failed, passed: passed, news: news, moved: moved, between: between))
        }
    }

    /// The same job of an earlier pipeline: of this branch first, of the main one if it has never passed here.
    private static func passed(_ gitlab: GitLab, _ project: ProjectID, _ job: Job) async throws -> Job? {
        var refs = [job.ref ?? ""]
        if let main = try? await gitlab.get(Calls.project(project)).defaultBranch, main != job.ref { refs.append(main) }
        for ref in refs where !ref.isEmpty {
            let earlier = try await gitlab.get(Calls.pipelines(project, ref: ref)).filter { $0.id < (job.pipeline?.id ?? .max) }
            for some in stride(from: 0, to: earlier.count, by: 4).map({ earlier[$0..<min($0 + 4, earlier.count)] }) {
                let lists = await withTaskGroup(of: (Int, [Job]).self) { group in
                    for pipeline in some { group.addTask { (pipeline.id, (try? await gitlab.get(Calls.jobs(project, pipeline: pipeline.id))) ?? []) } }
                    var out: [(Int, [Job])] = []
                    for await one in group { out.append(one) }
                    return out.sorted { $0.0 > $1.0 }
                }
                if let same = lists.lazy.flatMap(\.1).first(where: { $0.name == job.name && $0.status == "success" }) { return try await gitlab.get(Calls.job(project, same.id)) }
            }
        }
        return nil
    }

    @concurrent private static func read(_ now: String, _ then: String) async -> ([Said], [Difference]) {
        var new = JobLog(), old = JobLog()
        new.feed(now)
        old.feed(then)
        let (a, b) = (old.setting, new.setting)
        let moved = [(Difference.Kind.runner, a.runner, b.runner), (.version, a.version, b.version), (.image, a.image, b.image)].compactMap { kind, was, now in if let was, let now, was != now { Difference(kind: kind, was: was, now: now) } else { nil } }
        return (old.lines.isEmpty ? [] : new.news(since: old).map { Said(id: $0.id, text: $0.text.trimmingCharacters(in: .whitespaces)) }, moved)
    }
}
