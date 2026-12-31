import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// The tests of a pipeline: what failed first, and what each of them wrote.
public struct TestsScreen: View {
    @Environment(Session.self) private var session
    var project: ProjectID
    var pipeline: Int
    @State private var report = Loaded<TestReport>()
    @State private var rows: [TestReport.Row] = []
    @State private var outcome: TestReport.Outcome?
    @State private var search = ""
    @State private var opened: TestReport.Row?
    /// Where the files of the tests are to be opened.
    @State private var sha: String?

    public init(_ project: ProjectID, _ pipeline: Int) { self.project = project; self.pipeline = pipeline }

    public var body: some View {
        let words = search.trimmingCharacters(in: .whitespaces)
        let shown = rows.filter { (outcome == nil || $0.test.outcome == outcome) && (words.isEmpty || $0.test.title.localizedCaseInsensitiveContains(words) || $0.test.classname?.localizedCaseInsensitiveContains(words) == true) }
        Showing(report, retry: load) { report in
            Feed {
                OldNote(from: self.report.from, failure: self.report.failure)
                ForEach(report.broken, id: \.self) { s in Label("\(s.name): \(s.suiteError ?? "")", .alertTriangle).font(.footnote).foregroundStyle(Theme.warn.ink).accessibilityLabel("\(T.testsBroken): \(s.name)") }
                ForEach(shown) { row in Button { opened = row } label: { TestRow(row: row) }.foregroundStyle(.primary) }
                if shown.isEmpty { Blank(.checks, T.testsNone) }
            }
            .refreshable { await load() }
        }
        .finds($search, T.testsSearch)
        .topBar {
            Categories($outcome, [.init(nil, T.commonAll, .list, .blue, count: rows.count)] + TestReport.Outcome.allCases.map { o in .init(o, o.words, o.icon, o.color, count: rows.count { $0.test.outcome == o }) })
        }
        .screen(T.testsTitle)
        .navigationSubtitle(Text(verbatim: "#\(pipeline)"))
        .sheet(item: $opened) { TestSheet(row: $0, project: project, sha: sha) }
        .task(id: session.changes) { await load() }
    }

    private func load() async {
        let (project, id) = (project, pipeline)
        await report.load("tests \(project.raw) \(id)", session) { try await $0.get(Calls.testReport(project, pipeline: id)) }
        rows = report.value?.rows ?? []
        if sha == nil { sha = try? await session.gitlab.get(Calls.pipeline(project, id)).sha }
    }
}

private struct TestRow: View {
    var row: TestReport.Row
    var body: some View {
        let test = row.test
        HStack(alignment: .top, spacing: 12) {
            IconView(test.outcome.icon, size: 22).foregroundStyle(test.outcome.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(test.title).font(.subheadline.weight(.medium)).lineLimit(3)
                Text([test.classname, row.suite].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                if test.outcome == .failed, let first = test.output?.split(separator: "\n").first { Text(first).font(Mono.caption).foregroundStyle(Theme.bad.ink).lineLimit(2) }
            }
            Spacer(minLength: 0)
            if let time = test.executionTime, time > 0 { Text(test.took(time)).font(.footnote).monospacedDigit().foregroundStyle(.secondary) }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine).accessibilityValue(test.outcome.words)
    }
}

private struct TestSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Router.self) private var router: Router?
    var row: TestReport.Row
    var project: ProjectID
    var sha: String?

    var body: some View {
        let test = row.test
        NavigationStack {
            Grouped(glow: test.outcome.color) {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(test.outcome.words, test.outcome.icon).font(.subheadline.weight(.semibold)).foregroundStyle(test.outcome.color.ink)
                        Text(test.title).font(.title3.weight(.semibold)).textSelection(.enabled)
                        if let before = test.recentFailures, before.count > 0 { Text(T.testsBefore(count: before.count, branch: before.baseBranch ?? "main")).font(.footnote).foregroundStyle(.secondary) }
                    }
                }
                Section {
                    if !row.suite.isEmpty { ValueRow(T.testsJob, row.suite) }
                    if let time = test.executionTime { ValueRow(T.testsTime, test.took(time)) }
                    if let file = test.file, !file.isEmpty {
                        if let router, let sha { Button { dismiss(); router.open(.file(project, ref: sha, path: file, line: nil)) } label: { Label(file, .fileCode).lineLimit(2).truncationMode(.head) } } else { Label(file, .fileCode) }
                    }
                }
                Part(T.testsOutput) { if let output = test.output { CodeBlock(output, language: "").listRowInsets(.init()).listRowBackground(Color.clear) } else { Text(T.testsNoOutput).foregroundStyle(.secondary) } }
            }
            .screen(T.testsTitle)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
        .presentationDetents([.medium, .large])
    }
}

private extension TestReport.Case {
    var title: String { name ?? classname ?? file ?? "?" }
    /// Most tests take less than a second.
    func took(_ time: Double) -> String { time < 60 ? Duration.seconds(time).formatted(.units(allowed: [.seconds, .milliseconds], width: .narrow, maximumUnitCount: 1).locale(T.locale)) : Ago.length(time) }
}

private extension TestReport.Outcome {
    var words: String { switch self { case .failed: T.testsFailed; case .skipped: T.testsSkipped; case .passed: T.testsPassed } }
    var icon: Icon { switch self { case .failed: .circleXFilled; case .skipped: .circleMinus; case .passed: .circleCheckFilled } }
    var color: Color { switch self { case .failed: Theme.bad; case .skipped: .gray; case .passed: Theme.ok } }
}
