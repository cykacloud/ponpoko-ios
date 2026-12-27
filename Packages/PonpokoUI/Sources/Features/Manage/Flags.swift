import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

extension FeatureFlag.Strategy {
    var words: String {
        switch kind {
        case .everybody: T.flagEverybody
        case .percent, .rollout: T.flagPercent(percent: String(percentage ?? 0))
        case .people: T.flagPeople(count: (parameters?["userIds"] ?? "").split(separator: ",").count)
        case .list: T.flagList
        case nil: name
        }
    }
    var places: String { let s = (scopes ?? []).map(\.environmentScope); return s.isEmpty || s.contains("*") ? T.variableEverywhere : s.joined(separator: ", ") }
}

struct FlagsScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    @State private var pages = Pages<FeatureFlag>()
    @State private var opened: Opened?
    @State private var removing: FeatureFlag?
    private struct Opened: Identifiable { let id = UUID(); var flag: FeatureFlag? }

    var body: some View {
        Grouped {
            Section {
                ForEach(pages.items) { f in
                    HStack(spacing: 12) {
                        Button { opened = Opened(flag: f) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(f.name).font(Mono.body.weight(.medium)).lineLimit(2)
                                if let about = f.description, !about.isEmpty { Text(about).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
                                ForEach(f.strategies ?? []) { s in Meta("\(s.words) · \(s.places)", f.active ? .users : nil) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                        }
                        .buttonStyle(.plain).disabled(!session.canWrite)
                        Toggle(f.name, isOn: Binding { f.active } set: { on in Task { await turn(f, on) } }).labelsHidden().disabled(!session.canWrite)
                    }
                    .swipeActions { if session.canWrite { Button { removing = f } label: { Label(T.commonDelete, .trash) }.tint(Theme.bad) } }
                }
                ListEnd(pages, retry: load) { Blank(.toggle, T.flagsEmpty, T.flagsAbout) }
            } footer: { if !pages.items.isEmpty { Text(T.flagsAbout) } }
        }
        .refreshable { await load() }
        .screen(T.flagsTitle)
        .toolbar { if session.canWrite { ToolbarItem { Button { opened = Opened(flag: nil) } label: { Image(icon: .plus) }.accessibilityLabel(T.flagNew) } } }
        .sheet(item: $opened) { FlagEditor(project: project, flag: $0.flag) }
        .confirmationDialog(T.flagDeleteAsk(name: removing?.name ?? ""), isPresented: Binding { removing != nil } set: { if !$0 { removing = nil } }, titleVisibility: .visible, presenting: removing) { f in Button(T.commonDelete, role: .destructive) { Task { await remove(f) } } } message: { _ in Text(T.flagDeleteText) }
        .task(id: session.changes) { await load() }
    }

    private func load() async { let project = project; await pages.load("flags \(project.raw)", session) { try await Slice($0.page(Calls.flags(project), Int($1 ?? "1") ?? 1, size: 50)) } }

    /// The switch moves at once, and back when the server says no.
    private func turn(_ f: FeatureFlag, _ on: Bool) async {
        func put(_ on: Bool) { if let i = pages.items.firstIndex(where: { $0.id == f.id }) { pages.items[i].active = on } }
        put(on)
        if await !work.act(nil, { _ = try await session.gitlab.get(Calls.update(project, flag: f.name, ["active": .bool(on)])) }) { put(!on) }
    }
    private func remove(_ f: FeatureFlag) async { if await work.act(nil, { try await session.gitlab.run(Calls.delete(project, flag: f.name)) }) { session.changes += 1 } }
}

private struct FlagEditor: View {
    /// A strategy while it is being written.
    struct Draft: Identifiable {
        let id = UUID()
        var number: Int?
        var kind: FeatureFlag.Strategy.Kind
        var percent: Double
        var people: String
        var places: String
        /// What the app has no field for goes back as it came.
        var rest: [String: String]
        init(_ s: FeatureFlag.Strategy? = nil) {
            number = s?.id
            kind = s?.kind ?? .everybody
            percent = Double(s?.percentage ?? 50)
            people = s?.parameters?["userIds"]?.replacing(",", with: ", ") ?? ""
            places = (s?.scopes ?? []).map(\.environmentScope).joined(separator: ", ")
            if places.isEmpty { places = "*" }
            rest = s?.parameters ?? [:]
        }
        var strategy: FeatureFlag.Strategy {
            let parameters: [String: String] = switch kind {
            case .everybody, .list: [:]
            case .percent: ["groupId": rest["groupId"] ?? "default", "percentage": String(Int(percent))]
            case .rollout: ["groupId": rest["groupId"] ?? "default", "rollout": String(Int(percent)), "stickiness": rest["stickiness"] ?? "default"]
            case .people: ["userIds": people.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: ",")]
            }
            let scopes = places.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            return .init(id: number, kind, parameters, in: scopes.isEmpty ? ["*"] : scopes)
        }
    }
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var flag: FeatureFlag?
    @State private var name: String
    @State private var about: String
    @State private var active: Bool
    @State private var drafts: [Draft]

    init(project: ProjectID, flag: FeatureFlag?) {
        self.project = project
        self.flag = flag
        _name = State(initialValue: flag?.name ?? "")
        _about = State(initialValue: flag?.description ?? "")
        _active = State(initialValue: flag?.active ?? true)
        _drafts = State(initialValue: flag.map { ($0.strategies ?? []).map { Draft($0) } } ?? [Draft()])
    }

    var body: some View {
        EditSheet(flag == nil ? T.flagNew : flag?.name ?? "", confirm: flag == nil ? T.commonCreate : T.commonSave, ready: name.wholeMatch(of: /[a-z][a-z0-9_\-]*[a-z0-9]/) != nil && !drafts.contains { $0.kind == .people && $0.people.isEmpty },
                  removal: flag.map { f in .init(ask: T.flagDeleteAsk(name: f.name), T.flagDeleteText, work, session) { Calls.delete(project, flag: f.name) } }, save: save) {
            Section {
                if flag == nil { CodeField(T.tokenName, "new_sky", text: $name) }
                TextField(T.issueDescription, text: $about, axis: .vertical).lineLimit(1...4)
                Switch(T.flagOn, nil, $active)
            } footer: { if flag == nil { Text(T.flagNameHint) } }
            ForEach($drafts) { $d in
                Section {
                    Picker(T.flagWho, selection: $d.kind) {
                        Text(T.flagEverybody).tag(FeatureFlag.Strategy.Kind.everybody)
                        Text(T.flagSome).tag(FeatureFlag.Strategy.Kind.rollout)
                        if d.kind == .percent { Text(T.flagSomeIds).tag(FeatureFlag.Strategy.Kind.percent) }
                        Text(T.flagIds).tag(FeatureFlag.Strategy.Kind.people)
                        if d.kind == .list { Text(T.flagList).tag(FeatureFlag.Strategy.Kind.list) }
                    }
                    if d.kind == .rollout || d.kind == .percent {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(T.flagPercent(percent: String(Int(d.percent)))).monospacedDigit().contentTransition(.numericText())
                            Slider(value: $d.percent, in: 0...100, step: 1) { Text(T.flagSome) }
                        }
                    }
                    if d.kind == .people { CodeField(T.flagIds, "sora, juno", text: $d.people, lines: 1...6) }
                    CodeField(T.flagWhere, "*", text: $d.places)
                    if drafts.count > 1 { Button(T.flagWhoRemove, role: .destructive) { withAnimation { drafts.removeAll { $0.id == d.id } } } }
                } footer: { if d.id == drafts.last?.id { Text(T.flagWhereHint) } }
            }
            Section { Button { withAnimation { drafts.append(Draft()) } } label: { Label(T.flagWhoAdd, .plus) } }
        }
    }

    private func save() async -> Bool {
        let now = drafts.map(\.strategy)
        let ok = await work.act(nil) {
            _ = try await session.gitlab.get(flag.map { Calls.update(project, flag: $0.name, ["description": .string(about), "active": .bool(active), "strategies": Calls.strategies(now, instead: $0.strategies ?? [])]) } ?? Calls.createFlag(project, name: name, about: about, active: active, now))
        }
        if ok { session.changes += 1 }
        return ok
    }
}
