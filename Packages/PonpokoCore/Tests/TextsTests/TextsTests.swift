import Foundation
import Testing
@testable import Texts

@Test func pluralForms() {
    #expect([0, 1, 2, 5, 11, 12, 21, 22, 111, 121].map { Plural.form($0, in: "ru") } == ["many", "one", "few", "many", "many", "many", "one", "few", "many", "one"])
    #expect([0, 1, 2].map { Plural.form($0, in: "en") } == ["other", "one", "other"])
    #expect(Plural.form(1, in: "ja") == "other")
}

@Test func packsGoOverWhatIsBuiltIn() {
    let l = Lexicon(language: "xx", pack: ["hello": .plain("Hi {name}, {other}"), "n": .plural(["one": "{count} a", "other": "{count} b"])])
    #expect(l.say("hello", ["name": "{other}", "other": "x"]) == "Hi {other}, x")
    #expect(l.say("n", count: 1) == "1 a" && l.say("n", count: 7) == "7 b")
    #expect(l.say("missing") == "missing")
    #expect(Lexicon.fill("{{a} {b {b} {c}} {", ["a": "1", "b": "2"]) == "{1 {b 2 {c}} {")
}

@Test func theFirstLanguageTheAppHas() {
    #expect(Lexicon.builtIn.contains("en"))
    #expect(Lexicon.preferred(["xx-YY", "ru-RU", "en-US"]) == (Lexicon.builtIn.contains("ru") ? "ru" : "en"))
    #expect(Lexicon.preferred(["xx"]) == "en")
}
