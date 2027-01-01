import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// The same repository in other places: whether it is there as it is here, and if not, why.
struct MirrorsScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    @State private var source: RepoMirror?

    var body: some View {
        Things(title: T.mirrorsTitle, icon: .mirror, empty: T.mirrorsEmpty, about: T.mirrorsAbout, adds: T.mirrorNew,
               removal: .init(ask: { T.mirrorDeleteAsk(place: $0.place) }, text: T.mirrorDeleteText) { Calls.delete(project, mirror: $0.id) },
               ask: { gitlab in
                   // a paid tier takes a project from elsewhere as well
                   async let from = try? gitlab.get(Calls.source(project))
                   let all = try await gitlab.all(Calls.mirrors(project))
                   source = await from
                   return all
               }) { MirrorRow(mirror: $0, pulls: false) { mirror in sync(mirror) } } sheet: { MirrorEditor(project: project, mirror: $0) }
            .safeAreaInset(edge: .top, spacing: 0) {
                if let source, source.url != nil { MirrorRow(mirror: source, pulls: true) { _ in pull() }.padding(16).background(.background.secondary, in: .rect(cornerRadius: 26)).padding(.horizontal, 20).padding(.vertical, 8) }
            }
    }

    private func sync(_ mirror: RepoMirror) { Task { if await work.act(T.mirrorStarted, { try await session.gitlab.run(Calls.sync(project, mirror: mirror.id)) }) { session.changes += 1 } } }
    private func pull() { Task { if await work.act(T.mirrorStarted, { try await session.gitlab.run(Calls.pull(project)) }) { session.changes += 1 } } }
}

private struct MirrorRow: View {
    @Environment(Session.self) private var session
    var mirror: RepoMirror
    var pulls: Bool
    var now: (RepoMirror) -> Void

    var body: some View {
        let m = mirror, off = m.enabled == false
        HStack(alignment: .top, spacing: 12) {
            IconTile(.mirror, off ? .gray : m.hasFailed ? .red : m.isGoing ? .blue : .green)
            VStack(alignment: .leading, spacing: 4) {
                Text(pulls ? T.mirrorFrom(place: m.place) : m.place).lineLimit(2).truncationMode(.middle)
                Flow(spacing: 10) {
                    if off { Mark(T.mirrorOff, .playerPause, .gray) } else if m.isGoing { Mark(T.mirrorGoing, .progress, Theme.run) } else if m.hasFailed { Mark(T.mirrorFailed, .alertTriangle, Theme.bad) }
                    if let date = m.lastSuccessfulUpdateAt { Meta(T.mirrorUpdated(time: Ago.words(date)), .check) } else if !off { Meta(T.mirrorNever, .clock) }
                    if m.onlyProtectedBranches == true { Meta(T.mirrorOnlyProtected, .shieldCheck) }
                }
                if let error = m.lastError, !error.isEmpty { Text(error).font(Mono.footnote).foregroundStyle(Theme.bad.ink).lineLimit(6).textSelection(.enabled) }
                if session.canWrite, !off, !m.isGoing { Button { now(m) } label: { Label(T.mirrorNow, .refresh) }.softButton(.small).padding(.top, 4) }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

private struct MirrorEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var mirror: RepoMirror?
    @State private var url = ""
    @State private var user = ""
    @State private var secret = ""
    @State private var enabled: Bool
    @State private var only: Bool
    @State private var keeps: Bool

    init(project: ProjectID, mirror: RepoMirror?) {
        self.project = project
        self.mirror = mirror
        _enabled = State(initialValue: mirror?.enabled ?? true)
        _only = State(initialValue: mirror?.onlyProtectedBranches ?? false)
        _keeps = State(initialValue: mirror?.keepDivergentRefs ?? false)
    }

    /// The address with the name and the token in it: GitLab takes them so, and shows only the address afterwards.
    private var whole: String? {
        guard let address = url.asAddress, var c = URLComponents(string: address), c.scheme == "https" || c.scheme == "ssh" || c.scheme == "http" else { return nil }
        if !user.isEmpty { c.user = user }
        if !secret.isEmpty { c.password = secret }
        return c.string
    }

    var body: some View {
        EditSheet(mirror?.place ?? T.mirrorNew, confirm: mirror == nil ? T.commonCreate : T.commonSave, ready: mirror != nil || whole != nil,
                  removal: mirror.map { m in .init(ask: T.mirrorDeleteAsk(place: m.place), T.mirrorDeleteText, work, session) { Calls.delete(project, mirror: m.id) } }, save: save) {
            if mirror == nil {
                Section {
                    CodeField(T.commonAddress, "https://github.com/group/project.git", text: $url).keyboardType(.URL)
                    CodeField(T.mirrorUser, "git", text: $user)
                    SecureField(T.mirrorSecret, text: $secret).textContentType(.password)
                } footer: { Text(T.mirrorSecretText) }
            }
            Section {
                Switch(T.mirrorOn, nil, $enabled)
                Switch(T.mirrorOnlyProtected, T.mirrorOnlyText, $only)
                Switch(T.mirrorKeeps, T.mirrorKeepsText, $keeps)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() async -> Bool {
        var fields: [String: JSON] = ["enabled": .bool(enabled), "only_protected_branches": .bool(only), "keep_divergent_refs": .bool(keeps)]
        if mirror == nil, let whole { fields["url"] = .string(whole) }
        guard await work.act(nil, { _ = try await session.gitlab.get(mirror.map { Calls.update(project, mirror: $0.id, fields) } ?? Calls.addMirror(project, fields)) }) else { return false }
        session.changes += 1
        return true
    }
}
