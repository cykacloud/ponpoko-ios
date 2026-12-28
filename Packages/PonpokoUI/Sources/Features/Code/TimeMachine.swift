import Design
import GitLabAPI
import Kit
import Markup
import Observation
import SwiftUI
import Texts

/// A file through all its versions: a hand on the slider, and lines come and go as they did.
struct TimeMachine: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    @Environment(\.accessibilityReduceMotion) private var still
    var project: ProjectID
    var ref: String
    var path: String
    /// Puts a version's text in place of what the branch has now; nil where nothing can be written.
    var restore: ((String) -> Void)?
    @State private var past = Past()
    @State private var plays = false

    var body: some View {
        let theme = Look.shared.code
        SwiftUI.Group {
            if let frame = past.frame { FrameView(frame: frame) } else if let failure = past.failure { ScrollView { Trouble(failure, retry: load).padding(.top, 80) } } else { ProgressView().controlSize(.large).frame(maxWidth: .infinity, maxHeight: .infinity) }
        }
        .background(theme.paper)
        .screen(path.split(separator: "/").last.map(String.init) ?? path)
        .navigationSubtitle(T.machineTitle)
        .safeAreaBar(edge: .bottom) { if let version = past.version { panel(version) } }
        .toolbar { ToolbarItem { menu } }
        .task { await load() }
        .task(id: Shown(id: past.version?.id, theme: theme.key)) { await past.show(project, session, theme, still: still) }
        .task(id: plays) {
            while plays, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.4))
                guard plays, !Task.isCancelled else { return }
                if past.at == 0 { plays = false } else { past.at -= 1 }
            }
        }
        .sensoryFeedback(.selection, trigger: past.at)
    }
    private struct Shown: Hashable { var id: String?; var theme: String }

    private func load() async { await past.load(project, ref, path, session) }

    private func panel(_ version: Past.Version) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { router.open(.commit(project, version.id)) } label: {
                HStack(spacing: 12) {
                    AuthorPicture(version.commit, in: project, size: 32)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(version.commit.headline).font(.subheadline.weight(.semibold)).foregroundStyle(Color.primary).lineLimit(1)
                        HStack(spacing: 8) {
                            Text([version.commit.authorName, (version.commit.authoredDate ?? version.commit.createdAt).map { Ago.words($0) }].compactMap(\.self).joined(separator: " · ")).lineLimit(1)
                            Spacer(minLength: 0)
                            if let frame = past.frame, frame.id == version.id { Changes(frame.added, frame.removed) } else { ProgressView().controlSize(.small) }
                        }
                        .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityHint(T.machineCommit)
            if past.versions.count > 1 {
                HStack(spacing: 4) {
                    step(.chevronLeft, T.machineOlder, 1).disabled(past.at >= past.versions.count - 1)
                    Slider(value: Binding { Double(past.versions.count - 1 - past.at) } set: { plays = false; past.at = past.versions.count - 1 - Int($0.rounded()) }, in: 0...Double(past.versions.count - 1), step: 1) { Text(T.machineTitle) }
                        .accessibilityValue("\(version.commit.headline), \((version.commit.authoredDate ?? version.commit.createdAt).map { Ago.words($0) } ?? "")")
                    step(.chevronRight, T.machineNewer, -1).disabled(past.at == 0)
                }
            } else if past.whole { Text(T.machineOnly).font(.footnote).foregroundStyle(.secondary) }
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
        .frame(maxWidth: 640).padding(.horizontal, 16).padding(.bottom, 4)
    }
    private func step(_ icon: Icon, _ name: String, _ by: Int) -> some View {
        Button { plays = false; past.at += by } label: { Image(icon: icon).fontWeight(.semibold).frame(width: 40, height: 40).contentShape(.rect) }.buttonStyle(.borderless).accessibilityLabel(name)
    }

    private var menu: some View {
        Menu {
            if past.versions.count > 1 { Button { if past.at == 0 { past.at = past.versions.count - 1 }; plays.toggle() } label: { Label(plays ? T.machineStop : T.machinePlay, plays ? .playerPause : .playerPlay) } }
            if let version = past.version {
                Button { router.open(.commit(project, version.id)) } label: { Label(T.machineCommit, .gitCommit) }
                Button { router.open(.file(project, ref: version.id, path: version.path, line: nil)) } label: { Label(T.machineOpen, .file) }
                if let restore, past.at > 0, let text = past.texts[version.id] { Divider(); Button { restore(text) } label: { Label(T.machineRestore, .history) } }
            }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }
}

/// The versions of a file, the newest first, and the one that is shown.
@Observable
final class Past {
    nonisolated struct Version: Sendable, Identifiable { var commit: Commit; var path: String; var id: String { commit.id } }
    nonisolated struct Row: Sendable, Identifiable { var id: Int; var number: Int?; var text: AttributedString; var said: String; var kind: Diff.Line.Kind }
    nonisolated struct Frame: Sendable {
        var id: String
        var rows: [Row]
        /// The version's own lines and who they are, for the next one to find them.
        var lines: [String], names: [Int]
        var next: Int
        var width: Int
        var added = 0, removed = 0
        var first: Int?
    }

    private(set) var versions: [Version] = []
    /// How many versions back from the newest.
    var at = 0
    private(set) var frame: Frame?
    private(set) var failure: Failure?
    /// All of them are known.
    private(set) var whole = false
    private(set) var texts: [String: String] = [:]
    var version: Version? { versions.indices.contains(at) ? versions[at] : nil }

    func load(_ project: ProjectID, _ ref: String, _ path: String, _ session: Session) async {
        guard !whole else { return }
        (versions, failure) = ([], nil)
        var (ref, path, seen) = (ref, path, Set<String>())
        do {
            // a file that had another name goes on under it
            for _ in 0..<8 {
                var page = 1, last: Commit?
                while versions.count < 1000 {
                    let found = try await session.gitlab.page(Calls.commits(project, ref: ref, path: path), page)
                    versions += found.items.filter { seen.insert($0.id).inserted }.map { Version(commit: $0, path: path) }
                    last = found.items.last ?? last
                    guard let next = found.next else { break }
                    page = next
                }
                guard let last, let parent = last.parentIds?.first, versions.count < 1000,
                      let moved = try? await session.gitlab.all(Calls.diff(project, commit: last.id)).first(where: { $0.newPath == path && $0.renamedFile && $0.oldPath != path }) else { break }
                (ref, path) = (parent, moved.oldPath)
            }
            whole = true
        } catch is CancellationError {} catch { if versions.isEmpty { failure = error as? Failure ?? .unreadable("\(error)") } }
    }

    func show(_ project: ProjectID, _ session: Session, _ theme: CodeTheme, still: Bool) async {
        guard let version else { return }
        do {
            let place = at
            // the one before it is what it is compared with
            async let mine = text(version, project, session)
            async let before: String? = versions.indices.contains(place + 1) ? text(versions[place + 1], project, session) : nil
            let new = await Self.weave(version, try await mine, over: try await before, after: frame, theme: theme)
            guard !Task.isCancelled, self.version?.id == version.id else { return }
            withAnimation(still || frame == nil ? nil : .smooth(duration: 0.35)) { frame = new }
            failure = nil
            for near in [place + 2, place - 1, place + 3, place - 2] where versions.indices.contains(near) { _ = try? await text(versions[near], project, session) }
        } catch is CancellationError {} catch { if frame == nil { failure = error as? Failure ?? .unreadable("\(error)") } }
    }

    private func text(_ version: Version, _ project: ProjectID, _ session: Session) async throws -> String {
        if let known = texts[version.id] { return known }
        var text = ""
        // the commit that took the file away has nothing to show
        do { text = String(decoding: try await session.gitlab.get(Calls.file(project, version.path, ref: version.id)).data ?? Data(), as: UTF8.self) } catch Failure.notFound {}
        texts[version.id] = text
        return text
    }

    /// The version's lines with those it took out put where they were. A line that was on the screen keeps its name, and so its place.
    @concurrent private static func weave(_ version: Version, _ text: String, over before: String?, after shown: Frame?, theme: CodeTheme) async -> Frame {
        let lines = Lines.split(text).map(Paint.flat), painted = Paint.lines(lines, lang: Paint.language(of: version.path), theme: theme)
        var next = shown?.next ?? 0, names: [Int] = []
        if let shown {
            let steps = lines.difference(from: shown.lines)
            var gone = Set<Int>(), came = Set<Int>()
            for step in steps { switch step { case let .remove(i, _, _): gone.insert(i); case let .insert(i, _, _): came.insert(i) } }
            var old = 0
            for i in lines.indices {
                if came.contains(i) { names.append(next); next += 1; continue }
                while gone.contains(old) { old += 1 }
                names.append(shown.names[old])
                old += 1
            }
        } else { names = Array(lines.indices); next = lines.count }

        var frame = Frame(id: version.id, rows: [], lines: lines, names: names, next: next, width: 0)
        let parent = before.map { Lines.split($0).map(Paint.flat) }
        var gone = Set<Int>(), came = Set<Int>()
        if let parent { for step in lines.difference(from: parent) { switch step { case let .remove(i, _, _): gone.insert(i); case let .insert(i, _, _): came.insert(i) } } }
        var old = 0
        func takeGone() {
            guard let parent else { return }
            while gone.contains(old) {
                frame.rows.append(Row(id: -old - 1, number: nil, text: AttributedString(parent[old]), said: parent[old], kind: .removed))
                frame.first = frame.first ?? -old - 1
                old += 1
            }
        }
        for i in lines.indices {
            takeGone()
            let new = came.contains(i)
            frame.rows.append(Row(id: names[i], number: i + 1, text: painted[i], said: lines[i], kind: new ? .added : .same))
            if new { frame.first = frame.first ?? names[i] } else { old += 1 }
        }
        takeGone()
        (frame.added, frame.removed) = (parent == nil ? lines.count : came.count, gone.count)
        frame.width = frame.rows.map { Paint.width($0.said) }.max() ?? 0
        return frame
    }
}

private struct FrameView: View {
    var frame: Past.Frame

    var body: some View {
        let theme = Look.shared.code, m = CodeMeasure()
        let gutter = CGFloat(max(3, String(frame.lines.count).count)) * m.letter + 16
        GeometryReader { g in
            ScrollViewReader { proxy in
                ScrollView([.vertical, .horizontal]) {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(frame.rows) { row in
                            HStack(spacing: 0) {
                                Text(row.number.map(String.init) ?? "").foregroundStyle(theme.dim).frame(width: gutter - 8, alignment: .trailing)
                                Text(row.kind == .added ? "+" : row.kind == .removed ? "−" : " ").foregroundStyle(row.kind == .added ? theme.plus : theme.minus).frame(width: 20)
                                Text(row.text).foregroundStyle(row.kind == .removed ? theme.dim : theme.ink).strikethrough(row.kind == .removed, color: theme.minus).lineLimit(1).fixedSize()
                                Spacer(minLength: 0)
                            }
                            .frame(height: m.line)
                            .background(row.kind == .added ? theme.added : row.kind == .removed ? theme.removed : .clear)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(row.kind == .added ? T.diffLineAdded(line: String(row.number ?? 0), text: row.said) : row.kind == .removed ? T.diffLineRemoved(line: "", text: row.said) : T.diffLine(line: String(row.number ?? 0), text: row.said))
                            .transition(.opacity)
                        }
                    }
                    .font(Font(m.font))
                    .padding(.vertical, 8)
                    .frame(width: max(g.size.width, gutter + 24 + CGFloat(frame.width + 2) * m.letter), alignment: .leading)
                    .frame(minHeight: g.size.height, alignment: .top)
                }
                .defaultScrollAnchor(.topLeading)
                .onChange(of: frame.id) { if let first = frame.first { withAnimation(.smooth) { proxy.scrollTo(first, anchor: UnitPoint(x: 0, y: 0.35)) } } }
            }
        }
    }
}
