import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

extension [ProtectedBranch.Step] {
    /// "Maintainers", "Maintainers, 2 more"
    var words: String { isEmpty ? T.rankNobody : map { $0.isNamed ? $0.accessLevelDescription ?? "" : $0.accessLevel.map(Rank.many) ?? $0.accessLevelDescription ?? "" }.joined(separator: ", ") }
    var level: Int { first { !$0.isNamed }?.accessLevel ?? 0 }
}

struct GuardedBranchesScreen: View {
    var project: ProjectID
    var body: some View {
        Things(title: T.guardBranches, icon: .shieldCheck, empty: T.guardBranchesEmpty, about: T.guardBranchesAbout, adds: T.guardNew,
               removal: .init(ask: { T.guardRemoveAsk(name: $0.name) }, text: T.guardRemoveText, word: T.guardRemove) { Calls.unprotect(project, branch: $0.name) },
               can: { $0.inherited != true }, ask: { try await $0.all(Calls.protectedBranches(project)) }) { b in
            VStack(alignment: .leading, spacing: 4) {
                HStack { Text(b.name).font(Mono.body.weight(.medium)).lineLimit(1); Spacer(minLength: 8); if b.inherited == true { Pill(T.guardInherited) } }
                Text(T.guardMerge(who: (b.mergeAccessLevels ?? []).words)).font(.subheadline).foregroundStyle(.secondary)
                Text(T.guardPush(who: (b.pushAccessLevels ?? []).words)).font(.subheadline).foregroundStyle(.secondary)
                if b.allowForcePush == true { Mark(T.guardForce, .alertTriangle, Theme.warn) }
            }
            .accessibilityElement(children: .combine)
        } sheet: { BranchGuard(project: project, guarded: $0) }
    }
}

private struct BranchGuard: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var guarded: ProtectedBranch?
    @State private var name: String
    @State private var push: Int
    @State private var merge: Int
    @State private var force: Bool
    @State private var picking = false

    init(project: ProjectID, guarded: ProtectedBranch?) {
        self.project = project
        self.guarded = guarded
        _name = State(initialValue: guarded?.name ?? "")
        _push = State(initialValue: guarded?.pushAccessLevels?.level ?? 40)
        _merge = State(initialValue: guarded?.mergeAccessLevels?.level ?? 40)
        _force = State(initialValue: guarded?.allowForcePush ?? false)
    }

    var body: some View {
        EditSheet(guarded == nil ? T.guardNew : name, confirm: guarded == nil ? T.guardAdd : T.commonSave, ready: !name.isEmpty,
                  removal: guarded.map { b in .init(T.guardRemove, ask: T.guardRemoveAsk(name: b.name), T.guardRemoveText, work, session) { Calls.unprotect(project, branch: b.name) } }, save: save) {
            if guarded == nil {
                Section {
                    CodeField(T.pipelineBranch, "release/*", text: $name)
                    Button { picking = true } label: { Label(T.guardPick, .gitBranch) }
                } footer: { Text(T.guardMask) }
            }
            Section {
                LevelPicker(T.guardWhoMerges, $merge, of: [0, 30, 40], words: Rank.many)
                LevelPicker(T.guardWhoPushes, $push, of: [0, 30, 40], words: Rank.many)
                Switch(T.guardForce, T.guardForceText, $force)
            }
        }
        .presentationDetents([.medium, .large])
        .sheet(isPresented: $picking) { BranchPicker(project: project, chosen: name) { name = $0 } }
    }

    private func save() async -> Bool {
        let ok = await work.act(nil) {
            if let b = guarded {
                // only what was changed goes: the steps of named people stay as they are
                _ = try await session.gitlab.get(Calls.update(project, branch: b, push: push == b.pushAccessLevels?.level ?? 0 ? nil : push, merge: merge == b.mergeAccessLevels?.level ?? 0 ? nil : merge, force: force == b.allowForcePush ? nil : force))
            } else { _ = try await session.gitlab.get(Calls.protect(project, branch: name, push: push, merge: merge, force: force)) }
        }
        if ok { session.changes += 1 }
        return ok
    }
}

struct GuardedTagsScreen: View {
    var project: ProjectID
    var body: some View {
        Things(title: T.guardTags, icon: .tag, empty: T.guardTagsEmpty, about: T.guardTagsAbout, adds: T.guardNewTag,
               removal: .init(ask: { T.guardRemoveAsk(name: $0.name) }, text: T.guardRemoveText, word: T.guardRemove) { Calls.unprotect(project, tag: $0.name) },
               ask: { try await $0.all(Calls.protectedTags(project)) }) { t in
            VStack(alignment: .leading, spacing: 4) {
                Text(t.name).font(Mono.body.weight(.medium)).lineLimit(1)
                Text(T.guardMakes(who: (t.createAccessLevels ?? []).words)).font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        } sheet: { TagGuard(project: project, guarded: $0) }
    }
}

private struct TagGuard: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var guarded: ProtectedTag?
    @State private var name: String
    @State private var level: Int

    init(project: ProjectID, guarded: ProtectedTag?) {
        self.project = project
        self.guarded = guarded
        _name = State(initialValue: guarded?.name ?? "")
        _level = State(initialValue: guarded?.createAccessLevels?.level ?? 40)
    }

    var body: some View {
        EditSheet(guarded == nil ? T.guardNewTag : name, confirm: guarded == nil ? T.guardAdd : T.commonSave, ready: !name.isEmpty,
                  removal: guarded.map { t in .init(T.guardRemove, ask: T.guardRemoveAsk(name: t.name), T.guardRemoveText, work, session) { Calls.unprotect(project, tag: t.name) } }, save: save) {
            if guarded == nil { Section { CodeField(T.releaseTag, "v*", text: $name) } footer: { Text(T.guardMask) } }
            Section { LevelPicker(T.guardWhoMakes, $level, of: [0, 30, 40], words: Rank.many) }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() async -> Bool {
        if let guarded, level == guarded.createAccessLevels?.level { return true }
        let ok = await work.act(nil) {
            // a tag's protection can't be changed, only made anew
            if let guarded { try await session.gitlab.run(Calls.unprotect(project, tag: guarded.name)) }
            _ = try await session.gitlab.get(Calls.protect(project, tag: name, create: level))
        }
        if ok { session.changes += 1 }
        return ok
    }
}
