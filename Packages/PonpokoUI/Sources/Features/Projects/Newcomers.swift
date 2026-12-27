import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// The plus of a list of projects.
struct Newcomers: View {
    enum Kind: String, Identifiable { case project, group; var id: String { rawValue } }
    @Binding var making: Kind?
    var body: some View {
        Menu {
            Button { making = .project } label: { Label(T.projectNew, .folderPlus) }
            Button { making = .group } label: { Label(T.groupNew, .usersGroup) }
        } label: { Image(icon: .plus) }
            .accessibilityLabel(T.projectNew)
    }
}

/// `My Sky, 2` becomes `my-sky-2`: what an address can hold.
func slug(_ name: String) -> String {
    let latin = name.applyingTransform(.toLatin, reverse: false)?.applyingTransform(.stripDiacritics, reverse: false) ?? name
    return latin.lowercased().replacing(/[^a-z0-9_.]+/, with: "-").trimmingCharacters(in: CharacterSet(charactersIn: "-."))
}

/// Who will see it: never wider than the place it is made in.
struct ReachPicker: View {
    @Binding var reach: String
    var most: String?
    var body: some View {
        let all = ["private", "internal", "public"], end = most.flatMap(all.firstIndex) ?? 2
        Picker(T.projectAccess, selection: $reach) {
            ForEach(all[...end], id: \.self) { r in
                switch r { case "public": Label(T.projectPublic, .world).tag(r); case "internal": Label(T.projectInternal, .shield).tag(r); default: Label(T.projectPrivate, .lock).tag(r) }
            }
        } currentValueLabel: { Text(reach == "public" ? T.projectPublic : reach == "internal" ? T.projectInternal : T.projectPrivate) }
    }
}

/// Where a project goes: the person's own place or one of their groups.
struct SpaceRow: View {
    @Environment(Session.self) private var session
    @Binding var space: GitLabAPI.Namespace?
    @State private var picking = false
    var body: some View {
        Button { picking = true } label: { TileLabel(T.projectWhere, .usersGroup, .purple, value: space?.fullPath ?? session.me.username).contentShape(.rect) }.foregroundStyle(.primary)
            .sheet(isPresented: $picking) {
                Choosing(T.projectWhere, isChosen: { $0.id == space?.id }) { gitlab, word, n in try await gitlab.page(Calls.namespaces(word), n) } choose: { space = $0; return true } row: { (n: GitLabAPI.Namespace) in
                    NamedRow(n.name, n.fullPath ?? "") { Avatar(n.name, n.avatarUrl, size: 36, square: true) }
                }
            }
    }
}

struct ProjectEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var parent: GitLabAPI.Group?
    var done: (Project) -> Void
    @State private var name = ""
    @State private var path = ""
    @State private var about = ""
    @State private var space: GitLabAPI.Namespace?
    @State private var reach = "private"
    @State private var readme = true

    init(under parent: GitLabAPI.Group?, done: @escaping (Project) -> Void) { self.parent = parent; self.done = done; _space = State(initialValue: parent.map { GitLabAPI.Namespace(id: $0.id, name: $0.name, kind: "group", fullPath: $0.fullPath, avatarUrl: $0.avatarUrl) }) }

    var body: some View {
        EditSheet(T.projectNew, confirm: T.commonCreate, ready: !name.allSatisfy(\.isWhitespace) && !word.isEmpty, save: save) {
            Section {
                TextField(T.setupName, text: $name).font(.headline)
                CodeField(T.projectPath, slug(name), text: $path)
                TextField(T.issueDescription, text: $about, axis: .vertical).lineLimit(1...6)
            }
            Section { SpaceRow(space: $space); ReachPicker(reach: $reach, most: parent?.visibility) }
            Section { Toggle(T.projectReadme, isOn: $readme) } footer: { Text(T.projectReadmeText) }
        }
        .interactiveDismissDisabled(!name.isEmpty)
    }
    private var word: String { path.isEmpty ? slug(name) : path }

    private func save() async -> Bool {
        var one: Project?
        var fields: [String: JSON] = ["name": .string(name), "path": .string(word), "visibility": .string(reach), "initialize_with_readme": .bool(readme)]
        if !about.isEmpty { fields["description"] = .string(about) }
        if let space { fields["namespace_id"] = .int(space.id) }
        guard await work.act(T.projectMade, { one = try await session.gitlab.get(Calls.createProject(fields)) }), let one else { return false }
        session.changes += 1
        done(one)
        return true
    }
}

struct GroupEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var parent: GitLabAPI.Group?
    var done: (GitLabAPI.Group) -> Void
    @State private var name = ""
    @State private var path = ""
    @State private var about = ""
    @State private var reach = "private"

    init(under parent: GitLabAPI.Group?, done: @escaping (GitLabAPI.Group) -> Void) { self.parent = parent; self.done = done }

    var body: some View {
        EditSheet(parent == nil ? T.groupNew : T.groupNewUnder, confirm: T.commonCreate, ready: !name.allSatisfy(\.isWhitespace) && !word.isEmpty, save: save) {
            Section {
                TextField(T.setupName, text: $name).font(.headline)
                CodeField(T.projectPath, slug(name), text: $path)
                TextField(T.issueDescription, text: $about, axis: .vertical).lineLimit(1...6)
            } footer: { if let parent { Text(T.groupUnder(group: parent.fullPath)) } }
            Section { ReachPicker(reach: $reach, most: parent?.visibility) }
        }
        .interactiveDismissDisabled(!name.isEmpty)
    }
    private var word: String { path.isEmpty ? slug(name) : path }

    private func save() async -> Bool {
        var one: GitLabAPI.Group?
        var fields: [String: JSON] = ["name": .string(name), "path": .string(word), "visibility": .string(reach)]
        if !about.isEmpty { fields["description"] = .string(about) }
        if let parent { fields["parent_id"] = .int(parent.id) }
        guard await work.act(T.groupMade, { one = try await session.gitlab.get(Calls.createGroup(fields)) }), let one else { return false }
        session.changes += 1
        done(one)
        return true
    }
}

/// A copy of a project to change it on one's own.
struct ForkEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: Project
    var done: (Project) -> Void
    @State private var name: String
    @State private var space: GitLabAPI.Namespace?
    @State private var reach: String
    @State private var whole = false

    init(project: Project, done: @escaping (Project) -> Void) { self.project = project; self.done = done; _name = State(initialValue: project.name); _reach = State(initialValue: project.visibility ?? "private") }

    var body: some View {
        EditSheet(T.projectFork, confirm: T.projectFork, ready: !name.isEmpty, save: save) {
            Section { TextField(T.setupName, text: $name).font(.headline) } footer: { Text(T.projectForkOf(project: project.pathWithNamespace)) }
            Section { SpaceRow(space: $space); ReachPicker(reach: $reach, most: project.visibility) }
            if let branch = project.defaultBranch { Section { Toggle(T.projectForkAll, isOn: $whole) } footer: { if !whole { Text(T.projectForkOne(branch: branch)) } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() async -> Bool {
        var one: Project?
        var fields: [String: JSON] = ["name": .string(name), "path": .string(name == project.name ? project.path ?? slug(name) : slug(name)), "visibility": .string(reach)]
        if let space { fields["namespace_id"] = .int(space.id) } else { fields["namespace_path"] = .string(session.me.username) }
        if !whole, let branch = project.defaultBranch { fields["branches"] = .string(branch) }
        guard await work.act(T.projectForked, { one = try await session.gitlab.get(Calls.fork(ProjectID(project.id), fields)) }), let one else { return false }
        session.changes += 1
        done(one)
        return true
    }
}
