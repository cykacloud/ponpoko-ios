import Design
import GitLabAPI
import SwiftUI
import Texts

/// People of a project, several at once: the chosen ones stand first.
public struct PeoplePicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    var title: String
    var space: Space
    var done: ([User]) async -> Bool
    private let before: [User]
    @State private var chosen: [User]
    @State private var found: [User]?
    @State private var search = ""
    @State private var busy = false

    public init(_ title: String, project: ProjectID, chosen: [User], done: @escaping ([User]) async -> Bool) { self.init(title, in: .project(project), chosen: chosen, done: done) }
    public init(_ title: String, in space: Space, chosen: [User], done: @escaping ([User]) async -> Bool) {
        self.title = title
        self.space = space
        self.done = done
        before = chosen
        _chosen = State(initialValue: chosen)
    }

    public var body: some View {
        NavigationStack {
            Grouped {
                if search.isEmpty, !before.isEmpty { Section { ForEach(before) { row($0) } } }
                Section {
                    if let found {
                        let rest = search.isEmpty ? found.filter { p in !before.contains { $0.id == p.id } } : found
                        if rest.isEmpty, !search.isEmpty { Blank(.users, T.searchNothing) }
                        // the person asking is offered first: it is them most often
                        ForEach(rest.filter { $0.id == session.me.id } + rest.filter { $0.id != session.me.id }) { row($0) }
                    } else { Skeleton() }
                }
            }
            .finds($search)
            .screen(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonDone, busy: busy) { busy = true; Task { if await done(chosen) { dismiss() }; busy = false } } }
            }
            .task(id: search) {
                if !search.isEmpty { guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return } }
                if let people = try? await session.gitlab.page(Calls.members(in: space, search: search.isEmpty ? nil : search), 1, size: 50).items { found = people }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func row(_ user: User) -> some View {
        let on = chosen.contains { $0.id == user.id }
        return Button { Haptics.tap(); if on { chosen.removeAll { $0.id == user.id } } else { chosen.append(user) } } label: {
            NamedRow(user.name, "@" + user.username) { Avatar(user, size: 36) } trail: { Tick(on) }
        }
        .foregroundStyle(.primary).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The round tick of a list where several are chosen.
public struct Tick: View {
    var on: Bool
    public init(_ on: Bool) { self.on = on }
    public var body: some View {
        Image(icon: on ? .circleCheckFilled : .circle).font(.title3).foregroundStyle(on ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.tertiary)).contentTransition(.symbolEffect(.replace)).animation(.snappy, value: on)
    }
}

public struct LabelsPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    var about: String?
    var ask: (GitLab) async throws -> [GitLabAPI.Label]
    var done: ([String]) async -> Bool
    @State private var chosen: [String]
    @State private var found: [GitLabAPI.Label]?
    @State private var search = ""
    @State private var busy = false

    public init(project: ProjectID, chosen: [String], done: @escaping ([String]) async -> Bool) { self.init(in: .project(project), chosen: chosen, done: done) }
    public init(in space: Space, chosen: [String], done: @escaping ([String]) async -> Bool) { self.init(chosen: chosen, ask: { try await $0.all(Calls.labels(in: space)) }, done: done) }
    /// Labels from somewhere else than one project or group; `about` says from where.
    public init(chosen: [String], about: String? = nil, ask: @escaping (GitLab) async throws -> [GitLabAPI.Label], done: @escaping ([String]) async -> Bool) { self.about = about; self.ask = ask; self.done = done; _chosen = State(initialValue: chosen) }

    public var body: some View {
        NavigationStack {
            Grouped {
                if let found {
                    let shown = found.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
                    if shown.isEmpty { Blank(.tag, T.searchNothing) }
                    Section {
                        ForEach(shown, id: \.name) { l in
                            let on = chosen.contains(l.name)
                            Button { toggle(l.name) } label: {
                                HStack(spacing: 12) { Circle().fill(Color(css: l.color) ?? .gray).frame(width: 14, height: 14); Text(l.name); Spacer(); Tick(on) }.contentShape(.rect)
                            }
                            .foregroundStyle(.primary).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
                        }
                    } footer: { if let about, !shown.isEmpty { Text(about) } }
                } else { Skeleton() }
            }
            .finds($search)
            .screen(T.mrLabels)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonDone, busy: busy) { busy = true; Task { if await done(chosen) { dismiss() }; busy = false } } }
            }
            .task {
                // a label that is chosen and isn't among them is still there to be taken off
                let all = (try? await ask(session.gitlab)) ?? []
                found = chosen.filter { c in !all.contains { $0.name == c } }.map { GitLabAPI.Label(name: $0, color: "#8E8A9A") } + all
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func toggle(_ name: String) {
        Haptics.tap()
        if chosen.contains(name) { chosen.removeAll { $0 == name }; return }
        // `scope::value`: one of a scope at a time
        if let cut = name.range(of: "::", options: .backwards) { let scope = name[..<cut.upperBound]; chosen.removeAll { $0.hasPrefix(scope) && $0.range(of: "::", options: .backwards)?.upperBound == cut.upperBound } }
        chosen.append(name)
    }
}

/// A branch of a project, or a tag where one will do.
public struct BranchPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    var title: String
    var project: ProjectID
    var chosen: String?
    var withTags: Bool
    /// There where a list is narrowed: any branch will do.
    var any: (() -> Void)?
    var choose: (String) -> Void
    @State private var branches = Pages<Branch>()
    @State private var tags = Pages<Tag>()
    @State private var search = ""
    @State private var showsTags = false

    public init(_ title: String = T.projectBranches, project: ProjectID, chosen: String?, withTags: Bool = false, any: (() -> Void)? = nil, choose: @escaping (String) -> Void) {
        self.any = any
        self.title = title
        self.project = project
        self.chosen = chosen
        self.withTags = withTags
        self.choose = choose
    }

    private struct Key: Hashable { var search: String; var tags: Bool }

    public var body: some View {
        NavigationStack {
            Grouped {
                if showsTags {
                    ForEach(tags.items) { row($0.name) }
                    ListEnd(tags, retry: load) { Blank(.tag, T.searchNothing) }
                } else {
                    if let any, search.isEmpty { Section { Button { any(); dismiss() } label: { HStack { Label(T.commonAny, .circleDashed); Spacer(); if chosen == nil { Image(icon: .check).fontWeight(.semibold).foregroundStyle(Theme.accent) } }.contentShape(.rect) }.foregroundStyle(.primary) } }
                    ForEach(branches.items) { row($0.name) }
                    ListEnd(branches, retry: load) { Blank(.gitBranch, T.searchNothing) }
                }
            }
            .finds($search)
            .topBar { if withTags { Segments($showsTags, [(false, T.projectBranches), (true, T.projectTags)]) } }
            .screen(title)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
        .presentationDetents([.medium, .large])
        .task(id: Key(search: search, tags: showsTags)) { if !search.isEmpty { guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return } }; await load() }
    }

    private func row(_ name: String) -> some View {
        Button { choose(name); dismiss() } label: {
            HStack { Text(name).font(Mono.body).lineLimit(2).multilineTextAlignment(.leading); Spacer(); if name == chosen { Image(icon: .check).fontWeight(.semibold).foregroundStyle(Theme.accent) } }.contentShape(.rect)
        }
        .foregroundStyle(.primary)
    }

    private func load() async {
        let (project, search) = (project, search)
        if showsTags { await tags.load(nil, session) { try await Slice($0.page(Calls.tags(project, search: search.isEmpty ? nil : search), Int($1 ?? "1") ?? 1)) } } else {
            await branches.load(nil, session) { try await Slice($0.page(Calls.branches(project, search: search.isEmpty ? nil : search), Int($1 ?? "1") ?? 1)) }
        }
    }
}

/// One of a list that the server searches: a person, a milestone, a project, an issue. A tap is the choice.
public struct Choosing<Item: Codable & Sendable & Identifiable, Row: View>: View where Item.ID: Sendable {
    /// What stands over the list and isn't in it: nobody, no milestone.
    public struct Extra: Identifiable {
        var title: String
        var icon: Icon
        var chosen: Bool
        var choose: () async -> Bool
        public var id: String { title }
        public init(_ title: String, _ icon: Icon, chosen: Bool = false, choose: @escaping () async -> Bool) { self.title = title; self.icon = icon; self.chosen = chosen; self.choose = choose }
    }
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    var title: String
    var extras: [Extra]
    /// What there is to know of the list, under it.
    var about: String?
    var isChosen: (Item) -> Bool
    var ask: (GitLab, String?, Int) async throws -> Page<Item>
    var choose: (Item) async -> Bool
    var row: (Item) -> Row
    @State private var pages = Pages<Item>()
    @State private var search = ""
    @State private var busy = false

    public init(_ title: String, extras: [Extra] = [], about: String? = nil, isChosen: @escaping (Item) -> Bool = { _ in false }, ask: @escaping (GitLab, String?, Int) async throws -> Page<Item>,
                choose: @escaping (Item) async -> Bool, @ViewBuilder row: @escaping (Item) -> Row) {
        self.title = title
        self.extras = extras
        self.about = about
        self.isChosen = isChosen
        self.ask = ask
        self.choose = choose
        self.row = row
    }

    public var body: some View {
        NavigationStack {
            Grouped {
                if search.isEmpty, !extras.isEmpty {
                    Section { ForEach(extras) { e in button(e.chosen, e.choose) { Label(e.title, e.icon).foregroundStyle(.primary, .secondary) } } }
                }
                Section {
                    ForEach(pages.items) { item in button(isChosen(item), { await choose(item) }) { row(item) } }
                    ListEnd(pages, retry: load) { Blank(.search, T.searchNothing) }
                } footer: { if let about { Text(about) } }
            }
            .disabled(busy)
            .finds($search)
            .screen(title)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
        .presentationDetents([.medium, .large])
        .task(id: search) { if !search.isEmpty { guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return } }; await load() }
    }

    private func button(_ on: Bool, _ choose: @escaping () async -> Bool, @ViewBuilder _ label: () -> some View) -> some View {
        Button { Haptics.tap(); busy = true; Task { if await choose() { dismiss() }; busy = false } } label: {
            HStack { label(); Spacer(minLength: 8); if on { Image(icon: .check).fontWeight(.semibold).foregroundStyle(Theme.accent) } }.contentShape(.rect)
        }
        .foregroundStyle(.primary).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
    }

    private func load() async {
        let (ask, search) = (ask, search)
        await pages.load(nil, session) { try await Slice(ask($0, search.isEmpty ? nil : search, Int($1 ?? "1") ?? 1)) }
    }
}

public struct ProjectPicker: View {
    var title: String
    var chosen: String?
    var group: String?
    var choose: (Project) async -> Bool
    public init(_ title: String = T.pickProject, chosen: String? = nil, group: String? = nil, choose: @escaping (Project) async -> Bool) { self.title = title; self.chosen = chosen; self.group = group; self.choose = choose }
    public var body: some View {
        Choosing(title, isChosen: { $0.pathWithNamespace == chosen }) { gitlab, word, n in
            try await gitlab.page(group.map { Calls.projects(under: $0, search: word) } ?? Calls.projects(.mine, search: word), n)
        } choose: { await choose($0) } row: { p in
            NamedRow(p.name, p.namespace?.fullPath ?? p.pathWithNamespace) { Avatar(p.name, p.avatarUrl, size: 36, square: true) }
        }
    }
}

public struct GroupPicker: View {
    var chosen: String?
    var choose: (GitLabAPI.Group) async -> Bool
    public init(chosen: String? = nil, choose: @escaping (GitLabAPI.Group) async -> Bool) { self.chosen = chosen; self.choose = choose }
    public var body: some View {
        Choosing(T.questionsGroup, isChosen: { $0.fullPath == chosen }) { gitlab, word, n in try await gitlab.page(Calls.groups(search: word), n) } choose: { await choose($0) } row: { g in
            NamedRow(g.name, g.fullPath) { Avatar(g.name, g.avatarUrl, size: 36, square: true) }
        }
    }
}

public struct MilestonePicker: View {
    var ask: (GitLab, String?, Int) async throws -> Page<Milestone>
    var about: String?
    var chosen: String?
    var extras: [Choosing<Milestone, AnyView>.Extra]
    var choose: (Milestone?) async -> Bool
    /// `extras` are there where a list is narrowed: any milestone, none.
    public init(in space: Space, chosen: String?, extras: [Choosing<Milestone, AnyView>.Extra]? = nil, choose: @escaping (Milestone?) async -> Bool) {
        self.init(chosen: chosen, extras: extras ?? [.init(T.milestoneNone, .x, chosen: chosen == nil) { await choose(nil) }], ask: { try await $0.page(Calls.milestones(in: space, search: $1), $2) }, choose: choose)
    }
    public init(chosen: String?, about: String? = nil, extras: [Choosing<Milestone, AnyView>.Extra], ask: @escaping (GitLab, String?, Int) async throws -> Page<Milestone>, choose: @escaping (Milestone?) async -> Bool) {
        self.chosen = chosen
        self.about = about
        self.extras = extras
        self.ask = ask
        self.choose = choose
    }
    public var body: some View {
        Choosing(T.mrMilestone, extras: extras, about: about, isChosen: { $0.title == chosen }, ask: ask) { await choose($0) } row: { m in
            AnyView(NamedRow(m.title, Day.span(m.startDate, m.dueDate) ?? "") { IconView(.flag, size: 24).foregroundStyle(.secondary) })
        }
    }
}

public extension Iteration {
    /// One made by a cadence is called by its days.
    var name: String { title.flatMap { $0.isEmpty ? nil : $0 } ?? Day.span(startDate, dueDate) ?? "" }
    /// How it stands to today: `Going on · 5 days left`.
    var when: String {
        switch state {
        case "current": [T.iterationCurrent, dueDate.flatMap(Day.left).map { $0 == 0 ? T.dayToday : T.dayLeft(count: max(0, $0)) }].compactMap(\.self).joined(separator: " · ")
        case "upcoming": startDate.flatMap(Day.left).flatMap { $0 > 0 ? T.iterationStarts(count: $0) : nil } ?? T.iterationUpcoming
        default: T.stateClosed
        }
    }
}

public struct IterationPicker: View {
    @Environment(Session.self) private var session
    var space: Space
    var chosen: Int?
    var extras: [Choosing<Iteration, AnyView>.Extra]
    var choose: (Iteration?) async -> Bool
    public init(in space: Space, chosen: Int?, extras: [Choosing<Iteration, AnyView>.Extra]? = nil, choose: @escaping (Iteration?) async -> Bool) {
        self.space = space
        self.chosen = chosen
        self.choose = choose
        self.extras = extras ?? [.init(T.iterationNone, .x, chosen: chosen == nil) { await choose(nil) }]
    }
    public var body: some View {
        // those that are over are found by their words
        Choosing(T.issueIteration, extras: extras, isChosen: { $0.id == chosen }) { [session, space] gitlab, word, _ in
            try await Page(items: gitlab.iterations(in: space, path: session.way(to: space), state: word == nil ? "opened" : "all", search: word ?? "").items)
        } choose: { await choose($0) } row: { i in
            AnyView(NamedRow(i.name, [i.cadence?.title, i.when].compactMap(\.self).joined(separator: " · ")) { IconView(.iteration, size: 24).foregroundStyle(i.state == "current" ? AnyShapeStyle(Theme.ok) : AnyShapeStyle(.secondary)) })
        }
    }
}

/// An issue by its words, or by its number.
public struct IssuePicker: View {
    var title: String
    var space: Space
    var choose: (Issue) async -> Bool
    public init(_ title: String, in space: Space, choose: @escaping (Issue) async -> Bool) { self.title = title; self.space = space; self.choose = choose }
    public var body: some View {
        Choosing(title) { gitlab, word, n in
            if let word, let project = space.project, let iid = Int(word.drop { $0 == "#" }) { return Page(items: try await gitlab.get(Calls.issue(project, iid))) }
            var filter = IssueFilter()
            filter.search = word ?? ""
            return try await gitlab.page(Calls.issues(in: space, filter), n)
        } choose: { await choose($0) } row: { i in
            NamedRow(i.title, space.isGroup ? "\(i.path.split(separator: "/").last ?? "") #\(i.iid)" : "#\(i.iid)") { IssueMark(i, size: 24) }
        }
    }
}

/// A day on a calendar, or none.
public struct DayPicker: View {
    @Environment(\.dismiss) private var dismiss
    var title: String
    var choose: (String?) async -> Bool
    private let had: Bool
    @State private var date: Date
    @State private var busy = false
    public init(_ title: String, chosen: String?, choose: @escaping (String?) async -> Bool) {
        self.title = title
        self.choose = choose
        had = chosen != nil
        _date = State(initialValue: chosen.flatMap(Day.local) ?? .now)
    }

    public var body: some View {
        NavigationStack {
            Grouped {
                Section { DatePicker(title, selection: $date, displayedComponents: .date).datePickerStyle(.graphical).labelsHidden().environment(\.locale, T.locale) }
                if had { Section { Button(T.dayClear, role: .destructive) { go(nil) }.frame(maxWidth: .infinity) } }
            }
            .screen(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonDone, busy: busy) { go(Day.text(date)) } }
            }
        }
        .presentationDetents([.large])
    }
    private func go(_ day: String?) { busy = true; Task { if await choose(day) { dismiss() }; busy = false } }
}
