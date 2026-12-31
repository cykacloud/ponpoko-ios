import Design
import GitLabAPI
import Kit
import Signs
import SwiftUI
import Texts

/// The person's own keys and addresses.
public struct OwnScreen: View {
    var part: OwnPart
    public init(_ part: OwnPart) { self.part = part }
    public var body: some View { switch part { case .keys: OwnKeys(); case .gpg: OwnGPG(); case .emails: OwnMails() } }
}

private struct OwnKeys: View {
    var body: some View {
        Things(title: T.accountKeys, icon: .key, empty: T.ownKeysEmpty, about: T.ownKeysAbout, adds: T.ownKeyNew, opens: false,
               removal: .init(ask: { T.ownKeyDelete(name: $0.title) }, text: T.ownKeyDeleteText) { Calls.delete(key: $0.id) },
               ask: { try await $0.all(Calls.ownKeys) }) { k in
            VStack(alignment: .leading, spacing: 4) {
                HStack { Text(k.title).lineLimit(2); Spacer(minLength: 8); Text(k.sort).font(.footnote).foregroundStyle(.secondary) }
                if let print = k.fingerprint { Text(print).font(Mono.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).textSelection(.enabled) }
                Flow(spacing: 10) {
                    if k.use != .both { Meta(k.use.words, k.use == .auth ? .key : .pencil) }
                    if let end = k.expiresAt { let day = Day.text(end), left = Day.left(day) ?? 0; if left < 0 { Mark(T.ownKeyDead, .calendar, Theme.bad) } else if left < 14 { Mark(T.tokenUntil(day: Day.words(day)), .calendar, Theme.warn) } else { Meta(T.tokenUntil(day: Day.words(day)), .calendar) } }
                    Meta(k.lastUsedAt.map { T.tokenUsed(time: Ago.words($0)) } ?? T.tokenUnused, .clock)
                }
            }
            .accessibilityElement(children: .combine)
        } sheet: { _ in OwnKeyEditor() }
    }
}

private extension SSHKey.Use {
    var words: String { switch self { case .both: T.ownUseBoth; case .auth: T.ownUseAuth; case .signing: T.ownUseSigning } }
}

private struct OwnKeyEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var title = ""
    @State private var key = ""
    @State private var use = SSHKey.Use.both
    @State private var day: String?

    var body: some View {
        EditSheet(T.ownKeyNew, confirm: T.ownAdd, ready: SSHKey.isPublic(key) && !name.isEmpty, save: save) {
            Section {
                CodeField(T.ownKey, "ssh-ed25519 AAAA…", text: $key, lines: 3...8)
                PasteRow { key = $0 }
            } footer: { KeyNote(key, hint: T.ownKeyHint, fine: SSHKey.isPublic(key), print: SSHKey.fingerprint(key)) }
            Section {
                TextField(T.tokenName, text: $title, prompt: SSHKey.comment(key).map(Text.init(verbatim:)))
                Picker(T.ownUse, selection: $use) { ForEach(SSHKey.Use.allCases, id: \.self) { Text($0.words).tag($0) } }
                DayRow(T.tokenEnds, .calendar, .pink, none: T.tokenNever, day: $day)
            }
        }
    }

    /// Without a name of its own a key is called by what stands after it.
    private var name: String { let own = title.trimmingCharacters(in: .whitespaces); return own.isEmpty ? SSHKey.comment(key) ?? "" : own }

    private func save() async -> Bool {
        let line = key.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        let ok = await work.act(nil) { _ = try await session.gitlab.get(Calls.addKey(name, line, for: use, until: day)) }
        if ok { session.changes += 1 }
        return ok
    }
}

/// What is wrong with a key that was typed in, or its fingerprint when it is right.
private struct KeyNote: View {
    var key: String
    var hint: String
    var fine: Bool
    var print: String?
    init(_ key: String, hint: String, fine: Bool, print: String?) { self.key = key; self.hint = hint; self.fine = fine; self.print = print }
    var body: some View {
        if key.contains("PRIVATE KEY") { Label(T.ownKeyPrivate, .alertTriangle).foregroundStyle(Theme.bad) } else if fine { Text(print ?? "").font(Mono.caption).textSelection(.enabled) } else if key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { Text(hint) } else { Label(T.ownKeyWrong, .alertTriangle).foregroundStyle(Theme.warn.ink) }
    }
}

/// The system's own button: it asks for no leave to read what was copied.
private struct PasteRow: View {
    var paste: (String) -> Void
    var body: some View { PasteButton(payloadType: String.self) { words in if let word = words.first { Task { @MainActor in paste(word.trimmingCharacters(in: .whitespacesAndNewlines)) } } }.buttonBorderShape(.capsule).labelStyle(.titleAndIcon) }
}

private struct OwnGPG: View {
    var body: some View {
        Things(title: T.ownGpg, icon: .shieldLock, empty: T.ownGpgEmpty, about: T.ownGpgAbout, adds: T.ownGpgNew, opens: false,
               removal: .init(ask: { T.ownKeyDelete(name: $0.name) }, text: T.ownGpgDeleteText) { Calls.delete(gpg: $0.id) },
               ask: { try await $0.all(Calls.ownGPG) }) { k in
            VStack(alignment: .leading, spacing: 4) {
                Text(k.name).lineLimit(3)
                if let print = k.inside?.fingerprint { Text(print).font(Mono.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).textSelection(.enabled) }
                if let made = k.createdAt { Meta(Ago.words(made), .calendar) }
            }
            .accessibilityElement(children: .combine)
        } sheet: { _ in OwnGPGEditor() }
    }
}

private extension GPGKey { var name: String { inside.flatMap { $0.people.first ?? String($0.fingerprint.suffix(16)) } ?? "GPG \(id)" } }

private struct OwnGPGEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var key = ""
    var body: some View {
        EditSheet(T.ownGpgNew, confirm: T.ownAdd, ready: GPGKey.isPublic(key), save: save) {
            Section {
                CodeField(T.ownKey, "-----BEGIN PGP PUBLIC KEY BLOCK-----", text: $key, lines: 5...14)
                PasteRow { key = $0 }
            } footer: { KeyNote(key, hint: T.ownGpgHint, fine: GPGKey.isPublic(key), print: GPGKey.read(key).map { ([$0.fingerprint] + $0.people).joined(separator: "\n") }) }
        }
    }
    private func save() async -> Bool {
        let ok = await work.act(nil) { _ = try await session.gitlab.get(Calls.addGPG(key)) }
        if ok { session.changes += 1 }
        return ok
    }
}

/// An address in the list: the main one is no number among the others, it belongs to the person.
private nonisolated struct Address: Codable, Hashable, Identifiable, Sendable {
    var id: Int
    var email: String
    var waits = false
    var main = false
    var shown = false
    var commits = false
}

private struct OwnMails: View {
    var body: some View {
        Things(title: T.accountEmails, icon: .at, empty: "", about: T.ownMailAbout, adds: T.ownMailNew, opens: false,
               removal: .init(ask: { T.ownMailDelete(name: $0.email) }, text: T.ownMailDeleteText) { Calls.delete(mail: $0.id) },
               can: { !$0.main }, ask: { gitlab in
            async let own = gitlab.get(Calls.ownMail)
            async let more = gitlab.all(Calls.mails)
            let (me, others) = try await (own, more)
            func made(_ id: Int, _ email: String, waits: Bool = false, main: Bool = false) -> Address { Address(id: id, email: email, waits: waits, main: main, shown: me.publicEmail == email, commits: me.commitEmail == email) }
            return (me.email.map { [made(0, $0, main: true)] } ?? []) + others.filter { $0.email != me.email }.map { made($0.id, $0.email, waits: $0.confirmedAt == nil) }
        }) { (a: Address) in
            VStack(alignment: .leading, spacing: 4) {
                Text(a.email).lineLimit(2).textSelection(.enabled).privacySensitive()
                if a.main || a.shown || a.commits || a.waits {
                    Flow(spacing: 6) {
                        if a.main { Mark(T.ownMailMain, .star, Theme.accent) }
                        if a.commits { Mark(T.ownMailCommit, .gitCommit, .gray) }
                        if a.shown { Mark(T.ownMailPublic, .eye, .gray) }
                        if a.waits { Mark(T.ownMailWaits, .hourglass, Theme.warn) }
                    }
                }
            }
            .accessibilityElement(children: .combine)
        } sheet: { _ in MailEditor() }
    }
}

private struct MailEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var email = ""
    var body: some View {
        EditSheet(T.ownMailNew, confirm: T.ownAdd, ready: email.contains(/^\S+@\S+\.\S+$/), save: save) {
            Section { TextField(T.ownMailField, text: $email).keyboardType(.emailAddress).textContentType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled() } footer: { Text(T.ownMailAbout) }
        }
        .presentationDetents([.medium])
    }
    private func save() async -> Bool {
        let ok = await work.act(T.ownMailSent) { _ = try await session.gitlab.get(Calls.add(mail: email)) }
        if ok { session.changes += 1 }
        return ok
    }
}
