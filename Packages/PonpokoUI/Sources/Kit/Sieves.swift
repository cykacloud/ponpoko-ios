import Design
import GitLabAPI
import SwiftUI
import Texts
import Vault

public extension Sieve {
    /// Where it looks.
    var place: String { switch realm { case .assigned: T.filtersAssigned; case .created: T.filtersCreated; case .review: T.filtersReview; case let .space(s): s.raw } }
    /// Where, and on which conditions, in a line.
    var about: String {
        func who(_ w: IssueFilter.Whose?, _ title: String) -> String? { switch w { case .nobody: "\(title): \(T.commonNobody)"; case .anybody: "\(title): \(T.filterAnybody)"; case let .user(u): u.name; case nil: nil } }
        var out = [place] + (filter.search.isEmpty ? [] : ["“\(filter.search)”"]) + filter.labels
        if let m = filter.milestone { out.append(m == "None" ? T.milestoneNone : m == "Any" ? T.filterWithMilestone : m) }
        out += [who(filter.assignee, T.filterAssignee), filter.author?.name, who(filter.reviewer, T.filtersReviewer), filter.draft.map { $0 ? T.filtersDraftOnly : T.filtersDraftNone }, filter.target].compactMap(\.self)
        return out.joined(separator: " · ")
    }
    /// A name for one that has none yet.
    var idea: String { filter.labels.first ?? filter.milestone.flatMap { ["None", "Any"].contains($0) ? nil : $0 } ?? { if case let .user(u) = filter.assignee ?? filter.reviewer { u.name } else { filter.author?.name } }() ?? filter.search }
}

/// Everything a saved filter lets through.
public struct SieveScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var issues = Pages<Issue>()
    @State private var requests = Pages<Brief>()
    @State private var picks = Picks()
    @State private var editing = false
    @State private var asking = false
    @State private var swapping = false
    private let first: Sieve
    public init(_ sieve: Sieve) { first = sieve }

    // it may have been changed since it was opened
    private var known: Sieve? { session.sieves.first { $0.id == first.id } }
    private var sieve: Sieve { known ?? first }
    private struct Key: Hashable { var sieve: Sieve; var changes: Int }

    public var body: some View {
        let sieve = sieve, home = sieve.realm.space.map { !$0.isGroup } ?? false
        Feed(picks) {
            if sieve.kind == .issue {
                OldNote(from: issues.from, failure: issues.failure)
                ForEach(issues.items) { IssueRow($0, showsProject: !home).pick($0.thing.id, picks) }
                ListEnd(issues, retry: load) { empty }
            } else {
                OldNote(from: requests.from, failure: requests.failure)
                ForEach(requests.items) { BriefRow($0, showsProject: !home).pick($0.thing.id, picks) }
                ListEnd(requests, retry: load) { empty }
            }
        }
        .refreshable { await load() }
        .screen(picks.title(sieve.name), large: true)
        .toolbar {
            if !picks.on {
                if session.canWrite, !things.isEmpty { ToolbarItem { SelectButton(picks) } }
                ToolbarItem {
                    Menu {
                        Button { editing = true } label: { SwiftUI.Label(T.commonEdit, .edit) }
                        TabToggle(id: sieve.id) { swapping = true }
                        Divider()
                        Button(role: .destructive) { asking = true } label: { SwiftUI.Label(T.filtersDelete, .trash) }
                    } label: { Image(icon: .dots) }
                        .accessibilityLabel(T.commonMore)
                        .confirmationDialog(T.filtersDeleteAsk, isPresented: $asking, titleVisibility: .visible) { Button(T.filtersDelete, role: .destructive) { let id = first.id; dismiss(); work.drop(filter: id, session) } }
                        .confirmationDialog(T.filtersTabSwap(count: Preferences.mostTabs), isPresented: $swapping, titleVisibility: .visible) {
                            ForEach(work.preferences.tabs, id: \.self) { spot in
                                Button(spot.place?.title ?? session.sieves.first { spot == .filter($0.id) }?.name ?? "…") { if let i = work.preferences.tabs.firstIndex(of: spot) { work.preferences.tabs[i] = .filter(first.id) } }
                            }
                        }
                }
            }
        }
        .picks(picks, of: things, in: session)
        .sheet(isPresented: $editing) { SieveEditor(sieve) }
        .task(id: Key(sieve: sieve, changes: session.changes)) { issues.clear(); requests.clear(); await load() }
    }

    private var things: [Thing] { sieve.kind == .issue ? issues.items.map(\.thing) : requests.items.map(\.thing) }
    private var empty: some View { Blank(.filter, T.filtersEmpty, T.filtersEmptyText) }

    private func load() async {
        let (sieve, me) = (sieve, session.me.username)
        if sieve.kind == .issue { await issues.load(sieve.key, session) { try await Slice($0.page(Calls.issues(sieve), Int($1 ?? "1") ?? 1)) } } else {
            await requests.load(sieve.key, session) { try await $0.briefs(Calls.mergeRequests(sieve, me: me), after: $1) }
        }
    }
}

extension Workspace {
    /// The tab it had goes with it.
    func drop(filter id: UUID, _ session: Session) {
        preferences.tabs.removeAll { $0 == .filter(id) }
        if preferences.tabs.isEmpty { preferences.tabs = Preferences().tabs }
        session.sieves.removeAll { $0.id == id }
    }
}

/// Gives a filter a tab of its own and takes it back. The last tab stays, and with all of them taken one makes room.
private struct TabToggle: View {
    @Environment(Workspace.self) private var work
    var id: UUID
    var full: () -> Void
    var body: some View {
        let tabs = work.preferences.tabs, on = tabs.contains(.filter(id))
        Toggle(isOn: Binding { on } set: { to in if to, tabs.count >= Preferences.mostTabs { full() } else if to { work.preferences.tabs.append(.filter(id)) } else { work.preferences.tabs.removeAll { $0 == .filter(id) } } }) { SwiftUI.Label(T.filtersTab, .tabs) }
            .disabled(on && tabs.count == 1)
    }
}

/// Makes a filter or changes one, with what it lets through under it.
public struct SieveEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var sieve: Sieve
    @State private var caught: Result<Caught, Failure>?
    @State private var picking: Field?
    @State private var tab = false
    private enum Field: String, Identifiable { case project, group; var id: String { rawValue } }
    private let isNew: Bool

    public init(_ sieve: Sieve? = nil, isNew: Bool? = nil) {
        self.isNew = isNew ?? (sieve == nil)
        var new = sieve ?? Sieve(kind: .issue, realm: .assigned)
        if new.name.isEmpty { new.name = new.idea }
        _sieve = State(initialValue: new)
    }

    public var body: some View {
        let tabs = work.preferences.tabs, own = tabs.contains(.filter(sieve.id)), full = !own && tabs.count >= Preferences.mostTabs
        NavigationStack {
            Grouped {
                Section { TextField(T.questionsName, text: $sieve.name) }
                Section {
                    Picker(selection: $sieve.kind) { Text(T.issuesTitle).tag(Thing.Kind.issue); Text(T.reviewsTitle).tag(Thing.Kind.mergeRequest) } label: { TileLabel(T.filtersKind, .filter, .indigo) }
                    Menu {
                        Picker("", selection: $sieve.realm) {
                            Text(T.filtersAssigned).tag(Sieve.Realm.assigned); Text(T.filtersCreated).tag(Sieve.Realm.created)
                            if sieve.kind == .mergeRequest { Text(T.filtersReview).tag(Sieve.Realm.review) }
                        }
                        .pickerStyle(.inline).labelsHidden()
                        Button { picking = .project } label: { SwiftUI.Label(T.filtersProject, .folders) }
                        Button { picking = .group } label: { SwiftUI.Label(T.filtersGroup, .usersGroup) }
                    } label: {
                        TileRow(T.filtersWhere, .folders, .blue) { HStack(spacing: 4) { Text(sieve.realm.space.map { $0.raw.split(separator: "/").last.map(String.init) ?? $0.raw } ?? sieve.place).lineLimit(1); Image(icon: .chevronUpDown).imageScale(.small) }.foregroundStyle(Theme.accent) }.contentShape(.rect)
                    }
                    .foregroundStyle(.primary)
                    .sheet(item: $picking) { field in
                        switch field {
                        case .project: ProjectPicker(chosen: sieve.realm.space?.project?.raw) { sieve.realm = .space(.project(ProjectID(path: $0.pathWithNamespace))); return true }
                        case .group: GroupPicker(chosen: sieve.realm.space?.isGroup == true ? sieve.realm.space?.raw : nil) { sieve.realm = .space(.group($0.fullPath)); return true }
                        }
                    }
                }
                FilterFields(filter: $sieve.filter, realm: sieve.realm, kind: sieve.kind, showsState: true)
                Section { Toggle(isOn: $tab) { TileLabel(T.filtersTab, .tabs, .indigo) }.disabled(full || own && tabs.count == 1) } footer: { if full { Text(T.filtersTabFull(count: Preferences.mostTabs)) } }
                answer
            }
            .screen(isNew ? T.filtersNew : T.filtersEdit)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonSave) { save() }.disabled(sieve.name.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
            .onChange(of: sieve.kind) { sieve = sieve.fitted }
            .onAppear { tab = own }
            .task(id: sieve.key) { await ask() }
        }
    }

    @ViewBuilder private var answer: some View {
        switch caught {
        case let .success(c)?:
            Part("\(T.filtersNow) · \(c.count)") {
                if c.count == 0 { Text(T.filtersEmpty).foregroundStyle(.secondary) }
                SwiftUI.Group { ForEach(c.issues.prefix(3)) { IssueRow($0) }; ForEach(c.requests.prefix(3)) { BriefRow($0) } }.allowsHitTesting(false)
            }
        case let .failure(failure)?: Part(T.filtersNow) { SwiftUI.Label(failure.words, failure.icon).foregroundStyle(.secondary) }
        case nil: Part(T.filtersNow) { Skeleton(rows: 2) }
        }
    }

    private func ask() async {
        guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return }
        do { caught = try await .success(session.gitlab.caught(by: sieve.fitted, me: session.me.username, most: 3)) } catch is CancellationError {} catch { if !Task.isCancelled { caught = .failure(error as? Failure ?? .offline) } }
    }

    private func save() {
        var new = sieve.fitted
        new.name = new.name.trimmingCharacters(in: .whitespaces)
        if let i = session.sieves.firstIndex(where: { $0.id == new.id }) { session.sieves[i] = new } else { session.sieves.append(new) }
        let spot = Preferences.Spot.filter(new.id), tabs = work.preferences.tabs
        if tab, !tabs.contains(spot), tabs.count < Preferences.mostTabs { work.preferences.tabs.append(spot) } else if !tab, tabs.count > 1 { work.preferences.tabs.removeAll { $0 == spot } }
        if isNew { work.notice = Notice(T.filtersSaved, .check, .good) }
        Haptics.done()
        dismiss()
    }
}

/// The saved filters in their order, for the settings and the home screen's arranging.
public struct SievesScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var editing: Sieve?
    @State private var making = false
    public init() {}
    public var body: some View {
        @Bindable var session = session
        Grouped {
            Section {
                ForEach(session.sieves) { s in
                    Button { editing = s } label: { NamedRow(s.name, s.about) { IconTile(s.kind == .issue ? .circleDot : .gitPullRequest, s.kind == .issue ? .green : .indigo) } }.foregroundStyle(.primary)
                }
                .onMove { session.sieves.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { gone in for id in gone.map({ session.sieves[$0].id }) { work.drop(filter: id, session) } }
                Button { making = true } label: { SwiftUI.Label(T.filtersNew, .plus) }
            } footer: { Text(T.filtersAbout) }
        }
        .screen(T.filtersTitle)
        .toolbar { if session.sieves.count > 1 { ToolbarItem { EditButton() } } }
        .sheet(isPresented: $making) { SieveEditor() }
        .opens("new") { making = true }
        .sheet(item: $editing) { SieveEditor($0) }
    }
}
