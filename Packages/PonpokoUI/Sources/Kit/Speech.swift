import Foundation
import GitLabAPI
import Observation
import Rounds
import Texts
import WidgetKit

/// The language the app speaks, and those that can be brought from the translation site. Nothing is asked of the site
/// until somebody opens the list there, chooses a language of its, or follows a link to one that is in progress.
@Observable
public final class Speech {
    public static let shared = Speech()

    /// Goes up with the language: what is on the screens is made anew, and the ways through them and an open sheet stay.
    public private(set) var turn = 0
    /// For whoever has to be drawn again with the language.
    public var locale: Locale { _ = turn; return T.locale }
    /// The language of a translation in progress, while it is looked at.
    public private(set) var looking: String?
    public private(set) var chosen: String?
    public private(set) var offers: [Offer]?
    /// The language on its way here.
    public private(set) var coming: String?

    public struct Offer: Decodable, Identifiable, Sendable, Hashable {
        public var lang: String
        public var version: Int
        public var texts: Int
        public var of: Int
        public var id: String { lang }
        public var share: Double { of > 0 ? min(1, Double(texts) / Double(of)) : 0 }
        /// One that is kept here, when the site has nothing to say about it.
        public init(_ pack: Pack) { lang = pack.lang; version = pack.version; texts = pack.texts.count; of = 0 }
    }
    private struct Index: Decodable { var languages: [Offer] }

    public static let site: URL = {
        #if DEBUG
        if let own = ProcessInfo.processInfo.environment["PONPOKO_TRANSLATE"].flatMap(URL.init) { return own }
        #endif
        return URL(string: "https://translate.cyka.cloud")!
    }()

    @ObservationIgnored private let tongues = Tongues.here
    @ObservationIgnored private let wire: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpAdditionalHeaders = ["User-Agent": "Ponpoko"]
        config.httpShouldSetCookies = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 20
        return URLSession(configuration: config)
    }()

    @ObservationIgnored private var sought = false

    private init() { chosen = tongues.spoken }

    public enum Trouble: Error {
        case silent, unsigned, gone
        public var words: String { switch self { case .silent: T.languageSilent; case .unsigned: T.languageUnsigned; case .gone: T.languageGone } }
    }

    public var pack: Pack? { chosen.flatMap(tongues.pack) }
    public func isHere(_ lang: String) -> Bool { Lexicon.builtIn.contains(lang) || tongues.pack(lang) != nil }

    /// The languages of the site. The app's own aren't among them.
    public func list() async throws(Trouble) {
        guard let (data, _) = await get("index.json"), let index = try? JSONDecoder().decode(Index.self, from: data) else { throw .silent }
        offers = index.languages.filter { !Lexicon.builtIn.contains($0.lang) }
    }

    public func choose(_ lang: String?) async throws(Trouble) {
        if let lang, !Lexicon.builtIn.contains(lang) {
            coming = lang
            defer { coming = nil }
            // one that is here already is taken without a connection too
            do { try await bring(lang) } catch { if tongues.pack(lang) == nil { throw error } }
        }
        try? tongues.choose(lang)
        chosen = lang
        looking = nil
        speak()
    }

    /// A newer version of the chosen language, once a day. It is spoken by whatever is drawn after it, without disturbing anybody.
    /// One that can't be read any more is looked for once in the life of the app.
    public func freshen() async {
        guard looking == nil, let lang = tongues.chosen, !Lexicon.builtIn.contains(lang) else { return }
        let old = tongues.pack(lang)
        if old == nil { guard !sought else { return }; sought = true } else { guard tongues.brought(lang)?.timeIntervalSinceNow ?? -.infinity < -86400 else { return } }
        guard (try? await bring(lang)) != nil, looking == nil, tongues.chosen == lang, let new = tongues.pack(lang), new.version != old?.version else { return }
        chosen = lang
        T.speak(Lexicon(new))
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func bring(_ lang: String) async throws(Trouble) {
        guard let (data, status) = await get("\(lang).json", known: tongues.pack(lang).map { "\"\(lang)-\($0.version)\"" }) else { throw .silent }
        if status == 304 { tongues.look(lang); return }
        do { try tongues.keep(data, as: lang) } catch { throw .unsigned }
    }

    /// `ponpoko://texts?preview=…&lang=uk`: the site makes such a link for whoever is translating.
    public static func code(_ url: URL) -> String? {
        guard url.scheme == "ponpoko", url.host() == "texts", let code = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "preview" })?.value,
              code.wholeMatch(of: /[A-Za-z0-9_\-]{6,64}/) != nil else { return nil }
        return code
    }

    public func look(at code: String) async throws(Trouble) {
        guard let (data, status) = await get("preview/\(code).json") else { throw .silent }
        guard status == 200 else { throw .gone }
        guard let pack = try? tongues.read(data) else { throw .unsigned }
        looking = pack.lang
        T.speak(Lexicon(pack))
        turn += 1
    }

    public func leave() { looking = nil; speak() }

    private func speak() {
        T.speak(tongues.lexicon())
        turn += 1
        WidgetCenter.shared.reloadAllTimelines()
        Workspace.shared.wrist.tell()
    }

    private func get(_ name: String, known: String? = nil) async -> (Data, Int)? {
        var request = URLRequest(url: Self.site.appending(path: "packs/ponpoko/\(name)"))
        if let known { request.setValue(known, forHTTPHeaderField: "If-None-Match") }
        guard let (data, answer) = try? await wire.data(for: request), let status = (answer as? HTTPURLResponse)?.statusCode, status < 500, data.count < 8_000_000 else { return nil }
        return (data, status)
    }

    /// Whatever is followed from the site: the page of the app in the language it is translated into.
    public var help: URL { Self.site.appending(path: "\(["ru", "uk", "ja", "uz"].contains(T.language) ? T.language : "en")/ponpoko") }

    /// What a language is called in itself.
    public static func name(_ lang: String) -> String {
        let own = Locale(identifier: lang)
        return (own.localizedString(forIdentifier: lang) ?? lang).capitalized(with: own)
    }
}
