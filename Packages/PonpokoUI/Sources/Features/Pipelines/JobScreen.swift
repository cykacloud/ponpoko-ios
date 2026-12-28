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
    private(set) var lines: [Row] = []
    private(set) var asked = false
    private(set) var failure: Failure?
    private(set) var firstError: Int?
    var closed: Set<Int> = [] { didSet { show() } }
    @ObservationIgnored private var log = JobLog()
    @ObservationIgnored private var reading = false
    @ObservationIgnored private var touched: Set<Int> = []

    struct Row: Identifiable { var line: JobLog.Line; var section: JobLog.Section?; var id: Int { line.id } }

    var text: String { log.lines.map(\.text).joined(separator: "\n") }
    var isEmpty: Bool { log.lines.isEmpty }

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
            firstError = new.firstError
            failure = nil
            show()
        } catch is CancellationError {} catch { failure = error as? Failure ?? .unreadable("\(error)") }
    }

    @concurrent private static func feed(_ log: JobLog, _ more: String) async -> JobLog { var l = log; l.feed(more); return l }

    private func show() {
        let sections = Dictionary(log.sections.map { ($0.id, $0) }) { a, _ in a }
        lines = log.lines.filter { !$0.inside.contains(where: closed.contains) }.map { Row(line: $0, section: $0.opens.flatMap { sections[$0] }) }
    }
    func toggle(_ section: Int) { touched.insert(section); if closed.remove(section) == nil { closed.insert(section) } }
    /// What of it is worth reading when there is little time.
    func excerpt(_ most: Int) -> String { log.excerpt(most) }
    func reveal(_ line: Int) { if let l = log.lines.first(where: { $0.id == line }) { closed.subtract(l.inside) } }
    func matches(_ text: String) -> [Int] { text.count < 2 ? [] : log.lines.filter { $0.text.localizedCaseInsensitiveContains(text) }.map(\.id) }
}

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
    /// A line somebody asked to see from another page.
    @State private var wanted: Int?
    @State private var position = ScrollPosition(edge: .top)
    @State private var atEnd = false

    public init(_ project: ProjectID, _ id: Int) { self.project = project; self.id = id }

    private var going: Bool { job.value.map { Status($0.status).going } ?? true }
    private var hits: [Int] { log.matches(search) }

    public var body: some View {
        let theme = Look.shared.code, m = CodeSize()
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(log.lines) { row in
                        LogLine(row: row, closed: row.section.map { log.closed.contains($0.id) } ?? false, marked: hits.indices.contains(hit) && hits[hit] == row.id, found: searching && !search.isEmpty ? search : nil, measure: m) {
                            if let s = row.section { withAnimation(.snappy) { log.toggle(s.id) } }
                        }
                        .id(row.id)
                    }
                    if log.isEmpty, log.asked { empty.padding(.top, 50) }
                    if going, !log.isEmpty { ProgressView().padding(14) }
                    Color.clear.frame(height: 1).id("end")
                }
                .padding(.vertical, 8)
            }
            .font(Font(m.font))
            .overlay { if !log.asked { ProgressView().controlSize(.large) } }
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.containerSize.height > $0.contentSize.height - 60 } action: { _, end in atEnd = end; if end { follows = true } }
            .onScrollPhaseChange { _, phase in if phase == .interacting { follows = false } }
            .onChange(of: log.lines.count) { if follows, going { proxy.scrollTo("end", anchor: .bottom) } }
            .onChange(of: hit) { jump(proxy) }
            .onChange(of: search) { hit = 0; jump(proxy) }
            .onChange(of: wanted) { if let line = wanted { log.reveal(line); withAnimation { proxy.scrollTo(line, anchor: .center) }; wanted = nil } }
            .safeAreaBar(edge: .top) { if let job = job.value { header(job) } }
            .safeAreaBar(edge: .bottom) { bar(proxy) }
        }
        .background(theme.paper)
        .foregroundStyle(theme.ink)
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
        .sheet(isPresented: $playing) { PlaySheet { variables in await act(.play, variables) } }
        .keeping([.job(id)], every: going ? 4 : nil) { await load() }
    }

    private func jump(_ proxy: ScrollViewProxy) {
        guard hits.indices.contains(hit) else { return }
        log.reveal(hits[hit])
        withAnimation { proxy.scrollTo(hits[hit], anchor: .center) }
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
                HStack(spacing: 7) { StatusMark(status, size: 18); Text(status.word).font(.subheadline.weight(.semibold)).foregroundStyle(status.color) }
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
                if !atEnd, !log.isEmpty { round(.arrowDown, T.jobToEnd) { follows = true; withAnimation { proxy.scrollTo("end", anchor: .bottom) } } }
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 6)
    }
    /// What there is for a job that has failed: where, why, and since when.
    private func help(_ job: Job, _ proxy: ScrollViewProxy, words: Bool) -> some View {
        HStack(spacing: 8) {
            if let error = log.firstError { Button { log.reveal(error); withAnimation { proxy.scrollTo(error, anchor: .center) } } label: { Label(T.jobFirstError, .bug).lineLimit(1).fixedSize() }.softButton(.large, bad: true) }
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
                ShareLink(item: log.text, preview: SharePreview(job.value?.name ?? T.jobTitle)) { Label(T.jobShareLog, .fileText) }
            }
            if let url = job.value?.webUrl.flatMap(URL.init(string:)) { WebActions(url) }
            if let p = job.value?.pipeline { NavigationLink(value: Place.pipeline(project, p.id)) { Label(T.mrPipeline, .rocket) } }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }
}

/// The log's letters: the chosen code size.
struct CodeSize {
    let font = Mono.code(Look.shared.codeSize, face: Look.shared.codeFace, ligatures: false)
}

private struct LogLine: View {
    var row: LogReader.Row
    var closed: Bool
    var marked: Bool
    var found: String?
    var measure: CodeSize
    var toggle: () -> Void

    var body: some View {
        let theme = Look.shared.code
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(String(row.line.id + 1)).foregroundStyle(theme.dim).frame(minWidth: 34, alignment: .trailing).accessibilityHidden(true)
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
            } else { text.frame(maxWidth: .infinity, alignment: .leading) }
        }
        .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 1.5)
        .background(marked ? Theme.warn.opacity(0.25) : .clear)
    }

    private var text: Text {
        var out = row.line.spans.reduce(into: AttributedString()) { out, span in
            var s = AttributedString(span.text)
            if let ink = span.style.ink { s.foregroundColor = CodeTheme.terminal(ink) }
            if let paper = span.style.paper { s.backgroundColor = CodeTheme.terminal(paper).opacity(0.35) }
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
    var run: ([(String, String)]) async -> Void
    @State private var variables: [Variable] = []
    @State private var busy = false
    var body: some View {
        NavigationStack {
            Grouped { VariablesPart(variables: $variables) }
                .screen(T.jobPlay)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { CloseButton() }
                    ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.jobPlay, busy: busy) { busy = true; Task { await run(variables.filled); dismiss() } } }
                }
        }
        .presentationDetents([.medium, .large])
    }
}
