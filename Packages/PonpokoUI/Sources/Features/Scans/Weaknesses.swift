import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

extension Vulnerability.State {
    var words: String { switch self { case .detected: T.weaknessDetected; case .confirmed: T.weaknessConfirmed; case .dismissed: T.weaknessDismissed; case .resolved: T.weaknessResolved } }
    var icon: Icon { switch self { case .detected: .eye; case .confirmed: .alertCircle; case .dismissed: .circleMinus; case .resolved: .circleCheckFilled } }
    var color: Color { switch self { case .detected: Theme.warn; case .confirmed: Theme.bad; case .dismissed: .gray; case .resolved: Theme.ok } }
}

extension Vulnerability.Reason {
    var words: String { switch self { case .risk: T.reasonRisk; case .mistake: T.reasonMistake; case .control: T.reasonControl; case .tests: T.reasonTests; case .unrelated: T.reasonUnrelated } }
}

enum Scanner {
    /// The scanners are known by their own names, those that have one.
    static func words(_ kind: String) -> String {
        switch kind { case "SAST": T.scannerCode; case "SECRET_DETECTION": T.scannerSecrets; case "DEPENDENCY_SCANNING": T.dependenciesTitle; case "CONTAINER_SCANNING": T.scannerContainers; case "DAST": "DAST"; case "API_FUZZING": T.scannerApi; case "COVERAGE_FUZZING": T.scannerFuzzing; default: kind.replacing("_", with: " ").capitalized }
    }
}

/// What the scanners have found in a project or in all of a group, the worst first.
public struct WeaknessesScreen: View {
    private struct Key: Hashable { var filter: VulnerabilityFilter; var changes: Int }
    @Environment(Session.self) private var session
    var space: Space
    @State private var pages = Pages<Vulnerability>()
    @State private var counts = Loaded<Severities>()
    @State private var filter = VulnerabilityFilter()

    public init(_ space: Space) { self.space = space }

    public var body: some View {
        Grouped(glow: counts.value.map { $0.grave > 0 ? .red : $0.all > 0 ? .orange : .green }) {
            OldNote(from: pages.from, failure: pages.failure)
            if let c = counts.value, c.all > 0 {
                Section {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(T.weaknessesCount(count: c.all)).font(.title.weight(.bold)).contentTransition(.numericText()).accessibilityAddTraits(.isHeader)
                        Shares(Severity.allCases.reversed().map { .init($0, $0.words, $0.icon, $0.color, c[$0]) }, chosen: filter.severities) { s in
                            withAnimation { if filter.severities.contains(s) { filter.severities.remove(s) } else { filter.severities.insert(s) } }
                        }
                    }
                }
                .pageHead()
            }
            Section {
                ForEach(pages.items) { v in WeaknessRow(weakness: v, showsProject: space.isGroup) }
                ListEnd(pages, retry: load) { Blank(.shieldCheck, filter.count > 0 ? T.searchNothing : T.weaknessesNone, filter.count > 0 ? nil : T.weaknessesNoneText) }
            }
        }
        .refreshable { await load() }
        .screen(T.weaknessesTitle)
        .toolbar { ToolbarItem { menu } }
        .task(id: Key(filter: filter, changes: session.changes)) { await load() }
    }

    private var menu: some View {
        Menu {
            Part(T.weaknessState) { ForEach(Vulnerability.State.allCases, id: \.self) { s in Toggle(isOn: has(\.states, s)) { Label(s.words, s.icon) } } }
            Menu(T.incidentSeverity) { ForEach(Severity.allCases.reversed(), id: \.self) { s in Toggle(isOn: has(\.severities, s)) { Label(s.words, s.icon) } } }
            Menu(T.weaknessScanner) { ForEach(VulnerabilityFilter.kinds, id: \.self) { k in Toggle(Scanner.words(k), isOn: has(\.kinds, k)) } }
            if filter.count > 0 { Button(role: .destructive) { filter = VulnerabilityFilter() } label: { Label(T.weaknessReset, .x) } }
        } label: { Image(icon: .filter) }
            .menuActionDismissBehavior(.disabled)
            .tint(filter.count > 0 ? Theme.accent : nil).accessibilityLabel(T.filterTitle).accessibilityValue(filter.count > 0 ? String(filter.count) : "")
    }

    private func has<V: Hashable>(_ key: WritableKeyPath<VulnerabilityFilter, Set<V>>, _ value: V) -> Binding<Bool> {
        Binding { filter[keyPath: key].contains(value) } set: { on in
            if on { filter[keyPath: key].insert(value) } else { filter[keyPath: key].remove(value) }
            // none of the states would be a list of nothing
            if filter.states.isEmpty { filter.states = Set(Vulnerability.State.allCases) }
        }
    }

    private func load() async {
        let (space, filter, usual) = (space, filter, filter.count == 0)
        var wide = filter
        // the numbers of the severities stay when one of them is chosen: they are what one chooses with
        wide.severities = []
        async let sums: Void = counts.load("severities \(space.key) \(usual)", session) { [wide, session] gitlab in
            guard let c = try await gitlab.severities(in: space, path: session.way(to: space), wide) else { throw Failure.notFound }
            return c
        }
        await pages.load(usual ? "weaknesses \(space.key)" : nil, session) { [session] gitlab, after in try await gitlab.vulnerabilities(in: space, path: session.way(to: space), filter, after: after) }
        await sums
    }
}

struct WeaknessRow: View {
    @Environment(\.dynamicTypeSize) private var type
    var weakness: Vulnerability
    var showsProject = false
    var body: some View {
        let v = weakness
        NavigationLink(value: Place.vulnerability(ProjectID(path: v.project ?? ""), v.number)) { WeaknessLabel(weakness: v, over: showsProject ? v.projectName : nil) }
    }
}

struct WeaknessLabel: View {
    var weakness: Vulnerability
    var over: String?
    var body: some View {
        let v = weakness, open = v.state == .detected || v.state == .confirmed
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(icon: v.severity.icon).font(.title3).foregroundStyle(v.severity.color).frame(width: 28).accessibilityLabel(v.severity.words)
            VStack(alignment: .leading, spacing: 4) {
                if let over { Text(over).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
                Text(v.title).foregroundStyle(open ? .primary : .secondary).lineLimit(3)
                if let place = v.location?.words { Text(place).font(Mono.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
                Flow(spacing: 12) {
                    Mark(v.severity.words, v.severity.icon, v.severity.color).accessibilityHidden(true)
                    if v.state != .detected { Mark(v.state.words, v.state.icon, v.state.color) }
                    if v.gone { Mark(T.weaknessGone, .check, Theme.ok) }
                    if let kind = v.kind { Text(Scanner.words(kind)).font(.footnote).foregroundStyle(.secondary) }
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

// MARK: one

/// A weakness: what it is, where, how it is mended, and what was decided about it.
public struct WeaknessScreen: View {
    private enum Sheet: String, Identifiable { case dismiss, issue; var id: String { rawValue } }
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(Router.self) private var router
    var project: ProjectID
    var id: Int
    @State private var weakness = Loaded<Vulnerability>()
    @State private var sheet: Sheet?
    @State private var busy = false

    public init(_ project: ProjectID, _ id: Int) { self.project = project; self.id = id }

    public var body: some View {
        Showing(weakness, retry: load) { v in
            Grouped(glow: v.severity.color) {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        OldNote(from: weakness.from, failure: weakness.failure)
                        Text(v.title).font(.title.weight(.bold)).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).accessibilityAddTraits(.isHeader)
                        Flow(spacing: 8) { Pill(v.severity.words, v.severity.icon, color: v.severity.color); StatePill(v.state.words, v.state.icon, v.state.color) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .pageHead()
                if v.state == .dismissed || !(v.comment ?? "").isEmpty {
                    Section {
                        if let why = v.reason { LabeledContent(T.weaknessReason) { Text(why.words) } }
                        if let said = v.comment, !said.isEmpty { Text(said).textSelection(.enabled) }
                    }
                }
                if v.gone, v.state != .resolved { Section { TileLabel(T.weaknessGone, .check, .green) } footer: { Text(T.weaknessGoneText) } }
                WeaknessFacts(weakness: v, place: place(v))
                if !v.issues.isEmpty || v.mergeRequest != nil {
                    Part(T.weaknessWork) {
                        ForEach(v.issues, id: \.self) { i in mention(i, i.state == "closed" ? .circleCheck : .circleDot, "#") }
                        if let m = v.mergeRequest { mention(m, .gitPullRequest, "!") }
                    }
                }
            }
            .refreshable { await load() }
        }
        .ownBar()
        .screen(T.weaknessTitle)
        .navigationSubtitle(weakness.value?.projectName ?? "")
        .toolbar {
            if let v = weakness.value {
                ToolbarItem { menu(v) }
                if session.canWrite { bar(v) }
            }
        }
        .sheet(item: $sheet) { what in
            switch what {
            case .dismiss: DismissSheet { why, said in await set(.dismissed, why, said) }
            case .issue: if let v = weakness.value { NewIssue(project: home(v), title: T.weaknessIssueTitle(name: v.title), text: Self.words(v)) { issue in Task { await tie(issue) } } }
            }
        }
        .task(id: session.changes) { await load() }
    }

    private func menu(_ v: Vulnerability) -> some View {
        Menu {
            if session.server.duo == true { Button { router.open(.duo(.vulnerability(v.number))) } label: { Label(T.duoExplain, .duo) } }
            if session.canWrite {
                Button { sheet = .issue } label: { Label(T.weaknessIssue, .circleDot) }
                if v.state != .detected { Button { Task { await set(.detected) } } label: { Label(T.weaknessReopen, .arrowBackUp) } }
                if v.state == .detected || v.state == .confirmed { Button { Task { await set(.resolved) } } label: { Label(T.weaknessResolve, .circleCheck) } }
            }
            WebActions(v.webUrl.flatMap(URL.init(string:)) ?? session.instance.page(home(v), "-/security/vulnerabilities/\(id)"))
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    @ToolbarContentBuilder private func bar(_ v: Vulnerability) -> some ToolbarContent {
        ToolbarSpacer(.flexible, placement: .bottomBar)
        if v.state == .detected || v.state == .confirmed { ToolbarItem(placement: .bottomBar) { Button { sheet = .dismiss } label: { Text(T.weaknessDismiss).fontWeight(.semibold) }.disabled(busy) } }
        if v.state == .detected { ToolbarItem(placement: .bottomBar) { Button { Task { await set(.confirmed) } } label: { Text(T.weaknessConfirm).fontWeight(.semibold) }.buttonStyle(.glassProminent).disabled(busy) } }
        if v.state == .confirmed { ToolbarItem(placement: .bottomBar) { Button { Task { await set(.resolved) } } label: { Text(T.weaknessResolve).fontWeight(.semibold) }.buttonStyle(.glassProminent).disabled(busy) } }
    }

    @ViewBuilder private func mention(_ m: Vulnerability.Mention, _ icon: Icon, _ sign: String) -> some View {
        let web = m.webUrl.flatMap(URL.init(string:))
        if let place = web.flatMap({ Place(url: $0, on: session.instance) }) { PlaceLink(place, web: web) { Label { Text(m.title); Text(sign + m.iid).foregroundStyle(.secondary) } icon: { Image(icon: icon) } } }
    }

    private func home(_ v: Vulnerability) -> ProjectID { v.project.map { ProjectID(path: $0) } ?? project }
    /// The file it is in, as it was when it was looked at.
    private func place(_ v: Vulnerability) -> Place? { v.blob.flatMap { URL(string: session.instance.origin + $0) }.flatMap { Place(url: $0, on: session.instance) } }
    private static func words(_ v: Vulnerability) -> String {
        [v.webUrl.map { "[\(v.title)](\($0))" }, v.location?.words.map { "`\($0)`" }, v.about, v.solution.map { "**\(T.weaknessSolution)**\n\n\($0)" }].compactMap(\.self).joined(separator: "\n\n")
    }

    private func load() async { let id = id; await weakness.load("weakness \(id)", session) { try await $0.vulnerability(id) } }
    @discardableResult private func set(_ state: Vulnerability.State, _ why: Vulnerability.Reason? = nil, _ said: String = "") async -> Bool {
        guard let v = weakness.value else { return false }
        busy = true
        defer { busy = false }
        guard await work.act(nil, { try await session.gitlab.set(state, of: v.id, because: why, said) }) else { return false }
        session.changes += 1
        return true
    }
    private func tie(_ issue: Issue) async {
        // the issue is there already; that it isn't tied to the weakness is worth a word, not a failure
        await work.act(nil) { try await session.gitlab.run(Calls.tie(vulnerability: id, to: issue.iid, of: issue.projectId)) }
        session.changes += 1
        router.open(.issue(ProjectID(path: issue.path), issue.iid))
    }
}

/// The same facts for a weakness with a page and for one a pipeline has just found.
struct WeaknessFacts: View {
    var weakness: Vulnerability
    var place: Place?
    var body: some View {
        let v = weakness, whereabouts = Whereabouts(project: v.project)
        if let words = v.location?.words {
            Part(T.weaknessWhere) {
                if let place { NavigationLink(value: place) { Text(words).font(Mono.footnote).lineLimit(3).truncationMode(.middle) } } else { Text(words).font(Mono.footnote).textSelection(.enabled) }
                if v.location?.file != nil, let package = v.location?.package { ValueRow(T.weaknessPackage, package) }
            }
        }
        if let about = v.about, !about.isEmpty { Part(T.issueDescription) { ProseView(about, in: whereabouts) } }
        if let mend = v.solution, !mend.isEmpty { Part(T.weaknessSolution) { ProseView(mend, in: whereabouts) } }
        Section {
            if let kind = v.kind { ValueRow(T.weaknessScanner, [Scanner.words(kind), v.scanner].compactMap(\.self).joined(separator: " · ")) }
            if let date = v.detectedAt { ValueRow(T.weaknessFound, Ago.words(date)) }
            ForEach((v.identifiers + v.links).filter { $0.name?.isEmpty == false || $0.url != nil }, id: \.self) { l in
                if let url = l.url.flatMap(URL.init(string:)), url.scheme?.hasPrefix("http") == true { Link(destination: url) { HStack { Text(l.name ?? url.host() ?? ""); Spacer(); Image(icon: .externalLink).foregroundStyle(.tertiary) }.contentShape(.rect) }.foregroundStyle(.primary) } else if let name = l.name { Text(name) }
            }
        }
    }
}

private struct DismissSheet: View {
    var done: (Vulnerability.Reason, String) async -> Bool
    @State private var why = Vulnerability.Reason.risk
    @State private var said = ""
    var body: some View {
        EditSheet(T.weaknessDismiss, confirm: T.weaknessDismiss, save: { await done(why, said) }) {
            Section { Picker(T.weaknessReason, selection: $why) { ForEach(Vulnerability.Reason.allCases, id: \.self) { Text($0.words).tag($0) } }.pickerStyle(.inline).labelsHidden() }
            Section { TextField(T.weaknessComment, text: $said, axis: .vertical).lineLimit(2...6) }
        }
        .presentationDetents([.medium, .large])
    }
}
