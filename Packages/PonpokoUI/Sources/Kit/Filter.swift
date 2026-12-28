import Design
import GitLabAPI
import SwiftUI
import Texts

/// What a list is narrowed to, as a button of its bar that says how many conditions there are.
public struct FilterButton: View {
    @Binding var filter: IssueFilter
    var space: Space?
    var ordered: Bool
    @State private var open = false
    /// `ordered` false: a board has an order of its own.
    public init(_ filter: Binding<IssueFilter>, in space: Space?, ordered: Bool = true) { _filter = filter; self.space = space; self.ordered = ordered }

    public var body: some View {
        Button { open = true } label: { Image(icon: .filter) }
            .badge(filter.count)
            .tint(filter.isPlain ? nil : Theme.accent)
            .accessibilityLabel(T.filterTitle).accessibilityValue(filter.count > 0 ? String(filter.count) : "")
            .sheet(isPresented: $open) { FilterSheet(filter, in: space, ordered: ordered) { filter = $0 } }
    }
}

struct FilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    var space: Space?
    var ordered: Bool
    var done: (IssueFilter) -> Void
    @State private var filter: IssueFilter
    @State private var picking: Field?
    @State private var iterates = false
    private enum Field: String, Identifiable { case labels, assignee, author, milestone, iteration; var id: String { rawValue } }

    init(_ filter: IssueFilter, in space: Space?, ordered: Bool, done: @escaping (IssueFilter) -> Void) { _filter = State(initialValue: filter); self.space = space; self.ordered = ordered; self.done = done }

    var body: some View {
        NavigationStack {
            Grouped {
                if ordered {
                    Section {
                        Picker(T.filterOrder, selection: $filter.order) { ForEach(IssueFilter.Order.allCases, id: \.self) { Text($0.title).tag($0) } }
                        Toggle(T.filterTurned, isOn: $filter.turned)
                    }
                }
                if space != nil {
                    Section {
                        row(T.mrLabels, .tag, .orange, .labels, filter.labels.isEmpty ? T.commonAny : filter.labels.count == 1 ? filter.labels[0] : String(filter.labels.count))
                        row(T.filterAssignee, .userFilled, .green, .assignee, assignee)
                        row(T.filterAuthor, .pencil, .blue, .author, filter.author?.name ?? T.commonAny)
                        row(T.mrMilestone, .flag, .red, .milestone, filter.milestone.map { $0 == "None" ? T.milestoneNone : $0 == "Any" ? T.filterWithMilestone : $0 } ?? T.commonAny)
                        if iterates || filter.iteration != nil { row(T.issueIteration, .iteration, .blue, .iteration, iteration) }
                    }
                }
                Section {
                    Picker(selection: $filter.type) {
                        Text(T.commonAny).tag(String?.none); Text(T.typeIssue).tag(Optional("issue")); Text(T.typeTask).tag(Optional("task")); Text(T.typeIncident).tag(Optional("incident"))
                    } label: { TileLabel(T.typeTitle, .bolt, .yellow) }
                    Toggle(isOn: $filter.confidential) { TileLabel(T.filterConfidential, .eyeOff, .gray) }
                }
                if !filter.isPlain { Section { Button(T.filterClear, role: .destructive) { var new = IssueFilter(state: filter.state); new.search = filter.search; withAnimation { filter = new } }.frame(maxWidth: .infinity) } }
            }
            .screen(T.filterTitle)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonDone) { done(filter); dismiss() } }
            }
            .sheet(item: $picking) { field in if let space { picker(field, space) } }
            .task { if let space, await session.iterates(in: space) == true { withAnimation { iterates = true } } }
        }
        .presentationDetents([.medium, .large])
    }

    private var assignee: String {
        switch filter.assignee { case .nobody: T.commonNobody; case .anybody: T.filterAnybody; case let .user(u): u.name; case nil: T.commonAny }
    }

    private var iteration: String {
        switch filter.iteration { case .none?: T.iterationNone; case .any: T.iterationAny; case .current: T.iterationCurrentFilter; case let .one(i): i.name; case nil: T.commonAny }
    }

    private func row(_ title: String, _ icon: Icon, _ color: Color, _ field: Field, _ value: String) -> some View {
        Button { picking = field } label: { TileLabel(title, icon, color, value: value).contentShape(.rect) }.foregroundStyle(.primary)
    }

    @ViewBuilder private func picker(_ field: Field, _ space: Space) -> some View {
        switch field {
        case .labels: LabelsPicker(in: space, chosen: filter.labels) { filter.labels = $0; return true }
        case .assignee:
            people(T.filterAssignee, space, chosen: { if case let .user(u) = filter.assignee { u.id } else { nil } }(), extras: [
                .init(T.commonAny, .circleDashed, chosen: filter.assignee == nil) { filter.assignee = nil; return true },
                .init(T.commonNobody, .x, chosen: filter.assignee == .nobody) { filter.assignee = .nobody; return true },
                .init(T.filterAnybody, .users, chosen: filter.assignee == .anybody) { filter.assignee = .anybody; return true },
            ]) { filter.assignee = .user($0) }
        case .author:
            people(T.filterAuthor, space, chosen: filter.author?.id, extras: [.init(T.commonAny, .circleDashed, chosen: filter.author == nil) { filter.author = nil; return true }]) { filter.author = $0 }
        case .milestone:
            MilestonePicker(in: space, chosen: filter.milestone, extras: [
                .init(T.commonAny, .circleDashed, chosen: filter.milestone == nil) { filter.milestone = nil; return true },
                .init(T.milestoneNone, .x, chosen: filter.milestone == "None") { filter.milestone = "None"; return true },
                .init(T.filterWithMilestone, .flag, chosen: filter.milestone == "Any") { filter.milestone = "Any"; return true },
            ]) { filter.milestone = $0?.title; return true }
        case .iteration:
            IterationPicker(in: space, chosen: { if case let .one(i) = filter.iteration { i.id } else { nil } }(), extras: [
                .init(T.commonAny, .circleDashed, chosen: filter.iteration == nil) { filter.iteration = nil; return true },
                .init(T.iterationCurrentFilter, .clock, chosen: filter.iteration == .current) { filter.iteration = .current; return true },
                .init(T.iterationNone, .x, chosen: filter.iteration == IssueFilter.When.none) { filter.iteration = IssueFilter.When.none; return true },
                .init(T.iterationAny, .iteration, chosen: filter.iteration == .any) { filter.iteration = .any; return true },
            ]) { filter.iteration = $0.map { .one($0) }; return true }
        }
    }

    private func people(_ title: String, _ space: Space, chosen: Int?, extras: [Choosing<User, AnyView>.Extra], choose: @escaping (User) -> Void) -> some View {
        Choosing(title, extras: extras, isChosen: { $0.id == chosen }) { gitlab, word, n in try await gitlab.page(Calls.members(in: space, search: word), n) } choose: { choose($0); return true } row: { u in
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
