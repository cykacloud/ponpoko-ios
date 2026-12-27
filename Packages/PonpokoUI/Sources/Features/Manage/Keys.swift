import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// What a token may be used for, in people's words and in the server's.
enum Scope {
    static func words(_ raw: String) -> String {
        switch raw {
        case "api": T.scopeApi
        case "read_api": T.scopeReadApi
        case "read_repository": T.scopeReadCode
        case "write_repository": T.scopeWriteCode
        case "read_registry": T.scopeReadImages
        case "write_registry": T.scopeWriteImages
        case "read_package_registry": T.scopeReadPackages
        case "write_package_registry": T.scopeWritePackages
        case "create_runner": T.scopeNewRunner
        case "manage_runner": T.scopeRunner
        case "ai_features": T.scopeDuo
        case "k8s_proxy": T.scopeCluster
        default: raw
        }
    }
}

private struct ScopeList: View {
    var all: [String]
    @Binding var chosen: Set<String>
    var body: some View {
        Part(T.tokenScopes) {
            ForEach(all, id: \.self) { s in
                Button { Haptics.tap(); if chosen.contains(s) { chosen.remove(s) } else { chosen.insert(s) } } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) { Text(Scope.words(s)); Text(s).font(Mono.caption).foregroundStyle(.secondary) }
                        Spacer(minLength: 0)
                        Tick(chosen.contains(s))
                    }
                    .contentShape(.rect)
                }
                .foregroundStyle(.primary).accessibilityElement(children: .combine).accessibilityAddTraits(chosen.contains(s) ? .isSelected : [])
            }
        }
    }
}

private func ends(_ day: String?) -> String { day.map { T.tokenUntil(day: Day.words($0)) } ?? T.tokenForever }

// MARK: deploy keys

struct DeployKeysScreen: View {
    var project: ProjectID
    var body: some View {
        Things(title: T.keysTitle, icon: .key, empty: T.keysEmpty, about: T.keysAbout, adds: T.keyNew,
               removal: .init(ask: { T.keyDeleteAsk(name: $0.title) }) { Calls.delete(project, deployKey: $0.id) },
               ask: { try await $0.all(Calls.deployKeys(project)) }) { k in
            VStack(alignment: .leading, spacing: 4) {
                Text(k.title).lineLimit(2)
                Text(k.fingerprintSha256 ?? k.fingerprint ?? "").font(Mono.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Mark(k.canPush == true ? T.keyPushes : T.keyReads, k.canPush == true ? .pencil : .eye, k.canPush == true ? Theme.warn : .gray)
            }
            .accessibilityElement(children: .combine)
        } sheet: { KeyEditor(project: project, key: $0) }
    }
}

private struct KeyEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var key: DeployKey?
    @State private var title: String
    @State private var word = ""
    @State private var pushes: Bool
    init(project: ProjectID, key: DeployKey?) { self.project = project; self.key = key; _title = State(initialValue: key?.title ?? ""); _pushes = State(initialValue: key?.canPush ?? false) }

    var body: some View {
        EditSheet(key == nil ? T.keyNew : T.commonEdit, confirm: key == nil ? T.commonCreate : T.commonSave, ready: !title.isEmpty && (key != nil || word.contains(" ")),
                  removal: key.map { k in .init(ask: T.keyDeleteAsk(name: k.title), nil, work, session) { Calls.delete(project, deployKey: k.id) } }, save: save) {
            Section {
                TextField(T.tokenName, text: $title)
                if key == nil { CodeField(T.keyWord, "ssh-ed25519 AAAA…", text: $word, lines: 3...8) }
            } footer: { if key == nil { Text(T.keyWordHint) } }
            Section { Switch(T.keyCanPush, T.keyCanPushText, $pushes) }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() async -> Bool {
        let ok = await work.act(nil) { _ = try await session.gitlab.get(key.map { Calls.update(project, deployKey: $0.id, title: title, canPush: pushes) } ?? Calls.createDeployKey(project, title: title, key: word.trimmingCharacters(in: .whitespacesAndNewlines), canPush: pushes)) }
        if ok { session.changes += 1 }
        return ok
    }
}

// MARK: deploy tokens

struct DeployTokensScreen: View {
    var space: Space
    var body: some View {
        Things(title: T.deployTokensTitle, icon: .ticket, empty: T.deployTokensEmpty, about: T.deployTokensAbout, adds: T.tokenNew, opens: false,
               removal: .init(ask: { T.tokenRevokeAsk(name: $0.name) }, text: T.tokenRevokeText, word: T.tokenRevoke) { Calls.delete(in: space, deployToken: $0.id) },
               ask: { try await $0.all(Calls.deployTokens(in: space)) }) { t in
            VStack(alignment: .leading, spacing: 4) {
                Text(t.name).lineLimit(2)
                if let name = t.username { Text(name).font(Mono.caption).foregroundStyle(.secondary) }
                Text((t.scopes ?? []).map(Scope.words).joined(separator: ", ")).font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                Meta(ends(t.expiresAt.map(Day.text)), .calendar)
            }
            .accessibilityElement(children: .combine)
        } sheet: { _ in DeployTokenEditor(space: space) }
    }
}

private struct DeployTokenEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    @State private var name = ""
    @State private var day: String?
    @State private var scopes: Set<String> = ["read_repository"]
    @State private var secret: Secret?

    var body: some View {
        EditSheet(T.tokenNew, confirm: T.commonCreate, ready: !name.isEmpty && !scopes.isEmpty, secret: secret, save: save) {
            Section { TextField(T.tokenName, text: $name); DayRow(T.tokenEnds, .calendar, .pink, none: T.tokenNever, day: $day) }
            ScopeList(all: DeployToken.scopes, chosen: $scopes)
        }
    }

    private func save() async -> Bool {
        var made: DeployToken?
        guard await work.act(nil, { made = try await session.gitlab.get(Calls.createDeployToken(in: space, name: name, scopes: DeployToken.scopes.filter(scopes.contains), until: day)) }), let made else { return false }
        session.changes += 1
        secret = Secret(.init(T.tokenLogin, made.username ?? ""), .init(T.tokenPassword, made.token ?? ""))
        return false
    }
}

// MARK: access tokens

struct AccessTokensScreen: View {
    var space: Space
    var body: some View {
        Things(title: T.accessTokensTitle, icon: .keyCard, empty: T.accessTokensEmpty, about: space.isGroup ? T.accessTokensAboutGroup : T.accessTokensAbout, adds: T.tokenNew,
               removal: .init(ask: { T.tokenRevokeAsk(name: $0.name) }, text: T.tokenRevokeText, word: T.tokenRevoke) { Calls.delete(in: space, accessToken: $0.id) },
               ask: { try await $0.all(Calls.accessTokens(in: space)) }) { t in
            VStack(alignment: .leading, spacing: 4) {
                HStack { Text(t.name).lineLimit(2); Spacer(minLength: 8); if let level = t.accessLevel { Text(Rank.words(level)).font(.subheadline).foregroundStyle(.secondary) } }
                Text((t.scopes ?? []).joined(separator: ", ")).font(Mono.caption).foregroundStyle(.secondary).lineLimit(2)
                Flow(spacing: 10) {
                    if let day = t.expiresAt, let left = Day.left(day), left < 14 { Mark(ends(day), .calendar, Theme.warn) } else { Meta(ends(t.expiresAt), .calendar) }
                    Meta(t.lastUsedAt.map { T.tokenUsed(time: Ago.words($0)) } ?? T.tokenUnused, .clock)
                }
            }
            .accessibilityElement(children: .combine)
        } sheet: { t in if let t { TokenRenewal(space: space, token: t) } else { AccessTokenEditor(space: space) } }
    }
}

/// Every token has an end: a year at most.
private func far(_ days: Int) -> String { Day.text(Calendar.current.date(byAdding: .day, value: days, to: .now) ?? .now) }

private struct AccessTokenEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    @State private var name = ""
    @State private var level = 30
    @State private var day: String? = far(30)
    @State private var scopes: Set<String> = ["read_api"]
    @State private var secret: Secret?

    var body: some View {
        EditSheet(T.tokenNew, confirm: T.commonCreate, ready: !name.isEmpty && !scopes.isEmpty && day != nil, secret: secret, save: save) {
            Section {
                TextField(T.tokenName, text: $name)
                LevelPicker(T.memberRank, $level, of: Access.given(on: session.server, by: 50))
                DayRow(T.tokenEnds, .calendar, .pink, none: T.mrChoose, day: $day)
            } footer: { Text(T.tokenEndsText) }
            ScopeList(all: AccessToken.scopes, chosen: $scopes)
        }
    }

    private func save() async -> Bool {
        var made: AccessToken?
        guard let day, await work.act(nil, { made = try await session.gitlab.get(Calls.createAccessToken(in: space, name: name, level, scopes: AccessToken.scopes.filter(scopes.contains), until: day)) }), let made else { return false }
        session.changes += 1
        secret = Secret(.init(T.tokenWord, made.token ?? ""))
        return false
    }
}

/// A token can't be changed, only given a new word with a new end.
private struct TokenRenewal: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    var token: AccessToken
    @State private var day: String? = far(30)
    @State private var secret: Secret?

    var body: some View {
        EditSheet(token.name, confirm: T.tokenRenew, ready: day != nil, secret: secret,
                  removal: .init(T.tokenRevoke, ask: T.tokenRevokeAsk(name: token.name), T.tokenRevokeText, work, session) { Calls.delete(in: space, accessToken: token.id) }, save: save) {
            Section {
                if let level = token.accessLevel { ValueRow(T.memberRank, Rank.words(level)) }
                if let day = token.expiresAt { ValueRow(T.tokenEnds, Day.words(day)) }
                if let date = token.createdAt { ValueRow(T.tokenMade, Ago.words(date)) }
                VStack(alignment: .leading, spacing: 4) { Text(T.tokenScopes); ForEach(token.scopes ?? [], id: \.self) { Text(Scope.words($0)).font(.subheadline).foregroundStyle(.secondary) } }
            }
            Section { DayRow(T.tokenNewEnd, .calendar, .pink, none: T.mrChoose, day: $day) } header: { Text(T.tokenRenew) } footer: { Text(T.tokenRenewText) }
        }
    }

    private func save() async -> Bool {
        var made: AccessToken?
        guard let day, await work.act(nil, { made = try await session.gitlab.get(Calls.rotate(in: space, accessToken: token.id, until: day)) }), let made else { return false }
        session.changes += 1
        secret = Secret(.init(T.tokenWord, made.token ?? ""))
        return false
    }
}
