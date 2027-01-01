import Charts
import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

extension Fault {
    var word: (String, Icon, Color) { isOver ? (T.faultOver, .circleCheckFilled, Theme.ok) : status == "ignored" ? (T.faultIgnored, .circleMinus, .gray) : (T.faultOpen, .alertCircle, Theme.bad) }
}

/// What breaks in the program while people use it: how often and for how many.
public struct FaultsScreen: View {
    @Environment(Session.self) private var session
    var project: ProjectID
    @State private var pages = Pages<Fault>()
    @State private var order = GitLab.FaultOrder.lastSeen
    @State private var search = ""
    @State private var asked = ""

    public init(_ project: ProjectID) { self.project = project }
    private nonisolated struct Key: Hashable { var order: GitLab.FaultOrder; var asked: String; var changes: Int }

    public var body: some View {
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { f in
                NavigationLink(value: Place.fault(project, f.id)) {
                    FeedRow(f.title, over: f.culprit ?? f.shortId ?? "", date: f.lastSeen, text: f.message == f.title ? nil : f.message, dim: f.isOver || f.status == "ignored") {
                        IconTile(.bugReport, f.isOver ? .green : f.status == "ignored" ? .gray : .red)
                    } foot: {
                        Flow(spacing: 10) {
                            Meta(T.faultTimes(count: f.count), .refresh)
                            if f.people > 0 { Meta(T.faultPeople(count: f.people), .users) }
                            if f.status != "unresolved" { Mark(f.word.0, f.word.1, f.word.2) }
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
            ListEnd(pages, retry: load) { Blank(.bugReport, asked.isEmpty ? T.faultsEmpty : T.searchNothing, asked.isEmpty ? T.faultsEmptyText : nil) }
        }
        .refreshable { await load() }
        .looks(for: $search, prompt: T.faultsSearch, $asked)
        .topBar { Segments($order, [(.lastSeen, T.faultsRecent), (.frequency, T.faultsOften), (.firstSeen, T.faultsNew)]) }
        .screen(T.faultsTitle)
        .task(id: Key(order: order, asked: asked, changes: session.changes)) { pages.clear(); await load() }
    }

    private func load() async {
        let (project, order, asked) = (project, order, asked)
        await pages.load(asked.isEmpty ? "faults \(project.raw) \(order.rawValue)" : nil, session) { [session] gitlab, after in try await gitlab.faults(session.path(of: project), search: asked, by: order, after: after) }
    }
}

/// One of them: how it goes, and the way the program has come to it.
public struct FaultScreen: View {
    @Environment(Session.self) private var session
    @Environment(\.dynamicTypeSize) private var type
    @Environment(Router.self) private var router
    var project: ProjectID
    var id: Int
    @State private var story = Loaded<FaultStory>()
    @State private var writing = false
    @State private var unfolded: Set<Int> = [0]

    public init(_ project: ProjectID, _ id: Int) { self.project = project; self.id = id }

    public var body: some View {
        Showing(story, retry: load) { s in
            let f = s.fault
            Grouped(glow: f.word.2) {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        OldNote(from: story.from, failure: story.failure)
                        Flow(spacing: 8) { StatePill(f.word.0, f.word.1, f.word.2); if let n = f.shortId { Pill(n) } }
                        Text(f.title).font(.title2.weight(.bold)).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).accessibilityAddTraits(.isHeader)
                        if let words = f.message, words != f.title { Text(words).foregroundStyle(.secondary).textSelection(.enabled) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .pageHead()
                Section {
                    HStack(spacing: 0) { number(f.count, T.faultCount); Divider(); number(f.people, T.faultWho) }.padding(.vertical, 4)
                    if f.pace.contains(where: { $0.count > 0 }) { pace(f.pace) }
                }
                Section {
                    if let date = f.lastSeen { LabeledContent(T.faultLast, value: Ago.words(date)) }
                    if let date = f.firstSeen { LabeledContent(T.faultFirst, value: Ago.words(date)) }
                    if let name = s.firstRelease { LabeledContent(T.faultSince, value: name) }
                    if let name = s.lastRelease, name != s.firstRelease { LabeledContent(T.faultUpTo, value: name) }
                    if let place = f.culprit { LabeledContent(T.faultWhere) { Text(place).font(Mono.footnote).textSelection(.enabled) } }
                    if let url = session.instance.resolve(s.issue), let place = Place(url: url, on: session.instance) { NavigationLink(value: place) { TileLabel(T.faultIssue, .circleDot, .green) } }
                }
                if !s.calls.isEmpty { Part(T.faultWay) { ForEach(Array(s.calls.enumerated()), id: \.offset) { n, call in step(call, n) } } }
            }
            .refreshable { await load() }
        }
        .screen(T.faultTitle)
        .toolbar {
            ToolbarItem {
                Menu {
                    if session.canWrite, story.value != nil { Button { writing = true } label: { Label(T.faultMakeIssue, .circleDot) } }
                    if let url = session.web(.project(project), "-/error_tracking/\(id)/details") { WebActions(url) }
                } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore)
            }
        }
        .sheet(isPresented: $writing) { if let s = story.value { NewIssue(project: project, title: s.fault.title, text: words(s)) { router.open(.issue(ProjectID(path: $0.path), $0.iid)) } } }
        .task(id: session.changes) { await load() }
    }

    private func number(_ n: Int, _ title: String) -> some View {
        VStack(spacing: 2) { Text(n.formatted(.number.locale(T.locale))).font(.title.weight(.bold).monospacedDigit()); Text(title).font(.footnote).foregroundStyle(.secondary) }
            .frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }

    private func pace(_ beats: [Fault.Beat]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(T.faultDay).font(.footnote).foregroundStyle(.secondary)
            Chart(beats, id: \.at) { BarMark(x: .value("", $0.at, unit: .hour), y: .value("", $0.count)).foregroundStyle(Theme.bad.gradient).cornerRadius(2) }
                .chartXAxis { AxisMarks(values: .stride(by: .hour, count: type.isAccessibilitySize ? 12 : 6)) { AxisGridLine(); AxisValueLabel(format: .dateTime.hour().minute().locale(T.locale)) } }
                .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
                .frame(height: 110)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore).accessibilityLabel(T.faultDay).accessibilityValue(String(beats.map(\.count).reduce(0, +)))
    }

    /// The code around the line the program stood on, as far as it was sent along.
    private func step(_ call: FaultStory.Call, _ n: Int) -> some View {
        let open = unfolded.contains(n), theme = Look.shared.code
        return VStack(alignment: .leading, spacing: 8) {
            Button { withAnimation(.snappy) { if open { unfolded.remove(n) } else { unfolded.insert(n) } } } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(call.function ?? "?").font(Mono.footnote.weight(.medium))
                        Text("\(call.file ?? "")\(call.line.map { ":\($0)" } ?? "")").font(Mono.caption).foregroundStyle(.secondary).truncationMode(.head)
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                    if !call.lines.isEmpty { Image(icon: open ? .chevronUp : .chevronDown).imageScale(.small).foregroundStyle(.tertiary) }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain).disabled(call.lines.isEmpty)
            if open, !call.lines.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(call.lines, id: \.self) { l in
                            HStack(alignment: .top, spacing: 12) {
                                Text(String(l.number)).foregroundStyle(.secondary).frame(minWidth: 34, alignment: .trailing)
                                Text(l.text.isEmpty ? " " : l.text).foregroundStyle(theme.ink)
                            }
                            .padding(.vertical, 2).padding(.horizontal, 8).frame(maxWidth: .infinity, alignment: .leading)
                            .background(l.number == call.line ? Theme.bad.opacity(0.18) : .clear)
                        }
                    }
                    .font(Mono.footnote)
                }
                .padding(.vertical, 6).background(theme.paper, in: .rect(cornerRadius: 12)).lit(by: theme)
            }
        }
        .padding(.vertical, 2)
    }

    private func words(_ s: FaultStory) -> String {
        let f = s.fault, address = f.externalUrl ?? session.web(.project(project), "-/error_tracking/\(id)/details")?.absoluteString ?? ""
        var lines = ["\(T.faultCount): \(f.count) · \(T.faultWho): \(f.people)"]
        if let date = f.firstSeen { lines.append("\(T.faultFirst): \(date.formatted(.iso8601))") }
        if let last = f.lastSeen { lines.append("\(T.faultLast): \(last.formatted(.iso8601))") }
        if let place = f.culprit { lines.append("\(T.faultWhere): `\(place)`") }
        let way = s.calls.prefix(12).map { "\($0.function ?? "?") (\($0.file ?? "")\($0.line.map { ":\($0)" } ?? ""))" }.joined(separator: "\n")
        return lines.map { "- " + $0 }.joined(separator: "\n") + (way.isEmpty ? "" : "\n\n```\n\(way)\n```") + "\n\n<\(address)>"
    }

    private func load() async { let (project, id) = (project, id); await story.load("fault \(project.raw) \(id)", session) { [session] gitlab in try await gitlab.fault(session.path(of: project), id) } }
}
