import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

public struct CommitsScreen: View {
    @Environment(Session.self) private var session
    var project: ProjectID
    var ref: String?
    @State private var pages = Pages<Commit>()

    /// `ref` may be followed by a file: then only its commits.
    public init(_ project: ProjectID, ref: String?) { self.project = project; self.ref = ref }

    public var body: some View {
        Grouped {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(days, id: \.0) { day, commits in Part(day) { ForEach(commits) { CommitRow($0, project: project) } } }
            ListEnd(pages, retry: load) { Blank(.gitCommit, T.commitsEmpty) }
        }
        .refreshable { await load() }
        .screen(T.projectCommits)
        .navigationSubtitle(ref ?? "")
        .task(id: session.changes) { await load() }
    }

    private var days: [(String, [Commit])] {
        var out: [(String, [Commit])] = []
        for c in pages.items {
            let day = (c.authoredDate ?? c.createdAt)?.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(T.locale)) ?? ""
            if out.last?.0 == day { out[out.count - 1].1.append(c) } else { out.append((day, [c])) }
        }
        return out
    }

    private func load() async {
        let (project, ref) = (project, ref)
        await pages.load("commits \(project.raw) \(ref ?? "")", session) { gitlab, page in
            let n = Int(page ?? "1") ?? 1
            do { return try await Slice(gitlab.page(Calls.commits(project, ref: ref), n)) } catch Failure.notFound {
                let words = (ref ?? "").split(separator: "/").map(String.init)
                for i in stride(from: words.count - 1, to: 0, by: -1) {
                    let found = try? await gitlab.page(Calls.commits(project, ref: words[..<i].joined(separator: "/"), path: words[i...].joined(separator: "/")), n)
                    if let found, !found.items.isEmpty { return Slice(found) }
                }
                throw Failure.notFound
            }
        }
    }
}

public struct CommitScreen: View {
    nonisolated struct Whole: Codable, Sendable { var commit: Commit; var files: [DiffFile]; var path: String }
    private enum Carry: String, Identifiable { case revert, pick; var id: String { rawValue } }

    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(Router.self) private var router
    var project: ProjectID
    var sha: String
    @State private var whole = Loaded<Whole>()
    @State private var carrying: Carry?

    public init(_ project: ProjectID, _ sha: String) { self.project = project; self.sha = sha }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                    head(whole).padding(.horizontal, 20).padding(.vertical, 16)
                    DiffList(whole.files).environment(\.versions, Versions(project, old: whole.commit.parentIds?.first, new: whole.commit.id))
                }
                .padding(.bottom, 24)
                .page(1100)
            }
            .refreshable { await load() }
            .splitsDiff()
            .background(Color(uiColor: .systemBackground))
        }
        .screen(String(sha.prefix(8)))
        .toolbar {
            if let commit = whole.value?.commit {
                ToolbarItem {
                    Menu {
                        Button { UIPasteboard.general.string = commit.id; Haptics.tap() } label: { Label(T.commitCopy, .copy) }
                        if let url = commit.webUrl.flatMap(URL.init(string:)) { WebActions(url) }
                        Button { router.open(.tree(project, ref: commit.id, path: "")) } label: { Label(T.commitFiles, .folder) }
                        if session.canWrite {
                            Divider()
                            Button { carrying = .pick } label: { Label(T.commitPick, .gitBranch) }
                            Button { carrying = .revert } label: { Label(T.commitRevert, .undo) }
                        }
                    } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore)
                }
            }
        }
        .sheet(item: $carrying) { what in
            BranchPicker(what == .pick ? T.commitPickTo : T.commitRevertIn, project: project, chosen: nil) { branch in
                Task {
                    let (project, sha, gitlab) = (project, whole.value?.commit.id ?? sha, session.gitlab)
                    let done = await work.act(what == .pick ? T.commitPicked : T.commitReverted) { _ = try await gitlab.get(Calls.carry(project, sha, to: branch, back: what == .revert)) }
                    if done { session.changes += 1 }
                }
            }
        }
        .task { await load() }
    }

    private func head(_ whole: Whole) -> some View {
        let commit = whole.commit
        let rest = (commit.message ?? "").split(separator: "\n", omittingEmptySubsequences: false).dropFirst().joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return VStack(alignment: .leading, spacing: 12) {
            Text(commit.headline).font(.title2.weight(.bold)).textSelection(.enabled).accessibilityAddTraits(.isHeader)
            HStack(spacing: 12) {
                AuthorPicture(commit, in: project, size: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text(commit.authorName ?? "").font(.subheadline.weight(.semibold))
                    if let date = commit.authoredDate { Text(Ago.full(date)).font(.subheadline).foregroundStyle(.secondary) }
                }
            }
            .accessibilityElement(children: .combine)
            if !rest.isEmpty { Text(rest).foregroundStyle(.secondary).textSelection(.enabled) }
            Flow(spacing: 12) {
                if let p = commit.lastPipeline {
                    Button { router.open(.pipeline(ProjectID(path: whole.path), p.id)) } label: { HStack(spacing: 6) { StatusMark(Status(p.status), size: 20); Text(Status(p.status).word).font(.subheadline) } }.buttonStyle(.plain)
                }
                Meta(T.commitFilesChanged(count: whole.files.count), .fileDiff)
                if let s = commit.stats { Changes(s.additions, s.deletions) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func load() async {
        let (project, sha, session) = (project, sha, session)
        await whole.load("commit \(project.raw) \(sha)", session) { gitlab in
            async let files = gitlab.all(Calls.diff(project, commit: sha))
            return Whole(commit: try await gitlab.get(Calls.commit(project, sha)), files: try await files, path: (try? await session.path(of: project)) ?? project.raw)
        }
    }
}

/// Who wrote each line, and in which commit.
public struct BlameScreen: View {
    nonisolated struct Whole: Codable, Sendable { var parts: [Blame] }
    @Environment(Session.self) private var session
    var project: ProjectID
    var place: Place
    @State private var whole = Loaded<Whole>()

    public init(_ project: ProjectID, ref: String, path: String) { self.project = project; place = .blame(project, ref: ref, path: path) }

    private var asked: (String, String) { if case let .blame(_, ref, path) = place { (ref, path) } else { ("", "") } }

    public var body: some View {
        Showing(whole, retry: load) { whole in
            let theme = Look.shared.code
            let starts = whole.parts.reduce(into: [1]) { $0.append($0.last! + $1.lines.count) }
            let dates = whole.parts.compactMap(\.commit.authoredDate), oldest = dates.min() ?? .now, newest = dates.max() ?? .now
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(whole.parts.indices, id: \.self) { i in
                        BlamePart(part: whole.parts[i], first: starts[i], path: asked.1, project: project, age: age(whole.parts[i].commit.authoredDate, oldest, newest))
                        Divider()
                    }
                }
                .page(1100)
            }
            .onPaper(theme)
        }
        .screen(asked.1.split(separator: "/").last.map(String.init) ?? asked.1)
        .navigationSubtitle(T.fileBlame)
        .task { await load() }
    }

    /// 1 for the newest lines of the file, 0 for the oldest.
    private func age(_ date: Date?, _ oldest: Date, _ newest: Date) -> Double {
        guard let date, newest > oldest else { return 1 }
        return date.timeIntervalSince(oldest) / newest.timeIntervalSince(oldest)
    }

    private func load() async {
        let (project, place) = (project, place), (ref, path) = asked
        await whole.load("blame \(project.raw) \(ref) \(path)", session) { gitlab in
            do { return Whole(parts: try await gitlab.get(Calls.blame(project, path, ref: ref))) } catch Failure.notFound {
                for case let .blame(_, ref, path) in place.otherReadings { if let parts = try? await gitlab.get(Calls.blame(project, path, ref: ref)) { return Whole(parts: parts) } }
                throw Failure.notFound
            }
        }
    }
}

private struct BlamePart: View {
    var part: Blame
    var first: Int
    var path: String
    var project: ProjectID
    var age: Double

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Theme.accent.opacity(0.12 + age * 0.88).frame(width: 4)
            VStack(alignment: .leading, spacing: 4) {
                NavigationLink(value: Place.commit(project, part.commit.id)) {
                    HStack(spacing: 8) {
                        AuthorPicture(part.commit, in: project, size: 20)
                        Text(part.commit.headline).font(.footnote.weight(.medium)).lineLimit(1)
                        Spacer(minLength: 0)
                        if let date = part.commit.authoredDate { Text(Ago.words(date)).font(.footnote).foregroundStyle(.secondary).lineLimit(1).layoutPriority(1) }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12)
                CodeLines(part.lines, path: path, first: first)
            }
            .padding(.vertical, 8)
        }
        .accessibilityElement(children: .combine)
    }
}
