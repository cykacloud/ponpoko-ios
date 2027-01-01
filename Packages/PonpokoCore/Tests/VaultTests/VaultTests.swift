import Demo
import Foundation
import GitLabAPI
import Testing
import Vault

private func folder() -> URL { FileManager.default.temporaryDirectory.appending(path: "ponpoko-" + UUID().uuidString) }
private func user(_ id: Int) throws -> User { try GitLab.read(User.self, from: Data(#"{"id":\#(id),"username":"mira","name":"Mira"}"#.utf8)) }

@Test func cacheKeepsReplacesAndForgets() async throws {
    let cache = try #require(Cache(file: folder().appending(path: "kept.sqlite")))
    let a = UUID(), b = UUID()
    await cache.keep(Data("one".utf8), as: "todos", of: a)
    await cache.keep(Data("two".utf8), as: "todos", of: a)
    await cache.keep(Data("other".utf8), as: "todos", of: b)
    #expect(await cache.find("todos", of: a)?.data == Data("two".utf8))
    await cache.forget(a)
    #expect(await cache.find("todos", of: a) == nil)
    #expect(await cache.find("todos", of: b)?.data == Data("other".utf8))
}

@Test func cacheTrimsTheOldestFirst() async throws {
    let cache = try #require(Cache(file: folder().appending(path: "kept.sqlite")))
    let id = UUID()
    for n in 0..<300 { await cache.keep(Data(count: 1000), as: "k\(n)", of: id, at: Date(timeIntervalSince1970: Double(n))) }
    await cache.trim(to: 150_000)
    #expect(await cache.find("k0", of: id) == nil)
    #expect(await cache.find("k299", of: id) != nil)
}

@Test func signingInAgainRenewsTheSameAccount() throws {
    var book = AccountBook()
    let server = Server(version: "19.7.0-ee", enterprise: true)
    let first = book.add(Account(instance: .gitlabCom, user: try user(1), server: server))
    let other = book.add(Account(instance: try Instance(typed: "git.example.com"), user: try user(1), server: server))
    let again = book.add(Account(instance: .gitlabCom, user: try user(1), server: server))
    #expect(book.accounts.count == 2)
    #expect(again.id == first.id)
    #expect(other.tint != first.tint)
    book.remove(again.id)
    #expect(book.open?.id == other.id)
}

@Test func preferencesSurviveOldAndNewerFiles() throws {
    let text = #"{"look":"dark","tabs":["inbox","something-new","inbox","projects"],"codeSize":400,"unknown":1}"#
    let p = try JSONDecoder().decode(Preferences.self, from: Data(text.utf8))
    #expect(p.look == .dark)
    #expect(p.tabs == [.place(.inbox), .place(.projects)])
    #expect(p.codeSize == 24)
    #expect(p.cards == Preferences().cards)
}

/// A filter in a tab is kept with the sections, and an app that doesn't know such tabs reads the rest.
@Test func aFilterStandsInATab() throws {
    var p = Preferences()
    let id = UUID()
    p.tabs = [.place(.home), .filter(id)]
    let data = try JSONEncoder().encode(p)
    #expect(try JSONDecoder().decode(Preferences.self, from: data).tabs == p.tabs)
    #expect(String(decoding: data, as: UTF8.self).contains("\"filter \(id.uuidString)\""))
}

@Test func shelfWritesAndReads() throws {
    let shelf = Shelf<Preferences>("preferences", in: folder())
    #expect(shelf.read() == nil)
    var p = Preferences()
    p.accent = "violet"
    try shelf.write(p)
    #expect(shelf.read() == p)
}

    /// A theme as VS Code keeps it: with comments, spare commas, shades that shine through.
    @Test func themes() throws {
        let file = ##"""
        {
            // a comment
            "name": "Night \"Owl\"", "type": "dark",
            "colors": { "editor.background": "#011627", "editor.foreground": "#d6deeb", "editorLineNumber.foreground": "#ffffff80", /* spare */ "focusBorder": null, },
            "tokenColors": [
                { "settings": { "foreground": "#ffffff" } },
                { "scope": "comment, punctuation.definition.comment", "settings": { "foreground": "#637777", "fontStyle": "italic" } },
                { "scope": ["string"], "settings": { "foreground": "#ecc48d" } },
                { "scope": "keyword", "settings": { "foreground": "#c792ea" } },
                { "scope": "keyword.control", "settings": { "foreground": "#abc" } },
                { "scope": "source.css keyword.control.flow", "settings": { "foreground": "#000000" } },
                { "scope": "entity.name.function", "settings": { "foreground": "#82AAFF" } },
                { "scope": "entity.name.type.class", "settings": { "fontStyle": "bold" } },
            ],
        }
        """##
        let theme = try OwnTheme(vscode: Data(file.utf8), name: "x")
        #expect(theme.name == "Night \"Owl\"" && theme.dark)
        #expect(theme.paper == 0x011627 && theme.ink == 0xD6DEEB)
        #expect(theme.comment == 0x637777 && theme.string == 0xECC48D && theme.word == 0xAABBCC && theme.function == 0x82AAFF)
        #expect(theme.dim == 0x808B93)
        // a scope nobody has coloured is plain text
        #expect(theme.type == theme.ink && theme.number == theme.ink)
        #expect(throws: OwnTheme.Trouble.self) { try OwnTheme(vscode: Data("{\"a\": 1}".utf8), name: "x") }
    }

    /// Settings from a file of another device don't take the lock off.
    @Test func bringsSettings() throws {
        var mine = Preferences(), theirs = Preferences()
        mine.locked = true
        theirs.splits = true
        theirs.squash = .always
        theirs.accent = "pink"
        let file = try JSONEncoder().encode(theirs)
        let new = mine.brought(from: try JSONDecoder().decode(Preferences.self, from: file))
        #expect(new.locked && new.splits && new.squash == .always && new.accent == "pink")
    }

@Test func aReviewWaitsForAConnection() throws {
    let shelf = Shelf<[Letter]>("post", in: folder())
    let refs = try GitLab.read(DiffRefs.self, from: Data(#"{"base_sha":"a","start_sha":"b","head_sha":"c"}"#.utf8))
    let place = Position(refs: refs, oldPath: "Sky.swift", newPath: "Sky.swift", oldLine: nil, newLine: 12)
    let letters = [Letter(.draft("hoshi/planetarium", 214, at: place, thread: nil, text: "why?")), Letter(.drafts("hoshi/planetarium", 214)), Letter(.approve("hoshi/planetarium", 214, sha: "c"))]
    try shelf.write(letters)
    #expect(shelf.read() == letters)
}

/// Two devices of one person, with a dictionary between them.
@Test func settingsGoBetweenDevices() throws {
    final class Post: Carrier {
        var all: [String: Data] = [:], written = 0
        func data(forKey key: String) -> Data? { all[key] }
        func set(_ data: Data?, forKey key: String) { all[key] = data; written += 1 }
    }
    let post = Post(), parcel = Parcel(post)
    #expect(parcel.preferences == nil)
    var phone = Preferences()
    (phone.accent, phone.locked, phone.icon, phone.notifies, phone.syncs, phone.tabs) = ("rose", true, "Moss", true, true, [.place(.inbox), .place(.issues)])
    parcel.give(phone)
    parcel.give(phone)
    #expect(post.written == 1)
    var pad = Preferences()
    (pad.syncs, pad.icon, pad.shows) = (true, "Night", true)
    pad = pad.arrived(from: try #require(parcel.preferences))
    // the look and the tabs have come; the lock, the icon and the notices are this device's own
    #expect(pad.accent == "rose" && pad.tabs == phone.tabs && !pad.locked && pad.icon == "Night" && !pad.notifies && pad.shows && pad.syncs)
    parcel.give(pad)
    #expect(post.written == 1)

    func user(_ name: String) throws -> User { try JSONDecoder().decode(User.self, from: Data(#"{"id":1,"username":"\#(name)","name":"Mira"}"#.utf8)) }
    let one = Account(instance: try Instance(typed: "https://git.example.org"), user: try user("Mira"), server: Demo.server)
    let same = Account(instance: try Instance(typed: "https://git.example.org/"), user: try user("mira"), server: Demo.server)
    let question = Question(name: "Bugs", glql: GLQL("state = opened", in: nil))
    parcel.give([question], of: one)
    #expect(parcel.questions(of: same) == [question] && parcel.sieves(of: one) == nil)
    #expect(Parcel.joined([question], [question, Question(name: "B", glql: question.glql)]).map(\.name) == ["Bugs", "B"])
    // nothing in it says whose it is or where it is from
    let words = post.all.map { $0.key + String(decoding: $0.value, as: UTF8.self) }.joined().lowercased()
    #expect(!words.contains("mira") && !words.contains("git.example") && !words.contains("token"))
}

@Suite struct RosterTests {
    private let account = Account(instance: Instance(url: URL(string: "https://git.example.org")!), user: Demo.me, server: Demo.server)

    @Test func carriesNoKey() throws {
        let r = Roster(accounts: [account], open: account.id, accent: "teal", language: "uk")
        #expect(Roster(r.parcel) == r && Roster([:]) == nil)
        #expect(Roster.asked(Roster.ask(account.id)) == account.id && Roster.key(in: Roster.answer(nil)) == nil)
    }

    @Test func aLentKeyCantBeRenewed() {
        let key = Credential.oauth(OAuthTokens(access: "a", refresh: "r", expires: .now, client: "c", redirect: "x:/"))
        guard case let .oauth(o)? = Roster.key(in: Roster.answer(key.lent)) else { Issue.record("no key"); return }
        #expect(o.access == "a" && o.refresh.isEmpty && o.client.isEmpty)
        #expect(Roster.key(in: Roster.answer(Credential.token("t").lent)) == .token("t"))
    }
}
