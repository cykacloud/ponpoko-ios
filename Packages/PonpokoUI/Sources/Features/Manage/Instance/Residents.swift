import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

extension Resident.State {
    /// nil for somebody who simply is here.
    var mark: (String, Icon, Color)? {
        switch self {
        case .active: nil
        case .waiting: (T.residentWaiting, .personCheck, Theme.warn)
        case .blocked, .ldap: (T.residentBlocked, .lock, Theme.bad)
        case .banned: (T.residentBanned, .personOff, Theme.bad)
        case .deactivated: (T.residentAsleep, .clockPause, .gray)
        }
    }
}

extension Resident.Cut {
    var title: String {
        switch self { case .active: T.residentsActive; case .waiting: T.residentsWaiting; case .admins: T.rankAdmins; case .external: T.residentsExternal; case .open: T.residentsOpen; case .blocked: T.residentsBlocked; case .bots: T.residentsBots; case .all: T.residentsAll }
    }
    var icon: Icon { switch self { case .active: .users; case .waiting: .personCheck; case .admins: .shieldCheck; case .external: .world; case .open: .lockOpen; case .blocked: .personOff; case .bots: .server; case .all: .list } }
}

/// Everybody with an account. Those who wait to be let in stand first.
struct ResidentsScreen: View {
    private struct Key: Hashable { var cut: Resident.Cut; var asked: String; var changes: Int }
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(Router.self) private var router
    @State private var pages = Pages<Resident>()
    @State private var waiting: [Resident] = []
    @State private var cut = Resident.Cut.active
    @State private var search = ""
    @State private var asked = ""
    @State private var making = false
    @State private var refusing: Resident?

    var body: some View {
        Grouped {
            if asked.isEmpty, cut == .active, !waiting.isEmpty { Part(T.residentsWaiting) { ForEach(waiting) { asker($0) } } }
            Section {
                ForEach(pages.items) { r in ResidentRow(resident: r) }
                ListEnd(pages, retry: load) { Blank(cut == .all ? .users : cut.icon, asked.isEmpty ? T.residentsNone : T.searchNothing) }
            } header: { if cut != .active { Text(cut.title) } }
        }
        .refreshable { await load() }
        .looks(for: $search, prompt: T.residentsSearch, $asked)
        .screen(T.adminUsers)
        .toolbar {
            ToolbarItem {
                Menu { Picker(T.filterTitle, selection: $cut) { ForEach(Resident.Cut.allCases, id: \.self) { Label($0.title, $0.icon).tag($0) } } } label: { Image(icon: .filter) }
                    .tint(cut == .active ? nil : Theme.accent).accessibilityLabel(T.filterTitle).accessibilityValue(cut.title)
            }
            if session.canWrite { ToolbarItem { Button { making = true } label: { Image(icon: .plus) }.accessibilityLabel(T.residentNew) } }
        }
        .sheet(isPresented: $making) { ResidentEditor(resident: nil) { router.open(.account($0.username)) } }
        .confirmationDialog(T.residentRefuseAsk(name: refusing?.name ?? ""), isPresented: Binding { refusing != nil } set: { if !$0 { refusing = nil } }, titleVisibility: .visible, presenting: refusing) { r in
            Button(T.memberRefuse, role: .destructive) { Task { await take(.reject, r) } }
        } message: { _ in Text(T.residentRefuseText) }
        .task(id: Key(cut: cut, asked: asked, changes: session.changes)) { await load() }
        .onChange(of: cut) { pages.clear() }
    }

    private func asker(_ r: Resident) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            NavigationLink(value: Place.account(r.username)) { NamedRow(r.name, r.email ?? "@" + r.username) { Avatar(r.user, size: 40) } trail: { if let date = r.createdAt { Text(Ago.words(date)).font(.subheadline).foregroundStyle(.secondary) } } }
            if session.canWrite {
                HStack(spacing: 8) {
                    Button(T.memberLetIn) { Task { await take(.approve, r) } }.softButton()
                    Button(T.memberRefuse) { refusing = r }.softButton(bad: true)
                }
                .buttonStyle(.borderless)
            }
        }
    }

    private func take(_ step: Resident.Step, _ r: Resident) async {
        guard await work.act(step == .approve ? T.residentLetIn : nil, { try await session.gitlab.run(Calls.take(step, r.id)) }) else { return }
        withAnimation { waiting.removeAll { $0.id == r.id } }
        session.changes += 1
    }

    private func load() async {
        let (cut, asked) = (cut, asked)
        async let list: Void = pages.load(nil, session) { gitlab, next in
            let page = try await gitlab.page(Calls.residents(cut, asked), Int(next ?? "1") ?? 1, size: cut == .waiting ? 100 : 30)
            var slice = Slice(page)
            if cut == .waiting { slice.items.removeAll { $0.standing != .waiting } }
            return slice
        }
        if cut == .active, asked.isEmpty, let others = try? await session.gitlab.page(Calls.residents(.waiting), 1, size: 100).items { waiting = others.filter { $0.standing == .waiting } }
        await list
    }
}

private struct ResidentRow: View {
    var resident: Resident
    var body: some View {
        let r = resident
        NavigationLink(value: Place.account(r.username)) {
            NamedRow(r.name, "@" + r.username) { Avatar(r.user, size: 40).opacity(r.standing == .active ? 1 : 0.5) } trail: {
                if let m = r.standing.mark { Mark(m.0, m.1, m.2) } else if r.isAdmin == true { Mark(T.rankAdmin, .shieldCheck, Theme.accent) } else if r.external == true { Mark(T.residentExternal, .world, Theme.warn) } else if let day = r.lastActivityOn { Text(Day.date(day).map { Ago.words($0) } ?? "").font(.subheadline).foregroundStyle(.secondary) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One account: who it is, what it may do, where it is let in, and everything that can be done to it.
public struct AccountScreen: View {
    private enum Asks: Hashable { case step(Resident.Step), factor, delete, whole }
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var name: String
    @State private var found = Pages<Resident>()
    @State private var places = Pages<Resident.Membership>()
    @State private var sums: Resident.Associations?
    @State private var editing = false
    @State private var asks: Asks?
    @State private var typed = ""

    public init(_ name: String) { self.name = name }

    public var body: some View {
        Grouped(glow: found.items.first?.standing.mark?.2) {
            if let r = found.items.first {
                Section {
                    PageTop(r.name) { Avatar(r.user, size: 88) } under: {
                        Text("@" + r.username).font(.subheadline).foregroundStyle(.secondary).textSelection(.enabled)
                        Flow {
                            if let m = r.standing.mark { StatePill(m.0, m.1, m.2) }
                            if r.isAdmin == true { Pill(T.rankAdmin, .shieldCheck, color: Theme.accent) }
                            if r.external == true { Pill(T.residentExternal, .world, color: Theme.warn) }
                            if r.bot == true { Pill(T.residentBot, .server) }
                        }
                        .padding(.top, 4)
                    }
                }
                .pageHead()
                if session.canWrite, r.standing == .waiting {
                    Section {
                        Button { Task { await take(.approve) } } label: { Label(T.memberLetIn, .check).foregroundStyle(Theme.accent) }
                        Button { asks = .step(.reject) } label: { Label(T.memberRefuse, .x).foregroundStyle(Theme.bad) }
                    }
                }
                if let note = r.note, !note.isEmpty { Part(T.residentNote) { Text(note).textSelection(.enabled) } }
                Section {
                    if let email = r.email { LabeledContent(T.residentEmail) { Text(email).textSelection(.enabled).lineLimit(1).truncationMode(.middle) } }
                    LabeledContent(T.residentFactor) { Mark(r.twoFactorEnabled == true ? T.commonOn : T.commonOff, r.twoFactorEnabled == true ? .shieldCheck : .lockOpen, r.twoFactorEnabled == true ? Theme.ok : Theme.warn) }
                    if let date = r.createdAt { ValueRow(T.residentCreated, date.formatted(.dateTime.day().month().year().locale(T.locale))) }
                    ValueRow(T.residentSeen, r.lastActivityOn.flatMap(Day.date).map { Ago.words($0) } ?? T.residentNever)
                    if let n = r.projectsLimit, n < 100_000 { ValueRow(T.residentLimit, String(n)) }
                }
                if let sums {
                    Section {
                        if let n = sums.issuesCount { ValueRow(T.issuesTitle, n.formatted(.number.locale(T.locale))) }
                        if let n = sums.mergeRequestsCount { ValueRow(T.reviewsTitle, n.formatted(.number.locale(T.locale))) }
                    }
                }
                Part(T.residentPlaces) {
                    ForEach(places.items) { p in
                        NavigationLink(value: p.isProject ? Place.project(ProjectID(p.sourceId)) : .group(String(p.sourceId))) { NamedRow(p.sourceName, p.isProject ? T.residentProject : T.residentGroup) { Avatar(p.sourceName, nil, size: 36, square: true) } trail: { Text(Rank.words(p.accessLevel)).font(.subheadline).foregroundStyle(.secondary) } }
                            .accessibilityElement(children: .combine)
                    }
                    ListEnd(places, retry: load) { Text(T.residentNowhere).foregroundStyle(.secondary) }
                }
            } else { ListEnd(found, retry: load) { Blank(.ghost, T.errorNotFound) } }
        }
        .refreshable { await load() }
        .page(named: found.items.first?.name ?? name)
        .toolbar { if let r = found.items.first { ToolbarItem { menu(r) } } }
        .sheet(isPresented: $editing) { ResidentEditor(resident: found.items.first) { _ in } }
        .confirmationDialog(question.0, isPresented: Binding { asks != nil && asks != .whole } set: { if !$0 { asks = nil } }, titleVisibility: .visible, presenting: asks) { asks in
            Button(question.2, role: .destructive) { Task { await go(asks) } }
        } message: { _ in Text(question.1) }
        .alert(T.residentWhole, isPresented: Binding { asks == .whole } set: { if !$0 { asks = nil } }) {
            TextField(name, text: $typed).autocorrectionDisabled().textInputAutocapitalization(.never)
            Button(T.commonDelete, role: .destructive) { Task { await go(.whole) } }.disabled(typed != name)
            Button(T.commonCancel, role: .cancel) {}
        } message: { Text(T.residentWholeText(name: name)) }
        .task(id: session.changes) { await load() }
    }

    private func menu(_ r: Resident) -> some View {
        Menu {
            NavigationLink(value: Place.user(r.username)) { Label(T.profilePage, .user) }
            WebActions(session.instance.page(.instance, "users/" + r.username))
            // nobody locks themselves out of their own instance by a slip of a finger
            if session.canWrite {
                Divider()
                Button { editing = true } label: { Label(T.commonEdit, .pencil) }
                if r.id != session.me.id {
                    if r.twoFactorEnabled == true { Button { asks = .factor } label: { Label(T.residentDropFactor, .key) } }
                    switch r.standing {
                    case .active:
                        Button { asks = .step(.deactivate) } label: { Label(T.residentDeactivate, .clockPause) }
                        Button { asks = .step(.block) } label: { Label(T.residentBlock, .lock) }
                        Button { asks = .step(.ban) } label: { Label(T.residentBan, .personOff) }
                    case .blocked: Button { Task { await take(.unblock) } } label: { Label(T.residentUnblock, .lockOpen) }
                    case .banned: Button { Task { await take(.unban) } } label: { Label(T.residentUnban, .lockOpen) }
                    case .deactivated: Button { Task { await take(.activate) } } label: { Label(T.residentActivate, .playerPlay) }
                    case .waiting, .ldap: EmptyView()
                    }
                    Divider()
                    Button(role: .destructive) { asks = .delete } label: { Label(T.residentDelete, .trash) }
                    Button(role: .destructive) { typed = ""; asks = .whole } label: { Label(T.residentWhole, .trash) }
                }
            }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    /// What is asked, what comes of it, and the word on the button.
    private var question: (String, String, String) {
        let who = found.items.first?.name ?? name
        return switch asks {
        case .step(.reject): (T.residentRefuseAsk(name: who), T.residentRefuseText, T.memberRefuse)
        case .step(.block): (T.residentBlockAsk(name: who), T.residentBlockText, T.residentBlock)
        case .step(.ban): (T.residentBanAsk(name: who), T.residentBanText, T.residentBan)
        case .step(.deactivate): (T.residentDeactivateAsk(name: who), T.residentDeactivateText, T.residentDeactivate)
        case .factor: (T.residentDropFactorAsk(name: who), T.residentDropFactorText, T.residentDropFactor)
        case .delete: (T.residentDeleteAsk(name: who), T.residentDeleteText, T.residentDelete)
        default: ("", "", "")
        }
    }

    private func go(_ asks: Asks) async {
        guard let r = found.items.first else { return }
        switch asks {
        case let .step(step): await take(step)
        case .factor: if await work.act(T.residentFactorDropped, { try await session.gitlab.run(Calls.dropTwoFactor(r.id)) }) { session.changes += 1 }
        case .delete, .whole:
            // the server does it in the background, and the account answers for a while yet
            if await work.act(T.residentDeleted, { try await session.gitlab.run(Calls.delete(user: r.id, whole: asks == .whole)) }) { session.changes += 1; dismiss() }
        }
    }
    private func take(_ step: Resident.Step) async {
        guard let r = found.items.first, await work.act(step == .approve ? T.residentLetIn : nil, { try await session.gitlab.run(Calls.take(step, r.id)) }) else { return }
        session.changes += 1
        if step == .reject { dismiss() }
    }

    private func load() async {
        let name = name
        await found.load(nil, session) { gitlab, _ in
            guard let one = try await gitlab.get(Calls.resident(named: name)).first else { throw Failure.notFound }
            // the list keeps back what only the answer about one has
            return Slice([(try? await gitlab.get(Calls.resident(one.id))) ?? one])
        }
        guard let id = found.items.first?.id else { return }
        async let sums = try? session.gitlab.get(Calls.associations(id))
        await places.load(nil, session) { try await Slice($0.page(Calls.memberships(id), Int($1 ?? "1") ?? 1)) }
        self.sums = await sums
    }
}

private struct ResidentEditor: View {
    enum Way: Hashable { case letter, password }
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var resident: Resident?
    var done: (Resident) -> Void
    @State private var name: String
    @State private var username: String
    @State private var email: String
    @State private var way = Way.letter
    @State private var password = ""
    @State private var admin: Bool
    @State private var external: Bool
    @State private var groups: Bool
    @State private var limit: String
    @State private var note: String

    init(resident r: Resident?, done: @escaping (Resident) -> Void) {
        resident = r
        self.done = done
        _name = State(initialValue: r?.name ?? "")
        _username = State(initialValue: r?.username ?? "")
        _email = State(initialValue: r?.email ?? "")
        _admin = State(initialValue: r?.isAdmin ?? false)
        _external = State(initialValue: r?.external ?? false)
        _groups = State(initialValue: r?.canCreateGroup ?? true)
        _limit = State(initialValue: r?.projectsLimit.map(String.init) ?? "")
        _note = State(initialValue: r?.note ?? "")
    }

    private var ready: Bool { !name.allSatisfy(\.isWhitespace) && !username.isEmpty && email.contains("@") && (resident != nil || way == .letter || password.count >= 8) && (limit.isEmpty || Int(limit) != nil) }

    var body: some View {
        EditSheet(resident == nil ? T.residentNew : T.commonEdit, confirm: resident == nil ? T.commonCreate : T.commonSave, ready: ready, save: save) {
            Section {
                TextField(T.setupName, text: $name).textContentType(.name)
                CodeField(T.residentUsername, "nora", text: $username)
                CodeField(T.residentEmail, "nora@example.org", text: $email).keyboardType(.emailAddress)
            }
            if resident == nil {
                Section {
                    Picker(T.residentPassword, selection: $way) { Text(T.residentByLetter).tag(Way.letter); Text(T.residentByHand).tag(Way.password) }
                    if way == .password { SecureField(T.residentPassword, text: $password).textContentType(.newPassword) }
                } footer: { Text(way == .letter ? T.residentByLetterText : T.residentByHandText) }
            }
            Section {
                // one's own rights aren't taken away here
                if resident?.id != session.me.id { Switch(T.rankAdmin, T.residentAdminText, $admin) }
                Switch(T.residentExternal, T.residentExternalText, $external)
                // an outsider makes neither, whatever is asked: so the server has it
                if !external {
                    Switch(T.residentMakesGroups, nil, $groups)
                    CodeField(T.residentLimit, "100000", text: $limit).keyboardType(.numberPad)
                }
            }
            Part(T.residentNote, footer: T.residentNoteText) { TextField(T.residentNote, text: $note, axis: .vertical).lineLimit(2...8) }
        }
    }

    private func save() async -> Bool {
        var fields: [String: JSON] = ["name": .string(name), "username": .string(username), "email": .string(email), "external": .bool(external), "note": .string(note)]
        if resident?.id != session.me.id { fields["admin"] = .bool(admin) }
        if !external { fields["can_create_group"] = .bool(groups); if let n = Int(limit) { fields["projects_limit"] = .int(n) } }
        if resident == nil { if way == .letter { fields["reset_password"] = true } else { fields["password"] = .string(password); fields["skip_confirmation"] = true } } else {
            // a new address waits for its owner to say yes to it, unless the administrator vouches for it
            if email != resident?.email { fields["skip_reconfirmation"] = true }
        }
        var made: Resident?
        guard await work.act(nil, { made = try await session.gitlab.get(resident.map { Calls.update(user: $0.id, fields) } ?? Calls.createUser(fields)) }), let made else { return false }
        session.changes += 1
        done(made)
        return true
    }
}
