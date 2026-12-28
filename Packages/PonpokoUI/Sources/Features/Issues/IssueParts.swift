import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// What an issue is made of, ticked off as in Reminders; the last line is a new one being typed.
struct PartsSection: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var family: Family
    var project: String
    var reload: () async -> Void
    @State private var title = ""
    /// Ticks just made, shown before the server says so.
    @State private var ticked: [String: Bool] = [:]
    @FocusState private var typing: Bool

    private func open(_ part: Family.Member) -> Bool { ticked[part.id] ?? part.open }

    var body: some View {
        let done = family.children.count { !open($0) }
        Section {
            ForEach(family.children) { part in
                HStack(spacing: 12) {
                    Button { tick(part) } label: { Tick(!open(part)).frame(minWidth: 32, minHeight: 32).contentShape(.rect) }
                        .buttonStyle(.plain).disabled(!session.canWrite).accessibilityLabel(open(part) ? T.partFinish : T.partReturn)
                    NavigationLink(value: Place.issue(ProjectID(path: project), part.iid)) {
                        Text(part.title).foregroundStyle(open(part) ? .primary : .secondary).strikethrough(!open(part), color: .secondary).lineLimit(3)
                    }
                }
                .swipeActions { if session.canWrite { Button(role: .destructive) { detach(part) } label: { Label(T.partDetach, .x) } } }
            }
            if session.canWrite, family.taskType != nil {
                HStack(spacing: 12) {
                    Image(icon: .plusFilled).font(.title3).foregroundStyle(Theme.accent).frame(minWidth: 32).accessibilityHidden(true)
                    TextField(T.partAdd, text: $title).focused($typing).submitLabel(.next).onSubmit(add)
                }
            }
        } header: {
            HStack {
                Text(T.partsTitle)
                if !family.children.isEmpty { Text("\(done)/\(family.children.count)").monospacedDigit().contentTransition(.numericText()).accessibilityLabel(T.progressDone(all: String(family.children.count), done: String(done))) }
            }
        }
        .animation(.snappy, value: ticked)
        .onChange(of: family) { ticked = [:] }
    }

    private func tick(_ part: Family.Member) {
        let now = !open(part)
        ticked[part.id] = now
        Haptics.tap()
        Task { if await work.act(nil, { try await session.gitlab.set(part, open: now) }) { session.changes += 1 } else { ticked[part.id] = nil } }
    }
    private func detach(_ part: Family.Member) { Task { await work.act(nil) { try await session.gitlab.part(part) }; await reload() } }
    private func add() {
        let text = title.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { typing = false; return }
        title = ""
        typing = true
        Task { if await work.act(nil, { try await session.gitlab.addTask(to: family, in: project, title: text) }) { await reload() } else { title = text } }
    }
}

/// Seconds as GitLab counts them: a day has eight hours of work and a week five days.
enum Hours {
    static func words(_ seconds: Int) -> String {
        var left = seconds / 60, out: [String] = []
        for (size, name) in [(2400, { T.timeWeeks(n: $0) }), (480, { T.timeDays(n: $0) }), (60, { T.timeHours(n: $0) }), (1, { T.timeMinutes(n: $0) })] as [(Int, (String) -> String)] {
            if left >= size { out.append(name(String(left / size))); left %= size }
        }
        return out.isEmpty ? T.timeMinutes(n: "0") : out.joined(separator: " ")
    }
    /// The same as the server reads it, whatever the language of the app.
    static func code(_ minutes: Int) -> String { minutes >= 60 ? "\(minutes / 60)h\(minutes % 60 > 0 ? " \(minutes % 60)m" : "")" : "\(minutes)m" }
}

/// How long it was meant to take and how long it has taken.
struct TimeSheet: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var iid: Int
    var changed: () async -> Void
    @State private var stats: TimeStats?
    @State private var busy = false
    @State private var estimating = false
    @State private var typed = ""

    init(stats: TimeStats?, project: ProjectID, iid: Int, changed: @escaping () async -> Void) { _stats = State(initialValue: stats); self.project = project; self.iid = iid; self.changed = changed }

    var body: some View {
        let spent = stats?.totalTimeSpent ?? 0, all = stats?.timeEstimate ?? 0
        NavigationStack {
            Grouped {
                Section {
                    VStack(spacing: 12) {
                        Text(Hours.words(spent)).font(.largeTitle.weight(.semibold)).monospacedDigit().contentTransition(.numericText())
                        if all > 0 {
                            ProgressView(value: Double(min(spent, all)), total: Double(all)).tint(spent > all ? Theme.bad : Theme.accent).accessibilityHidden(true)
                            Text(spent > all ? T.timeOver(time: Hours.words(spent - all)) : T.timeLeft(time: Hours.words(all - spent))).font(.subheadline).foregroundStyle(spent > all ? AnyShapeStyle(Theme.bad.ink) : AnyShapeStyle(.secondary))
                        } else { Text(T.timeSpent).font(.subheadline).foregroundStyle(.secondary) }
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12).animation(.snappy, value: spent)
                }
                Part(T.timeAdd) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 8) {
                        ForEach([15, 30, 60, 120], id: \.self) { m in
                            Button { change { Calls.spend(project, issue: iid, Hours.code(m)) } } label: { Text("+" + Hours.words(m * 60)).font(.subheadline.weight(.medium)).lineLimit(1).frame(maxWidth: .infinity) }.softButton()
                        }
                    }
                    .padding(.vertical, 4)
                    HStack {
                        TextField("1h 30m", text: $typed).autocorrectionDisabled().textInputAutocapitalization(.never).onSubmit(addTyped).accessibilityLabel(T.timeAdd)
                        Button(action: addTyped) { Image(icon: .plusFilled).font(.title2) }.buttonStyle(.plain).foregroundStyle(Theme.accent).disabled(typed.allSatisfy(\.isWhitespace)).accessibilityLabel(T.timeAdd)
                    }
                }
                Section {
                    Button { estimating = true } label: { TileLabel(T.timeEstimate, .hourglass, .orange, value: all > 0 ? Hours.words(all) : T.commonNone).contentShape(.rect) }.foregroundStyle(.primary)
                } footer: { Text(T.timeHint) }
                if spent > 0 { Section { Button(T.timeReset, role: .destructive) { change { Calls.spend(project, issue: iid, nil) } }.frame(maxWidth: .infinity) } }
            }
            .disabled(busy)
            .screen(T.timeTitle)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
            .sheet(isPresented: $estimating) {
                EstimateSheet(minutes: all / 60) { minutes in change { Calls.estimate(project, issue: iid, minutes > 0 ? Hours.code(minutes) : nil) } }
            }
        }
        .presentationDetents([.large])
    }

    private func addTyped() {
        let text = typed.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        change({ Calls.spend(project, issue: iid, text) }) { typed = "" }
    }

    private func change(_ call: () -> Endpoint<TimeStats>, _ done: @escaping () -> Void = {}) {
        let call = call()
        busy = true
        Task {
            if await work.act(nil, { stats = try await session.gitlab.get(call) }) { done(); await changed() }
            busy = false
        }
    }
}

/// Hours and minutes on two wheels.
private struct EstimateSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var hours: Int
    @State private var minutes: Int
    var done: (Int) -> Void
    init(minutes all: Int, done: @escaping (Int) -> Void) { _hours = State(initialValue: min(all / 60, 200)); _minutes = State(initialValue: all % 60 / 15 * 15); self.done = done }
    var body: some View {
        NavigationStack {
            HStack(spacing: 0) {
                Picker(T.timeHours(n: "0"), selection: $hours) { ForEach(0...200, id: \.self) { Text(T.timeHours(n: String($0))).tag($0) } }
                Picker(T.timeMinutes(n: "0"), selection: $minutes) { ForEach([0, 15, 30, 45], id: \.self) { Text(T.timeMinutes(n: String($0))).tag($0) } }
            }
            .pickerStyle(.wheel).padding(.horizontal, 20)
            .screen(T.timeEstimate)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonDone) { done(hours * 60 + minutes); dismiss() } }
            }
        }
        .presentationDetents([.height(340)])
    }
}

struct WeightPicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var weight: Int
    @State private var busy = false
    var done: (Int?) async -> Bool
    init(chosen: Int?, done: @escaping (Int?) async -> Bool) { _weight = State(initialValue: chosen ?? -1); self.done = done }
    var body: some View {
        NavigationStack {
            Picker(T.issueWeight, selection: $weight) { Text(T.commonNone).tag(-1); ForEach(0...100, id: \.self) { Text(String($0)).tag($0) } }
                .pickerStyle(.wheel).labelsHidden()
                .screen(T.issueWeight)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { CloseButton() }
                    ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonDone, busy: busy) { busy = true; Task { if await done(weight < 0 ? nil : weight) { dismiss() }; busy = false } } }
                }
        }
        .presentationDetents([.height(340)])
    }
}

/// Another issue to tie this one to, and how they are tied.
struct LinkSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var path: String
    var iid: Int
    var known: Set<Int>
    var done: () async -> Void
    @State private var type = "relates_to"
    @State private var everywhere = false
    @State private var pages = Pages<Issue>()
    @State private var search = ""
    @State private var busy = false
    private struct Key: Hashable { var search: String; var everywhere: Bool }

    var body: some View {
        NavigationStack {
            Grouped {
                Section {
                    Picker(T.linkKind, selection: $type) { Text(T.linkRelates).tag("relates_to"); Text(T.linkBlocks).tag("blocks"); Text(T.linkBlocked).tag("is_blocked_by") }
                    Toggle(T.linkEverywhere, isOn: $everywhere)
                }
                Section {
                    ForEach(pages.items.filter { !known.contains($0.id) }) { issue in
                        Button { link(issue) } label: { NamedRow(issue.title, everywhere ? "\(issue.path)#\(issue.iid)" : "#\(issue.iid)") { IssueMark(issue, size: 24) } }.foregroundStyle(.primary)
                    }
                    ListEnd(pages, retry: load) { Blank(.search, T.searchNothing) }
                }
            }
            .disabled(busy)
            .finds($search, T.linkSearch)
            .screen(T.linkAdd)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
        .task(id: Key(search: search, everywhere: everywhere)) { if !search.isEmpty { guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return } }; await load() }
    }

    private func load() async {
        let (project, everywhere) = (project, everywhere)
        var filter = IssueFilter()
        filter.search = search
        await pages.load(nil, session) { [filter] gitlab, after in
            if !everywhere, let number = Int(filter.search.drop { $0 == "#" }) { return Slice(try await gitlab.get(Calls.issue(project, number)), next: nil) }
            let n = Int(after ?? "1") ?? 1
            return try await Slice(everywhere ? gitlab.page(Calls.issues(.all, filter), n) : gitlab.page(Calls.issues(in: .project(project), filter), n))
        }
    }

    private func link(_ other: Issue) {
        busy = true
        Task {
            if await work.act(nil, { _ = try await session.gitlab.run(Calls.link(project, issue: iid, to: other.references?.full == nil ? String(other.projectId) : other.path, other.iid, type: type)) }) { await done(); dismiss() }
            busy = false
        }
    }
}

/// A branch and a draft merge request that closes the issue: the way work on it begins.
struct StartSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var issue: Issue
    var project: ProjectID
    var made: (Int) -> Void
    @State private var name: String
    @State private var source: String?
    @State private var reviews = true
    @State private var picking = false
    @State private var busy = false

    init(issue: Issue, project: ProjectID, made: @escaping (Int) -> Void) { self.issue = issue; self.project = project; self.made = made; _name = State(initialValue: Self.branch(issue)) }

    var body: some View {
        NavigationStack {
            Grouped {
                Section(T.branchName) { TextField(T.branchName, text: $name).font(Mono.body).autocorrectionDisabled().textInputAutocapitalization(.never) }
                Section {
                    Button { picking = true } label: { TileLabel(T.branchSource, .gitBranch, .pink, value: source ?? "").contentShape(.rect) }.foregroundStyle(.primary)
                    Toggle(isOn: $reviews) { TileLabel(T.startReview, .gitPullRequest, .purple) }
                } footer: { Text(T.startHint) }
            }
            .screen(T.issueStart)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonCreate, busy: busy, action: start).disabled(source == nil || name.allSatisfy(\.isWhitespace)) }
            }
            .sheet(isPresented: $picking) { BranchPicker(project: project, chosen: source) { source = $0 } }
            .task { if source == nil { source = try? await session.gitlab.get(Calls.project(project)).defaultBranch } }
        }
        .presentationDetents([.medium, .large])
    }

    /// As GitLab itself would name it: the number, then the title in plain letters.
    static func branch(_ issue: Issue) -> String {
        let plain = (issue.title.applyingTransform(.toLatin, reverse: false)?.applyingTransform(.stripDiacritics, reverse: false) ?? issue.title).lowercased()
        let words = plain.split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }
        return String(([String(issue.iid)] + words.map(String.init)).joined(separator: "-").prefix(60)).trimmingCharacters(in: .init(charactersIn: "-"))
    }

    private func start() {
        guard let source else { return }
        busy = true
        Task {
            var opened: MergeRequest?
            let ok = await work.act(reviews ? T.mrCreated : T.branchMade) {
                // a second try after a failure halfway finds the branch already there
                do { _ = try await session.gitlab.get(Calls.createBranch(project, name, from: source)) } catch { guard reviews, (try? await session.gitlab.get(Calls.branch(project, name))) != nil else { throw error } }
                if reviews {
                    opened = try await session.gitlab.get(Calls.createMergeRequest(project, from: name, to: source, title: "Draft: " + issue.title, description: "Closes #\(issue.iid)", ["assignee_id": .int(session.me.id), "remove_source_branch": true]))
                }
            }
            busy = false
            guard ok else { return }
            session.changes += 1
            dismiss()
            if let opened { made(opened.iid) }
        }
    }
}

/// Where an issue is on its way, chosen from what its group has made up.
struct StatusRow: View {
    @Environment(Session.self) private var session
    var standing: Standing
    var set: (WorkStatus) async -> Void
    var body: some View {
        if session.canWrite {
            Picker(selection: Binding { standing.status?.id ?? "" } set: { id in if let new = standing.statuses.first(where: { $0.id == id }) { Task { await set(new) } } }) {
                if standing.status == nil { Text(T.commonNone).tag("") }
                ForEach(standing.statuses) { Text($0.name).tag($0.id) }
            } label: { label }
        } else { HStack { label; Text(standing.status?.name ?? T.commonNone).foregroundStyle(.secondary) } }
    }
    /// The tile has the colour of the status itself.
    private var label: some View { TileLabel(T.issueStatus, .status, standing.status?.color.flatMap { Color(css: $0) } ?? .gray) }
}
