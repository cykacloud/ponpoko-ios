import Design
import GitLabAPI
import Kit
import Markup
import Observation
import SwiftUI
import Texts

/// A job's log as it is written: only the new end is read each time.
@Observable
final class LogReader {
    private(set) var pieces: [Piece] = []
    private(set) var asked = false
    private(set) var failure: Failure?
    private(set) var firstError: Int?
    /// For VoiceOver to go through.
    private(set) var troubles: [JobLog.Line] = []
    private(set) var closed: Set<Int> = []
    @ObservationIgnored private var log = JobLog()
    @ObservationIgnored private var reading = false
    @ObservationIgnored private var touched: Set<Int> = []

    nonisolated struct Row: Identifiable, Sendable { var line: JobLog.Line; var section: JobLog.Section?; var id: Int { line.id } }
    /// Some lines that are drawn together. A lazy stack asks after every child it has, and a log can have a hundred thousand lines.
    nonisolated struct Piece: Identifiable, Sendable {
        static let size = 25
        var rows: [Row]
        /// The lines of a piece answer to numbers, so the piece itself to a word.
        var id: String { "piece \(rows[0].id)" }
    }

    var text: String { log.lines.map(\.text).joined(separator: "\n") }
    var isEmpty: Bool { log.lines.isEmpty }
    var count: Int { log.lines.count }

    func read(_ project: ProjectID, _ job: Int, _ session: Session) async {
        guard !reading else { return }
        reading = true
        defer { reading = false; asked = true }
        do {
            let (more, response) = try await session.gitlab.text(Calls.log(project, job: job), from: log.bytes)
            // a server that ignores the range sends the whole log again
            let whole = response.statusCode == 200 && log.bytes > 0
            if whole, more.utf8.count == log.bytes { return }
            let old = whole ? JobLog() : log
            let new = await Self.feed(old, more)
            log = new
            for s in new.sections where s.collapsed && !touched.contains(s.id) { touched.insert(s.id); closed.insert(s.id) }
            let drawn = await Self.pieces(of: new, without: closed)
            (firstError, troubles) = await Self.look(new)
            failure = nil
            pieces = drawn
        } catch is CancellationError {} catch { failure = error as? Failure ?? .unreadable("\(error)") }
    }

    @concurrent private static func look(_ log: JobLog) async -> (Int?, [JobLog.Line]) { (log.firstError, log.troubles()) }
    @concurrent private static func feed(_ log: JobLog, _ more: String) async -> JobLog { var l = log; l.feed(more); return l }

    @concurrent private static func pieces(of log: JobLog, without closed: Set<Int>) async -> [Piece] { cut(log, closed) }
    /// The lines that are to be seen, cut into pieces.
    private nonisolated static func cut(_ log: JobLog, _ closed: Set<Int>) -> [Piece] {
        let sections = Dictionary(log.sections.map { ($0.id, $0) }) { a, _ in a }
        let rows = log.lines.filter { !$0.inside.contains(where: closed.contains) }.map { Row(line: $0, section: $0.opens.flatMap { sections[$0] }) }
        return stride(from: 0, to: rows.count, by: Piece.size).map { Piece(rows: Array(rows[$0..<min($0 + Piece.size, rows.count)])) }
    }
    func piece(with line: Int) -> String? { pieces.last { $0.rows[0].id <= line }?.id }
    func toggle(_ section: Int) { touched.insert(section); if closed.remove(section) == nil { closed.insert(section) }; pieces = Self.cut(log, closed) }
    /// What of it is worth reading when there is little time.
    func excerpt(_ most: Int) -> String { log.excerpt(most) }
    func reveal(_ line: Int) {
        guard let l = log.lines.first(where: { $0.id == line }), !closed.isDisjoint(with: l.inside) else { return }
        closed.subtract(l.inside)
        pieces = Self.cut(log, closed)
    }

    /// The lines with these words in them: looked for once, not by every row that is drawn.
    private(set) var hits: [Int] = []
    func seek(_ text: String) async {
        guard text.count > 1 else { hits = []; return }
        let found = await Self.lines(of: log, with: text)
        if !Task.isCancelled { hits = found }
    }
    @concurrent private static func lines(of log: JobLog, with text: String) async -> [Int] { log.lines.filter { $0.text.localizedCaseInsensitiveContains(text) }.map(\.id) }

    /// The log as a file for others, put together only when it is asked for.
    struct Whole: Transferable, Sendable {
        var log: JobLog
        static var transferRepresentation: some TransferRepresentation { ProxyRepresentation { $0.log.lines.map(\.text).joined(separator: "\n") } }
    }
    var whole: Whole { Whole(log: log) }
}

/// What is looked for, and in how much of the log.
private struct Seek: Equatable { var text: String; var lines: Int }

public struct JobScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var id: Int
    @State private var job = Loaded<Job>()
    @State private var log = LogReader()
    @State private var follows = true
    @State private var search = ""
    @State private var searching = false
    @State private var hit = 0
    @State private var playing = false
    @State private var errand: Errand?
    @State private var twin = false
    @State private var files = false
    /// A line somebody asked to see from another page.
    @State private var wanted: Int?
    @State private var position = ScrollPosition(edge: .top)
    @State private var atEnd = true

    public init(_ project: ProjectID, _ id: Int) { self.project = project; self.id = id }

    private var going: Bool { job.value.map { Status($0.status).going } ?? true }
    private var hits: [Int] { log.hits }

    public var body: some View {
        let theme = Look.shared.code, m = CodeSize(), chosen = hits.indices.contains(hit) ? hits[hit] : nil, numbers = max(34, CGFloat(String(log.count).count) * m.letter)
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(log.pieces) { piece in
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(piece.rows) { row in
                                LogLine(row: row, closed: row.section.map { log.closed.contains($0.id) } ?? false, marked: row.id == chosen, found: searching && search.count > 1 ? search : nil, numbers: numbers) {
                                    if let s = row.section { withAnimation(.snappy) { log.toggle(s.id) } }
                                }
                                .id(row.id)
                            }
                        }
                    }
                    if log.isEmpty, log.asked { empty.padding(.top, 50) }
                    if going, !log.isEmpty { ProgressView().padding(14) }
                    Color.clear.frame(height: 1).id("end")
                }
                .padding(.vertical, 8)
            }
            .font(Font(m.font))
            .accessibilityRotor(T.jobTroubles) { ForEach(log.troubles) { line in AccessibilityRotorEntry(line.text, id: line.id) { go(to: line.id, proxy) } } }
            .overlay { if !log.asked { ProgressView().controlSize(.large) } }
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top + $0.containerSize.height > $0.contentSize.height - 60 } action: { _, end in atEnd = end; if end { follows = true } }
            .onScrollPhaseChange { _, phase in if phase == .interacting { follows = false } }
            // only a job that is known to run is followed: the log of one that has ended is read from its beginning
            .onChange(of: job.value == nil ? 0 : log.count) { if follows, job.value != nil, going { proxy.scrollTo("end", anchor: .bottom) } }
            .onChange(of: hit) { jump(proxy) }
            .task(id: Seek(text: search, lines: log.count)) {
                let first = hits.first
                await log.seek(search)
                if hits.first != first || !hits.indices.contains(hit) { hit = 0; jump(proxy) }
            }
            .onChange(of: wanted) { if let line = wanted { go(to: line, proxy); wanted = nil } }
            // the place is kept from the start: a header that came after the log would lie on its first lines
            .safeAreaBar(edge: .top) { if let job = job.value { header(job) } else { Text(" ").font(.subheadline.weight(.semibold)).padding(.vertical, 8).accessibilityHidden(true) } }
            .scrollEdgeEffectStyle(.hard, for: .top)
            .safeAreaBar(edge: .bottom) { bar(proxy) }
        }
        .foregroundStyle(theme.ink)
        .onPaper(theme)
        .screen(job.value?.name ?? T.jobTitle)
        .ownBar()
        .searchable(text: $search, isPresented: $searching, placement: .navigationBarDrawer(displayMode: .always), prompt: T.jobSearch)
        .toolbar { ToolbarItem { menu } }
        .sheet(item: $errand) { ErrandSheet($0) }
        .navigationDestination(isPresented: $twin) { if let job = job.value { JobTwin(project: project, job: job) { wanted = $0 } } }
        .task(id: log.asked && job.value != nil) {
            // `-sheet explain` at launch is for scripts/shots.sh
            if log.asked, let job = job.value, UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["sheet"] as? String == "explain" { errand = .explain(job, log: log.excerpt) }
        }
        .sheet(isPresented: $files) { if let job = job.value { FilesSheet(project: project, job: job) { await load() } } }
        .sheet(isPresented: $playing) { PlaySheet(project: project) { variables in await act(.play, variables) } }
        .keeping([.job(id)], every: going ? 4 : nil) { await load() }
    }

    private func jump(_ proxy: ScrollViewProxy) {
        guard hits.indices.contains(hit) else { return }
        go(to: hits[hit], proxy)
    }

    /// First to the piece the line is in, since lines that aren't drawn have no place yet.
    private func go(to line: Int, _ proxy: ScrollViewProxy) {
        log.reveal(line)
        follows = false
        if let piece = log.piece(with: line) { proxy.scrollTo(piece, anchor: .center) }
        Task { try? await Task.sleep(for: .milliseconds(50)); withAnimation(.snappy) { proxy.scrollTo(line, anchor: .center) } }
    }

    private func load() async {
        let (project, id) = (project, id)
        async let info: Void = job.load("job \(project.raw) \(id)", session) { try await $0.get(Calls.job(project, id)) }
        await log.read(project, id, session)
        await info
    }

    private func act(_ action: Calls.JobAction, _ variables: [(String, String)] = []) async {
        await work.act { _ = try await session.gitlab.get(Calls.act(project, job: id, action, variables: variables)) }
        await load()
        session.changes += 1
    }

    @ViewBuilder private var empty: some View {
        if let failure = log.failure, failure != .notFound { Trouble(failure, retry: load) } else {
            let status = job.value?.status ?? ""
            Blank(status == "manual" ? .playerPlay : .terminal2, status == "manual" ? T.jobManual : going ? T.jobNoLogYet : T.jobNoLog) {
                if status == "manual", session.canWrite { Button { playing = true } label: { Label(T.jobPlay, .playerPlay) }.mainButton(.regular) }
            }
        }
    }

    private func header(_ job: Job) -> some View {
        let status = Status(job.status)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                HStack(spacing: 7) { StatusMark(status, size: 18); Text(status.word).font(.subheadline.weight(.semibold)).foregroundStyle(status.color.ink) }
                Meta(job.stage, .stairs)
                if let start = job.startedAt, status.spins { TimelineView(.periodic(from: .now, by: 1)) { Meta(Ago.length(max(0, $0.date.timeIntervalSince(start))), .clock) } } else if let length = job.duration { Meta(Ago.length(length), .clock) }
                if let c = job.coverage { Meta(T.jobCoverage(percent: c.formatted(.number.precision(.fractionLength(0...1)).locale(T.locale))), .shieldCheck) }
                if let ref = job.ref { Meta(Ref.short(ref), .gitBranch) }
                if let runner = job.runner?.description { Meta(runner, .server) }
                if let reason = job.failureReason { Meta(reason.replacing("_", with: " "), .alertTriangle) }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
    }

    private func bar(_ proxy: ScrollViewProxy) -> some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                if searching, !hits.isEmpty {
                    Text("\(hit + 1) / \(hits.count)").font(.subheadline).monospacedDigit().padding(.horizontal, 14).frame(height: 44).glassEffect(.regular, in: .capsule)
                    round(.chevronUp, T.commonPrevious) { hit = (hit + hits.count - 1) % hits.count }
                    round(.chevronDown, T.commonNext) { hit = (hit + 1) % hits.count }
                } else if !searching, let job = job.value, job.status == "failed" {
                    // where the words don't fit, the signs are enough
                    ViewThatFits(in: .horizontal) { help(job, proxy, words: true); help(job, proxy, words: false) }
                }
                Spacer(minLength: 0)
                if !searching, job.value?.artifactsFile != nil { round(.archive, T.artifactsTitle) { files = true } }
                if !atEnd, !log.isEmpty { round(.arrowDown, T.jobToEnd) { follows = true; withAnimation { proxy.scrollTo("end", anchor: .bottom) } } }
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 6)
        // a bar over the text stays a bar
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
    /// What there is for a job that has failed: where, why, and since when.
    private func help(_ job: Job, _ proxy: ScrollViewProxy, words: Bool) -> some View {
        HStack(spacing: 8) {
            if let error = log.firstError { Button { go(to: error, proxy) } label: { Label(T.jobFirstError, .bug).lineLimit(1).fixedSize() }.softButton(.large, bad: true) }
            if work.thinks, !log.isEmpty {
                let explain = { errand = .explain(job, log: log.excerpt) }
                if words { Button(action: explain) { Label(T.pocketExplain, .sparkles).lineLimit(1).fixedSize() }.softButton(.large) } else { round(.sparkles, T.pocketExplain, explain) }
            }
            round(.clockBack, T.twinTitle) { twin = true }
        }
    }
    private func round(_ icon: Icon, _ name: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { IconView(icon, size: 20).foregroundStyle(Theme.text).frame(width: 44, height: 44) }.buttonStyle(.plain).glassEffect(.regular.interactive(), in: .circle).accessibilityLabel(name)
    }

    private var menu: some View {
        Menu {
            Button { searching = true } label: { Label(T.jobSearch, .search) }
            if job.value?.status == "failed" { Button { twin = true } label: { Label(T.twinTitle, .clockBack) } }
            if session.server.duo == true { NavigationLink(value: Place.duo(.job(id))) { Label(T.duoExplain, .duo) } }
            if session.canWrite, let job = job.value {
                if job.status == "manual" { Button { playing = true } label: { Label(T.jobPlay, .playerPlay) } } else if going {
                    Button(role: .destructive) { Task { await act(.cancel) } } label: { Label(T.commonCancel, .playerStop) }
                } else { Button { Task { await act(.retry) } } label: { Label(T.pipelineRetry, .refresh) } }
            }
            Divider()
            if !log.isEmpty {
                Button { UIPasteboard.general.string = log.text; Haptics.tap() } label: { Label(T.jobCopyLog, .copy) }
                ShareLink(item: log.whole, preview: SharePreview(job.value?.name ?? T.jobTitle)) { Label(T.jobShareLog, .fileText) }
            }
            if job.value?.artifactsFile != nil { Button { files = true } label: { Label(T.artifactsTitle, .archive) } }
            if let url = job.value?.webUrl.flatMap(URL.init(string:)) { WebActions(url) }
            if let p = job.value?.pipeline { NavigationLink(value: Place.pipeline(project, p.id)) { Label(T.mrPipeline, .rocket) } }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }
}

/// The log's letters: the chosen code size.
struct CodeSize {
    let font = Mono.code(Look.shared.codeSize, face: Look.shared.codeFace, ligatures: false)
    var letter: CGFloat { ("0" as NSString).size(withAttributes: [.font: font]).width }
}

private struct LogLine: View {
    var row: LogReader.Row
    var closed: Bool
    var marked: Bool
    var found: String?
    /// How wide the numbers of the lines stand.
    var numbers: CGFloat
    var toggle: () -> Void

    var body: some View {
        let theme = Look.shared.code
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(String(row.line.id + 1)).foregroundStyle(theme.dim).frame(width: numbers, alignment: .trailing).accessibilityHidden(true)
            if let section = row.section {
                Button(action: toggle) {
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        IconView(.chevronRight, size: 13, relativeTo: .footnote).foregroundStyle(Theme.accent).rotationEffect(.degrees(closed ? 0 : 90))
                        text.fontWeight(.semibold)
                        Spacer(minLength: 0)
                        if let length = section.duration { Text(Ago.length(length)).foregroundStyle(theme.dim) }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityValue(closed ? T.commonFolded : T.commonOpened)
                .accessibilityAddTraits(.isHeader)
            } else { text.frame(maxWidth: .infinity, alignment: .leading) }
        }
        .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, row.section == nil ? 1.5 : 8)
        .background(marked ? Theme.warn.opacity(0.25) : .clear)
    }

    private var text: Text {
        var out = row.line.spans.reduce(into: AttributedString()) { out, span in
            var s = AttributedString(span.text)
            if let ink = span.style.ink { s.foregroundColor = Look.shared.code.terminal(ink) }
            if let paper = span.style.paper { s.backgroundColor = Look.shared.code.terminal(paper).opacity(0.35) }
            if span.style.bold { s.inlinePresentationIntent = .stronglyEmphasized }
            if span.style.underline { s.underlineStyle = .single }
            if span.style.dim { s.foregroundColor = Look.shared.code.dim }
            out += s
        }
        if let found, let r = out.range(of: found, options: .caseInsensitive) { out[r].backgroundColor = Theme.warn.opacity(0.45) }
        return Text(out)
    }
}

private struct PlaySheet: View {
    @Environment(\.dismiss) private var dismiss
    var project: ProjectID
    var run: ([(String, String)]) async -> Void
    @State private var variables: [Variable] = []
    @State private var freezes: [Freeze] = []
    @State private var busy = false
    var body: some View {
        NavigationStack {
            Grouped { FrostNote(freezes, project, leads: false); VariablesPart(variables: $variables) }
                .screen(T.jobPlay)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { CloseButton() }
                    ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.jobPlay, busy: busy) { busy = true; Task { await run(variables.filled); dismiss() } } }
                }
        }
        .presentationDetents([.medium, .large])
        .watches(freezes: $freezes, of: project)
    }
}
