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
    #expect(p.tabs == [.inbox, .projects])
    #expect(p.codeSize == 24)
    #expect(p.cards == Preferences().cards)
}

@Test func shelfWritesAndReads() throws {
    let shelf = Shelf<Preferences>("preferences", in: folder())
    #expect(shelf.read() == nil)
    var p = Preferences()
    p.accent = "violet"
    try shelf.write(p)
    #expect(shelf.read() == p)
}
