import Design
import GitLabAPI
import SwiftUI
import Texts

/// What a list is narrowed to, as a button of its bar that says how many conditions there are.
public struct FilterButton: View {
    @Binding var filter: IssueFilter
    var realm: Sieve.Realm
    var kind: Thing.Kind
    var ordered: Bool
    @State private var open = false
    /// `ordered` false: a board has an order of its own.
    public init(_ filter: Binding<IssueFilter>, in space: Space, of kind: Thing.Kind = .issue, ordered: Bool = true) { self.init(filter, .space(space), of: kind, ordered: ordered) }
    /// A list of what is mine, wherever it is.
    public init(_ filter: Binding<IssueFilter>, _ realm: Sieve.Realm, of kind: Thing.Kind = .issue, ordered: Bool = true) { _filter = filter; self.realm = realm; self.kind = kind; self.ordered = ordered }

    public var body: some View {
        Button { open = true } label: { Image(icon: .filter) }
            .badge(filter.count)
            .tint(filter.isPlain ? nil : Theme.accent)
            .accessibilityLabel(T.filterTitle).accessibilityValue(filter.count > 0 ? String(filter.count) : "")
            .sheet(isPresented: $open) { FilterSheet(filter, realm, of: kind, ordered: ordered) { filter = $0 } }
    }
}

struct FilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    var realm: Sieve.Realm
    var kind: Thing.Kind
    var ordered: Bool
    var done: (IssueFilter) -> Void
    @State private var filter: IssueFilter
    @State private var saving = false

    init(_ filter: IssueFilter, _ realm: Sieve.Realm, of kind: Thing.Kind, ordered: Bool, done: @escaping (IssueFilter) -> Void) { _filter = State(initialValue: filter); self.realm = realm; self.kind = kind; self.ordered = ordered; self.done = done }

    var body: some View {
        NavigationStack {
            Grouped {
                FilterFields(filter: $filter, realm: realm, kind: kind, ordered: ordered)
                if !filter.isPlain {
                    Section {
                        // a board shows its columns by the filter, and a saved one is a list
                        if ordered { Button { saving = true } label: { SwiftUI.Label(T.filtersSave, .star).frame(maxWidth: .infinity) } }
                        Button(T.filterClear, role: .destructive) { var new = IssueFilter(state: filter.state); new.search = filter.search; withAnimation { filter = new } }.frame(maxWidth: .infinity)
                    }
                }
            }
            .screen(T.filterTitle)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonDone) { done(filter); dismiss() } }
            }
            .sheet(isPresented: $saving) { SieveEditor(Sieve(kind: kind, realm: realm, filter: filter), isNew: true) }
        }
        .presentationDetents([.medium, .large])
    }
}

/// The conditions one by one: of a list, and of a filter that is being saved.
struct FilterFields: View {
    @Environment(Session.self) private var session
    @Binding var filter: IssueFilter
    var realm: Sieve.Realm
    var kind: Thing.Kind
    var ordered = true
    /// A list has its states in a bar of its own.
    var showsState = false
    @State private var picking: Field?
    @State private var iterates = false
    private enum Field: String, Identifiable { case labels, assignee, author, reviewer, milestone, iteration, target; var id: String { rawValue } }
    private var space: Space? { realm.space }

    var body: some View {
        Section {
            if showsState {
                Picker(selection: $filter.state) {
                    Text(T.reviewsOpen).tag("opened")
                    if kind == .mergeRequest { Text(T.reviewsMerged).tag("merged") }
                    Text(T.reviewsClosed).tag("closed"); Text(T.commonAll).tag("all")
                } label: { TileLabel(T.filtersState, .circleDot, .green) }
                TileRow(T.filtersWords, .search, .gray) { TextField(T.commonAny, text: $filter.search).multilineTextAlignment(.trailing).autocorrectionDisabled().submitLabel(.done) }
            }
            row(T.mrLabels, .tag, .orange, .labels, filter.labels.isEmpty ? T.commonAny : filter.labels.count == 1 ? filter.labels[0] : String(filter.labels.count))
            // it is known already whose they are
            if realm != .assigned { row(T.filterAssignee, .userFilled, .green, .assignee, who(filter.assignee)) }
            if realm != .created { row(T.filterAuthor, .pencil, .blue, .author, filter.author?.name ?? T.commonAny) }
            if kind == .mergeRequest, realm != .review { row(T.filtersReviewer, .eye, .indigo, .reviewer, who(filter.reviewer)) }
            row(T.mrMilestone, .flag, .red, .milestone, filter.milestone.map { $0 == "None" ? T.milestoneNone : $0 == "Any" ? T.filterWithMilestone : $0 } ?? T.commonAny)
            if kind == .issue, iterates || filter.iteration != nil { row(T.issueIteration, .iteration, .blue, .iteration, iteration) }
        }
        .task { if let space, kind == .issue, await session.iterates(in: space) == true { withAnimation { iterates = true } } }
        Section {
            if kind == .issue {
                Picker(selection: $filter.type) {
                    Text(T.commonAny).tag(String?.none); Text(T.typeIssue).tag(Optional("issue")); Text(T.typeTask).tag(Optional("task")); Text(T.typeIncident).tag(Optional("incident"))
                } label: { TileLabel(T.typeTitle, .bolt, .yellow) }
                Toggle(isOn: $filter.confidential) { TileLabel(T.filterConfidential, .eyeOff, .gray) }
            } else {
                Picker(selection: $filter.draft) { Text(T.commonAny).tag(Bool?.none); Text(T.filtersDraftOnly).tag(Optional(true)); Text(T.filtersDraftNone).tag(Optional(false)) } label: { TileLabel(T.filtersDraft, .gitPullRequestDraft, .gray) }
                if space?.project != nil { row(T.filtersTarget, .gitBranch, .teal, .target, filter.target ?? T.commonAny) } else {
                    TileRow(T.filtersTarget, .gitBranch, .teal) { TextField(T.commonAny, text: Binding { filter.target ?? "" } set: { filter.target = $0.isEmpty ? nil : $0 }).multilineTextAlignment(.trailing).autocorrectionDisabled().textInputAutocapitalization(.never) }
                }
            }
        }
        if ordered {
            Section {
                Picker(T.filterOrder, selection: $filter.order) { ForEach(IssueFilter.Order.allCases, id: \.self) { Text($0.title).tag($0) } }
                Toggle(T.filterTurned, isOn: $filter.turned)
            }
        }
    }

    private func who(_ w: IssueFilter.Whose?) -> String { switch w { case .nobody: T.commonNobody; case .anybody: T.filterAnybody; case let .user(u): u.name; case nil: T.commonAny } }

    private var iteration: String {
        switch filter.iteration { case .none?: T.iterationNone; case .any: T.iterationAny; case .current: T.iterationCurrentFilter; case let .one(i): i.name; case nil: T.commonAny }
    }

    private func row(_ title: String, _ icon: Icon, _ color: Color, _ field: Field, _ value: String) -> some View {
        Button { picking = field } label: { TileLabel(title, icon, color, value: value).contentShape(.rect) }.foregroundStyle(.primary)
            // on the row that was pressed: a sheet of a section belongs to each of its rows
            .sheet(isPresented: Binding { picking == field } set: { if !$0, picking == field { picking = nil } }) { picker(field).environment(session) }
    }

    @ViewBuilder private func picker(_ field: Field) -> some View {
        let (realm, kind, me) = (realm, kind, session.me.username)
        switch field {
        case .labels: LabelsPicker(chosen: filter.labels, about: space == nil ? T.filtersMine : nil) { gitlab in if let space = realm.space { try await gitlab.all(Calls.labels(in: space)) } else { try await gitlab.words(of: realm, kind, me: me).labels } } done: { filter.labels = $0; return true }
        case .assignee: whose(T.filterAssignee, filter.assignee) { filter.assignee = $0 }
        case .reviewer: whose(T.filtersReviewer, filter.reviewer) { filter.reviewer = $0 }
        case .author:
            people(T.filterAuthor, chosen: filter.author?.id, extras: [.init(T.commonAny, .circleDashed, chosen: filter.author == nil) { filter.author = nil; return true }]) { filter.author = $0 }
        case .milestone:
            MilestonePicker(chosen: filter.milestone, about: space == nil ? T.filtersMine : nil, extras: [
                .init(T.commonAny, .circleDashed, chosen: filter.milestone == nil) { filter.milestone = nil; return true },
                .init(T.milestoneNone, .x, chosen: filter.milestone == "None") { filter.milestone = "None"; return true },
                .init(T.filterWithMilestone, .flag, chosen: filter.milestone == "Any") { filter.milestone = "Any"; return true },
            ]) { gitlab, word, n in
                if let space = realm.space { return try await gitlab.page(Calls.milestones(in: space, search: word), n) }
                return Page(items: try await gitlab.words(of: realm, kind, me: me).milestones.filter { word == nil || $0.title.localizedCaseInsensitiveContains(word!) })
            } choose: { filter.milestone = $0?.title; return true }
        case .iteration:
            if let space {
                IterationPicker(in: space, chosen: { if case let .one(i) = filter.iteration { i.id } else { nil } }(), extras: [
                    .init(T.commonAny, .circleDashed, chosen: filter.iteration == nil) { filter.iteration = nil; return true },
                    .init(T.iterationCurrentFilter, .clock, chosen: filter.iteration == .current) { filter.iteration = .current; return true },
                    .init(T.iterationNone, .x, chosen: filter.iteration == IssueFilter.When.none) { filter.iteration = IssueFilter.When.none; return true },
                    .init(T.iterationAny, .iteration, chosen: filter.iteration == .any) { filter.iteration = .any; return true },
                ]) { filter.iteration = $0.map { .one($0) }; return true }
            }
        case .target: if let project = space?.project { BranchPicker(T.filtersTarget, project: project, chosen: filter.target, any: { filter.target = nil }) { filter.target = $0 } }
        }
    }

    private func whose(_ title: String, _ now: IssueFilter.Whose?, set: @escaping (IssueFilter.Whose?) -> Void) -> some View {
        people(title, chosen: { if case let .user(u) = now { u.id } else { nil } }(), extras: [
            .init(T.commonAny, .circleDashed, chosen: now == nil) { set(nil); return true },
            .init(T.commonNobody, .x, chosen: now == .nobody) { set(.nobody); return true },
            .init(T.filterAnybody, .users, chosen: now == .anybody) { set(.anybody); return true },
        ]) { set(.user($0)) }
    }

    private func people(_ title: String, chosen: Int?, extras: [Choosing<User, AnyView>.Extra], choose: @escaping (User) -> Void) -> some View {
        Choosing(title, extras: extras, isChosen: { $0.id == chosen }) { [realm, kind, me = session.me.username] gitlab, word, n in
            if let space = realm.space { return try await gitlab.page(Calls.members(in: space, search: word), n) }
            return Page(items: try await gitlab.words(of: realm, kind, me: me).people.filter { word == nil || "\($0.name) \($0.username)".localizedCaseInsensitiveContains(word!) })
        } choose: { choose($0); return true } row: { u in
            AnyView(NamedRow(u.name, "@" + u.username) { Avatar(u, size: 36) })
        }
    }
}

public extension IssueFilter.Order {
    var title: String {
        switch self { case .updated: T.orderUpdated; case .created: T.orderCreated; case .due: T.orderDue; case .priority: T.orderPriority; case .popularity: T.orderPopularity; case .title: T.orderTitle }
    }
}

public extension View {
    /// A search field that asks a moment after the last letter.
    func looks(for text: Binding<String>, prompt: String, _ asked: Binding<String>) -> some View {
        finds(text, prompt)
            .task(id: text.wrappedValue) { if (try? await Task.sleep(for: .milliseconds(text.wrappedValue.isEmpty ? 0 : 350))) != nil, asked.wrappedValue != text.wrappedValue { asked.wrappedValue = text.wrappedValue } }
    }
}
