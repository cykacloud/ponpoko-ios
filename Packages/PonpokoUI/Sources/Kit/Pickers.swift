import Design
import GitLabAPI
import SwiftUI
import Texts

/// People of a project, several at once: the chosen ones stand first.
public struct PeoplePicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    var title: String
    var project: ProjectID
    var done: ([User]) async -> Bool
    private let before: [User]
    @State private var chosen: [User]
    @State private var found: [User]?
    @State private var search = ""
    @State private var busy = false

    public init(_ title: String, project: ProjectID, chosen: [User], done: @escaping ([User]) async -> Bool) {
        self.title = title
        self.project = project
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
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always))
            .screen(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonDone, busy: busy) { busy = true; Task { if await done(chosen) { dismiss() }; busy = false } } }
            }
            .task(id: search) {
                if !search.isEmpty { guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return } }
                if let people = try? await session.gitlab.page(Calls.members(project, search: search.isEmpty ? nil : search), 1, size: 50).items { found = people }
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
    var project: ProjectID
    var done: ([String]) async -> Bool
    @State private var chosen: [String]
    @State private var found: [GitLabAPI.Label]?
    @State private var search = ""
    @State private var busy = false

    public init(project: ProjectID, chosen: [String], done: @escaping ([String]) async -> Bool) { self.project = project; self.done = done; _chosen = State(initialValue: chosen) }

    public var body: some View {
        NavigationStack {
            Grouped {
                if let found {
                    let shown = found.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
                    if shown.isEmpty { Blank(.tag, T.searchNothing) }
                    ForEach(shown, id: \.name) { l in
                        let on = chosen.contains(l.name)
                        Button { toggle(l.name) } label: {
                            HStack(spacing: 12) { Circle().fill(Color(css: l.color) ?? .gray).frame(width: 14, height: 14); Text(l.name); Spacer(); Tick(on) }.contentShape(.rect)
                        }
                        .foregroundStyle(.primary).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
                    }
                } else { Skeleton() }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always))
            .screen(T.mrLabels)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonDone, busy: busy) { busy = true; Task { if await done(chosen) { dismiss() }; busy = false } } }
            }
            .task { found = (try? await session.gitlab.all(Calls.labels(project))) ?? [] }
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
    var choose: (String) -> Void
    @State private var branches = Pages<Branch>()
    @State private var tags = Pages<Tag>()
    @State private var search = ""
    @State private var showsTags = false

    public init(_ title: String = T.projectBranches, project: ProjectID, chosen: String?, withTags: Bool = false, choose: @escaping (String) -> Void) {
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
                    ForEach(branches.items) { row($0.name) }
                    ListEnd(branches, retry: load) { Blank(.gitBranch, T.searchNothing) }
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always))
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
