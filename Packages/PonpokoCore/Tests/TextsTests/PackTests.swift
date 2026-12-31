import CryptoKit
import Foundation
import Testing
@testable import Texts

/// The site's side of a pack, with a key of the test's own.
private struct Site {
    let key = Curve25519.Signing.PrivateKey()
    var open: Data { key.publicKey.rawRepresentation }

    func pack(_ lang: String = "uk", version: Int = 1, project: String = "ponpoko", preview: Bool = false, texts: String = #"{"inbox.title":"Вхідні"}"#, broken: Bool = false) throws -> Data {
        var body = Data(#"{"project":"\#(project)","lang":"\#(lang)","version":\#(version),"made":"2026-12-31T00:00:00Z",\#(preview ? #""preview":true,"# : "")"credits":["Леся"],"texts":\#(texts),"later":1}"#.utf8)
        let sign = try key.signature(for: body)
        if broken { body = Data(String(decoding: body, as: UTF8.self).replacing("Вхідні", with: "Вихідні").utf8) }
        return Data(#"{"pack":"\#(body.base64EncodedString())","sign":"\#(sign.base64EncodedString())"}"#.utf8)
    }
}

private func folder() -> URL { .temporaryDirectory.appending(path: "tongues-\(UUID().uuidString)") }

@Suite struct Packs {
    private let site = Site()

    @Test func onlyWhatTheSiteSignedIsRead() throws {
        #expect(try Pack.open(site.pack(), key: site.open).texts["inbox.title"] == .plain("Вхідні"))
        #expect(throws: Pack.Flaw.unsigned) { try Pack.open(site.pack(broken: true), key: site.open) }
        #expect(throws: Pack.Flaw.unsigned) { try Pack.open(Site().pack(), key: site.open) }
        // the app's own key opens nothing that was made here
        #expect(throws: Pack.Flaw.unsigned) { try Pack.open(site.pack()) }
        #expect(throws: Pack.Flaw.foreign) { try Pack.open(site.pack(project: "other"), key: site.open) }
        #expect(throws: Pack.Flaw.foreign) { try Pack.open(site.pack("../../uk"), key: site.open) }
        #expect(throws: Pack.Flaw.broken) { try Pack.open(Data("<html>".utf8), key: site.open) }
    }

    @Test func aLanguageIsKeptChosenAndNeverGoesBack() throws {
        let t = Tongues(folder(), key: site.open)
        defer { try? FileManager.default.removeItem(at: t.folder) }
        #expect(t.chosen == nil && t.kept().isEmpty)
        try t.keep(site.pack(version: 3), as: "uk")
        #expect(throws: Pack.Flaw.older) { try t.keep(site.pack(version: 2), as: "uk") }
        #expect(throws: Pack.Flaw.foreign) { try t.keep(site.pack("ja"), as: "uk") }
        #expect(throws: Pack.Flaw.foreign) { try t.keep(site.pack(version: 9, preview: true), as: "uk") }
        #expect(t.kept().map(\.version) == [3])
        try t.choose("uk")
        #expect(t.lexicon().language == "uk" && t.lexicon().say("inbox.title") == "Вхідні")
        // what isn't translated is in English, and not in the language of the system
        #expect(t.lexicon().say("inbox.done") == Lexicon(language: "en").say("inbox.done"))
        t.remove("uk")
        #expect(t.chosen == nil && t.lexicon().language == Lexicon.preferred())
    }

    @Test func aFileThatWasTouchedIsNotSpoken() throws {
        let t = Tongues(folder(), key: site.open)
        defer { try? FileManager.default.removeItem(at: t.folder) }
        try t.keep(site.pack(), as: "uk")
        try t.choose("uk")
        #expect(t.spoken == "uk")
        try site.pack(broken: true).write(to: t.folder.appending(path: "pack-uk.json"))
        #expect(t.lexicon().language == Lexicon.preferred() && t.kept().isEmpty)
        // it isn't shown as chosen, and is still known to be wished for
        #expect(t.spoken == nil && t.chosen == "uk")
    }

    @Test func aBuiltInLanguageIsChosenWithoutAPack() throws {
        let t = Tongues(folder(), key: site.open)
        defer { try? FileManager.default.removeItem(at: t.folder) }
        try t.choose("ru")
        #expect(t.lexicon().language == "ru")
        try t.choose("xx")
        #expect(t.lexicon().language == Lexicon.preferred())
    }

    @Test func aTextThatAsksForWhatTheAppDoesNotGiveIsLeftOut() throws {
        let english = Lexicon(language: "en")
        let l = Lexicon(try Pack.open(site.pack(texts: #"{"inbox.title":"Вхідні {who}","settings.title":"Параметри"}"#), key: site.open))
        #expect(l.say("inbox.title") == english.say("inbox.title"))
        #expect(l.say("settings.title") == "Параметри")
    }
}
