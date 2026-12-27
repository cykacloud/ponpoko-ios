import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// Everybody with rights in a project or a group, and for those who may, the ways to let somebody in.
public struct MembersScreen: View {
    private enum Sheet: Identifiable {
        case add, invite, share, change(Member)
        var id: String { switch self { case .add: "add"; case .invite: "invite"; case .share: "share"; case let .change(m): "change \(m.id)" } }
    }
    private enum Asks: Hashable { case leave, member(Member), invitation(Invited), group(SharedGroup) }
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(Router.self) private var router
    var space: Space
    @State private var pages = Pages<Member>()
    @State private var askers: [Asker] = []
    @State private var invitations: [Invited] = []
    @State private var groups: [SharedGroup] = []
    @State private var level = 0
    @State private var search = ""
    @State private var asked = ""
    @State private var sheet: Sheet?
    @State private var asks: Asks?

    public init(_ space: Space) { self.space = space }
    private struct Key: Hashable { var asked: String; var changes: Int }

    /// People of a project are let in by its maintainers, of a group by its owners.
    private var rules: Bool { session.canWrite && level >= (space.isGroup ? 50 : 40) }

    public var body: some View {
        Grouped {
            if asked.isEmpty, rules, !askers.isEmpty { Part(T.membersAsk) { ForEach(askers) { asker($0) } } }
            Section {
                OldNote(from: pages.from, failure: pages.failure)
                ForEach(pages.items) { row($0) }
                ListEnd(pages, retry: load) { Blank(.users, asked.isEmpty ? T.membersEmpty : T.searchNothing) }
            }
            if asked.isEmpty, !groups.isEmpty { Part(T.membersGroups) { ForEach(groups) { group($0) } } }
            if asked.isEmpty, rules, !invitations.isEmpty { Part(T.membersInvited) { ForEach(invitations) { invitation($0) } } }
        }
        .refreshable { await load() }
        .looks(for: $search, prompt: T.membersSearch, $asked)
        .screen(T.membersTitle)
        .toolbar {
            if rules {
                ToolbarItem {
                    Menu {
                        Button { sheet = .add } label: { Label(T.memberAdd, .personPlus) }
                        Button { sheet = .invite } label: { Label(T.memberInvite, .at) }
                        Button { sheet = .share } label: { Label(T.memberShare, .usersGroup) }
                    } label: { Image(icon: .plus) }
                        .accessibilityLabel(T.memberAdd)
                }
            }
            if session.canWrite, pages.items.contains(where: { $0.id == session.me.id && $0.source == nil }) {
                ToolbarItem { Menu { Button(role: .destructive) { asks = .leave } label: { Label(space.isGroup ? T.memberLeaveGroup : T.memberLeaveProject, .logout) } } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) }
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .add: MemberEditor(space: space, member: nil, level: level)
            case let .change(m): MemberEditor(space: space, member: m, level: level)
            case .invite: InviteEditor(space: space, level: level)
            case .share: ShareEditor(space: space, level: level)
            }
        }
        .confirmationDialog(question, isPresented: Binding { asks != nil } set: { if !$0 { asks = nil } }, titleVisibility: .visible, presenting: asks) { asks in
            Button(asks == .leave ? T.memberLeave : T.memberRemove, role: .destructive) { Task { await go(asks) } }
        }
        .task(id: Key(asked: asked, changes: session.changes)) { await load() }
    }

    private var question: String {
        switch asks {
        case .leave: T.memberLeaveAsk
        case let .member(m): T.memberRemoveAsk(name: m.user.name)
        case let .invitation(i): T.memberUninviteAsk(name: i.inviteEmail)
        case let .group(g): T.memberUnshareAsk(name: g.groupName)
        case nil: ""
        }
    }

    // MARK: rows

    private func row(_ m: Member) -> some View {
        let changes = rules && m.source == nil && m.id != session.me.id && m.level <= max(level, 40)
        // the person's page is one tap away for those who can't change anything, and in the menu for those who can
        return Button { if changes { sheet = .change(m) } else { router.open(.user(m.user.username)) } } label: {
            NamedRow(m.user.name, ["@" + m.user.username, m.source.map { T.memberFrom(group: $0) }].compactMap(\.self).joined(separator: " · ")) { Avatar(m.user, size: 40) } trail: {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(Rank.words(m.level)).font(.subheadline).foregroundStyle(.secondary)
                    if let day = m.expires { Text(T.dayUntil(day: Day.words(day))).font(.footnote).foregroundStyle(Theme.warn) }
                }
                .lineLimit(1).layoutPriority(1)
            }
        }
        .foregroundStyle(.primary).accessibilityElement(children: .combine)
        .contextMenu {
            Button { router.open(.user(m.user.username)) } label: { Label(T.profilePage, .user) }
            if changes { Button(role: .destructive) { asks = .member(m) } label: { Label(T.memberRemove, .trash) } }
        }
        .swipeActions { if changes { Button { asks = .member(m) } label: { Label(T.memberRemove, .trash) }.tint(Theme.bad) } }
    }

    private func asker(_ a: Asker) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            NamedRow(a.name, "@" + a.username) { Avatar(a.user, size: 40) } trail: { if let date = a.requestedAt { Text(Ago.words(date)).font(.subheadline).foregroundStyle(.secondary) } }
            HStack(spacing: 8) {
                Menu(T.memberLetIn) { ForEach(Access.given(on: session.server, by: level), id: \.self) { l in Button(Rank.words(l)) { Task { await change { try await $0.run(Calls.admit(in: space, a.id, l)) } } } } }.softButton()
                Button(T.memberRefuse) { Task { await change { try await $0.run(Calls.refuse(in: space, a.id)) } } }.softButton(bad: true)
            }
        }
        .buttonStyle(.borderless)
    }

    private func invitation(_ i: Invited) -> some View {
        NamedRow(i.inviteEmail, i.createdAt.map { Ago.words($0) } ?? "") { IconTile(.at, .orange, size: 40) } trail: { Text(Rank.words(i.accessLevel)).font(.subheadline).foregroundStyle(.secondary) }
            .accessibilityElement(children: .combine)
            .contextMenu { Button(role: .destructive) { asks = .invitation(i) } label: { Label(T.memberUninvite, .trash) } }
            .swipeActions { Button { asks = .invitation(i) } label: { Label(T.memberUninvite, .trash) }.tint(Theme.bad) }
    }

    private func group(_ g: SharedGroup) -> some View {
        NavigationLink(value: Place.group(g.groupFullPath ?? g.groupName)) {
            NamedRow(g.groupName, g.groupFullPath ?? "") { Avatar(g.groupName, nil, size: 40, square: true) } trail: { Text(Rank.words(g.groupAccessLevel)).font(.subheadline).foregroundStyle(.secondary) }
        }
        .accessibilityElement(children: .combine)
        .contextMenu { if rules { Button(role: .destructive) { asks = .group(g) } label: { Label(T.memberUnshare, .trash) } } }
        .swipeActions { if rules { Button { asks = .group(g) } label: { Label(T.memberUnshare, .trash) }.tint(Theme.bad) } }
    }

    // MARK: work

    private func load() async {
        let (space, asked) = (space, asked)
        await pages.load(asked.isEmpty ? "members \(space.key)" : nil, session) { [session] gitlab, after in
            let path = if let project = space.project { try await session.path(of: project) } else { space.raw }
            return try await gitlab.members(in: space, path: path, search: asked, after: after)
        }
        guard asked.isEmpty else { return }
        let gitlab = session.gitlab
        let path: String? = if let project = space.project { try? await session.path(of: project) } else { space.raw }
        if let path { level = (try? await gitlab.level(in: space, path: path)) ?? 0 }
        // the groups come with the project itself
        if let id = space.project { groups = (try? await gitlab.get(Calls.project(id)).sharedWithGroups) ?? [] } else { groups = (try? await gitlab.get(Endpoint<GitLabAPI.Group>(.get, ["groups", space.raw], query: ["with_projects": "false"])).sharedWithGroups) ?? [] }
        guard rules else { return }
        async let asking = try? gitlab.all(Calls.askers(in: space))
        async let invited = try? gitlab.all(Calls.invitations(in: space))
        (askers, invitations) = await (asking ?? [], invited ?? [])
    }

    private func change(_ what: @escaping (GitLab) async throws -> Void) async { if await work.act(nil, { try await what(session.gitlab) }) { session.changes += 1 } }
    private func go(_ asks: Asks) async {
        switch asks {
        case let .member(m): await change { try await $0.run(Calls.remove(in: space, member: m.id)) }
        case let .invitation(i): await change { try await $0.run(Calls.remove(in: space, invitation: i.inviteEmail)) }
        case let .group(g): await change { try await $0.run(Calls.unshare(space, with: g.groupId)) }
        case .leave:
            guard await work.act(T.memberLeft, { try await session.gitlab.run(Calls.remove(in: space, member: session.me.id)) }) else { return }
            dismiss()
            session.changes += 1
        }
    }
}

private struct MemberEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    var member: Member?
    /// The rights of the one who gives.
    var level: Int
    @State private var person: User?
    @State private var given: Int
    @State private var day: String?
    @State private var picking = false

    init(space: Space, member: Member?, level: Int) {
        self.space = space
        self.member = member
        self.level = level
        _person = State(initialValue: member?.user)
        _given = State(initialValue: member?.level ?? 30)
        _day = State(initialValue: member?.expires)
    }

    var body: some View {
        EditSheet(member == nil ? T.memberAdd : T.commonEdit, confirm: member == nil ? T.memberAdd : T.commonSave, ready: person != nil,
                  removal: member.map { m in .init(T.memberRemove, ask: T.memberRemoveAsk(name: m.user.name), nil, work, session) { Calls.remove(in: space, member: m.id) } }, save: save) {
            Section {
                if let person {
                    if member == nil { Button { picking = true } label: { who(person) }.foregroundStyle(.primary) } else { who(person) }
                } else { Button { picking = true } label: { TileLabel(T.memberWho, .userFilled, .green, value: T.mrChoose).contentShape(.rect) }.foregroundStyle(.primary) }
            }
            Section { LevelPicker(T.memberRank, $given, of: Access.given(on: session.server, by: level)); DayRow(T.memberUntil, .calendar, .pink, none: T.tokenNever, day: $day) } footer: { Text(T.memberRankText) }
        }
        .presentationDetents([.medium, .large])
        .sheet(isPresented: $picking) { StrangerPicker { person = $0 } }
        .onAppear { if member == nil, person == nil { picking = true } }
    }
    private func who(_ u: User) -> some View { NamedRow(u.name, "@" + u.username) { Avatar(u, size: 40) } }

    private func save() async -> Bool {
        guard let person else { return false }
        let ok = await work.act(nil) { try await session.gitlab.run(member == nil ? Calls.add(in: space, member: person.id, given, until: day) : Calls.update(in: space, member: person.id, given, until: day)) }
        if ok { session.changes += 1 }
        return ok
    }
}

/// Anybody on the instance.
private struct StrangerPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    var choose: (User) -> Void
    @State private var search = ""
    @State private var found: [User] = []
    @State private var asked = false
    var body: some View {
        NavigationStack {
            Grouped {
                ForEach(found) { u in Button { choose(u); dismiss() } label: { NamedRow(u.name, "@" + u.username) { Avatar(u, size: 36) } }.foregroundStyle(.primary) }
                if found.isEmpty { if search.isEmpty { Blank(.search, T.memberFind) } else if asked { Blank(.users, T.searchNothing) } }
            }
            .finds($search, T.memberFind)
            .screen(T.memberWho)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
        .task(id: search) {
            guard !search.isEmpty else { found = []; return }
            guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return }
            if let people = try? await session.gitlab.page(Calls.people(search), 1, size: 30).items { found = people; asked = true }
        }
    }
}

private struct InviteEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    var level: Int
    @State private var email = ""
    @State private var given = 30
    @State private var day: String?
    var body: some View {
        EditSheet(T.memberInvite, confirm: T.memberInviteSend, ready: email.wholeMatch(of: /\S+@\S+\.\S+/) != nil, save: save) {
            Section { TextField(T.memberEmail, text: $email).keyboardType(.emailAddress).textContentType(.emailAddress).autocorrectionDisabled().textInputAutocapitalization(.never) } footer: { Text(T.memberInviteText) }
            Section { LevelPicker(T.memberRank, $given, of: Access.given(on: session.server, by: level)); DayRow(T.memberUntil, .calendar, .pink, none: T.tokenNever, day: $day) }
        }
        .presentationDetents([.medium, .large])
    }
    private func save() async -> Bool {
        let ok = await work.act(nil) {
            // a refusal comes with an answer that says all is well but for its text
            let said = try await session.gitlab.get(Calls.invite(in: space, email, given, until: day))
            if said["status"]?.text == "error" {
                let why: String? = if case let .map(m)? = said["message"] { m.values.compactMap(\.text).first } else { said["message"]?.text }
                throw Failure.invalid(message: why ?? T.errorInvalid)
            }
        }
        if ok { session.changes += 1 }
        return ok
    }
}

private struct ShareEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    var level: Int
    @State private var group: GitLabAPI.Group?
    @State private var given = 30
    @State private var day: String?
    @State private var picking = false
    var body: some View {
        EditSheet(T.memberShare, confirm: T.memberShare, ready: group != nil, save: save) {
            Section { Button { picking = true } label: { TileLabel(T.questionsGroup, .usersGroup, .purple, value: group?.fullPath ?? T.mrChoose).contentShape(.rect) }.foregroundStyle(.primary) } footer: { Text(T.memberShareText) }
            Section { LevelPicker(T.memberRankMost, $given, of: Access.given(on: session.server, by: level)); DayRow(T.memberUntil, .calendar, .pink, none: T.tokenNever, day: $day) }
        }
        .presentationDetents([.medium, .large])
        .sheet(isPresented: $picking) { GroupPicker(chosen: group?.fullPath) { group = $0; return true } }
    }
    private func save() async -> Bool {
        guard let group else { return false }
        let ok = await work.act(nil) { try await session.gitlab.run(Calls.share(space, with: group.id, given, until: day)) }
        if ok { session.changes += 1 }
        return ok
    }
}
