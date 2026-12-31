import Foundation
import Synchronization

/// The app's words. A text is `T.name`, written by tools/texts.py from common/texts. The language is the one chosen in the
/// app, or the one chosen for it in the system's settings, or the first of the person's own that the app has.
public enum T {
    private static let state = Mutex(Lexicon(language: Lexicon.preferred()))

    public static var language: String { state.withLock { $0.language } }
    public static var locale: Locale { state.withLock { $0.locale } }

    /// Everything is said in this from now on. What is on the screen already has to be drawn again.
    public static func speak(_ lexicon: Lexicon) { state.withLock { $0 = lexicon } }

    /// What a quick action does, by its name there: `assign`. Nil for one the app has no words for.
    public static func command(_ name: String) -> String? {
        let key = "command." + name, found = say(key)
        return found == key ? nil : found
    }

    static func say(_ key: String, count: Int? = nil, _ given: [String: String] = [:]) -> String {
        state.withLock { $0.say(key, count: count, given) }
    }
}

public struct Lexicon: Sendable {
    public enum Text: Sendable, Hashable, Codable {
        case plain(String)
        case plural([String: String])

        public init(from decoder: any Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let s = try? c.decode(String.self) { self = .plain(s) } else { self = .plural(try c.decode([String: String].self)) }
        }

        public func encode(to encoder: any Encoder) throws {
            var c = encoder.singleValueContainer()
            switch self {
            case let .plain(s): try c.encode(s)
            case let .plural(f): try c.encode(f)
            }
        }

        /// The names in braces.
        var holes: Set<String> {
            let forms = switch self { case let .plain(s): [s]; case let .plural(f): Array(f.values) }
            return forms.reduce(into: []) { all, s in if s.contains("{") { all.formUnion(s.matches(of: /\{(\w+)\}/).map { String($0.1) }) } }
        }
    }

    public let language: String
    public let locale: Locale
    private let texts: [String: Text]
    private let english: [String: Text]

    public init(language: String, pack: [String: Text] = [:]) {
        self.language = language
        // the region stays the person's own: their dates and separators
        locale = Locale(languageCode: Locale.LanguageCode(language), languageRegion: Locale.current.region)
        let english = language == "en" ? [:] : Self.load("en")
        // made for another version of the app, a text may ask for what this one doesn't give it
        texts = Self.load(language).merging(pack.filter { key, text in english[key].map { text.holes.isSubset(of: $0.holes) } ?? true }) { _, new in new }
        self.english = english
    }

    public init(_ pack: Pack) { self.init(language: pack.lang, pack: pack.texts) }

    public static let builtIn: [String] = (Bundle.module.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? [])
        .map { $0.deletingPathExtension().lastPathComponent }.filter { $0.hasPrefix("texts-") }.map { String($0.dropFirst(6)) }.sorted()

    /// The first of the person's languages that the app has.
    public static func preferred(_ wanted: [String] = Locale.preferredLanguages) -> String {
        for w in wanted {
            let code = Locale(identifier: w).language.languageCode?.identifier ?? w
            if builtIn.contains(code) { return code }
        }
        return "en"
    }

    static func load(_ language: String) -> [String: Text] {
        guard let url = Bundle.module.url(forResource: "texts-" + language, withExtension: "json"), let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: Text].self, from: data)) ?? [:]
    }

    public func say(_ key: String, count: Int? = nil, _ given: [String: String] = [:]) -> String {
        let own = texts[key]
        guard let text = own ?? english[key] else { return key }
        var out: String
        switch text {
        case let .plain(s): out = s
        case let .plural(forms):
            let form = Plural.form(count ?? 0, in: own == nil ? "en" : language)
            out = forms[form] ?? forms["other"] ?? key
        }
        guard out.contains("{") else { return out }
        if let count { out = out.replacing("{count}", with: count.formatted(.number.locale(locale))) }
        return given.isEmpty ? out : Self.fill(out, given)
    }

    /// One pass, so a name with braces in it is never read as a placeholder. By hand: every row of a list says a few of these.
    static func fill(_ text: String, _ given: [String: String]) -> String {
        var out = "", rest = text[...]
        while let open = rest.firstIndex(of: "{") {
            out += rest[..<open]
            rest = rest[open...]
            guard let close = rest.firstIndex(of: "}") else { break }
            let after = rest.index(after: close)
            if let value = given[String(rest[rest.index(after: open)..<close])] {
                out += value
                rest = rest[after...]
            } else {
                out += "{"
                rest = rest.dropFirst()
            }
        }
        return out + rest
    }
}

/// Which form a whole number takes: the cardinal rules of CLDR for the languages people are likely to bring.
enum Plural {
    static func form(_ count: Int, in language: String) -> String {
        let n = abs(count), ten = n % 10, hundred = n % 100
        switch language {
        case "ru", "uk", "be", "sr", "hr", "bs":
            if ten == 1, hundred != 11 { return "one" }
            if (2...4).contains(ten), !(12...14).contains(hundred) { return "few" }
            return ["sr", "hr", "bs"].contains(language) ? "other" : "many"
        case "pl":
            if n == 1 { return "one" }
            return (2...4).contains(ten) && !(12...14).contains(hundred) ? "few" : "many"
        case "cs", "sk": return n == 1 ? "one" : (2...4).contains(n) ? "few" : "other"
        case "lt": return ten == 1 && !(11...19).contains(hundred) ? "one" : (2...9).contains(ten) && !(11...19).contains(hundred) ? "few" : "other"
        case "lv": return ten == 0 || (11...19).contains(hundred) ? "zero" : ten == 1 && hundred != 11 ? "one" : "other"
        case "ro": return n == 1 ? "one" : n == 0 || (1...19).contains(hundred) ? "few" : "other"
        case "sl": return hundred == 1 ? "one" : hundred == 2 ? "two" : (3...4).contains(hundred) ? "few" : "other"
        case "ar": return n < 3 ? ["zero", "one", "two"][n] : (3...10).contains(hundred) ? "few" : (11...99).contains(hundred) ? "many" : "other"
        case "he": return n == 1 ? "one" : n == 2 ? "two" : "other"
        case "fr", "pt", "hy", "hi", "fa", "bn": return n < 2 ? "one" : "other"
        case "ja", "ko", "zh", "vi", "th", "id", "ms", "my", "lo": return "other"
        default: return n == 1 ? "one" : "other"
        }
    }
}
