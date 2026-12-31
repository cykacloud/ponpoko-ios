import CryptoKit
import Foundation

/// A language made by people on translate.cyka.cloud and brought without an update of the app. What is signed is the bytes
/// it came in, and nothing in them is read before the signature is found to be right.
public struct Pack: Sendable, Hashable, Codable {
    public var project: String
    public var lang: String
    public var version: Int
    /// What somebody is still working on, looked at by a link.
    public var preview: Bool?
    /// Who has translated it, those who did most first.
    public var credits: [String]
    public var texts: [String: Lexicon.Text]

    public enum Flaw: Error, Hashable { case broken, unsigned, foreign, older }

    /// The public half of what the site signs with.
    public static let key = Data(base64Encoded: "rTuCiO9I27HtABzSI3TR2g6IwGbIu0bnUjNN5lU7F1U=")!

    private struct Envelope: Decodable { var pack: Data; var sign: Data }

    public static func open(_ data: Data, key: Data = key) throws(Flaw) -> Pack {
        guard let e = try? JSONDecoder().decode(Envelope.self, from: data) else { throw .broken }
        guard let key = try? Curve25519.Signing.PublicKey(rawRepresentation: key), key.isValidSignature(e.sign, for: e.pack) else { throw .unsigned }
        guard let pack = try? JSONDecoder().decode(Pack.self, from: e.pack) else { throw .broken }
        guard pack.project == "ponpoko", pack.lang.wholeMatch(of: /[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*/) != nil else { throw .foreign }
        return pack
    }
}

/// Languages that were brought, and which one the app speaks. Each is kept as it came, so its signature is looked at again
/// every time it is read.
public struct Tongues: Sendable {
    public let folder: URL
    private let key: Data

    public init(_ folder: URL, key: Data = Pack.key) { self.folder = folder; self.key = key }

    private struct Choice: Codable { var lang: String? }
    private var choice: URL { folder.appending(path: "choice.json") }
    private func file(_ lang: String) -> URL { folder.appending(path: "pack-\(lang).json") }

    /// Nil: as in the system.
    public var chosen: String? { (try? Data(contentsOf: choice)).flatMap { try? JSONDecoder().decode(Choice.self, from: $0) }?.lang }

    public func choose(_ lang: String?) throws { try write(JSONEncoder().encode(Choice(lang: lang)), to: choice) }

    /// The chosen one while it can be spoken. One whose pack is gone or no longer rightly signed is only wished for.
    public var spoken: String? { chosen.flatMap { Lexicon.builtIn.contains($0) || pack($0) != nil ? $0 : nil } }

    public func pack(_ lang: String) -> Pack? {
        guard let data = try? Data(contentsOf: file(lang)), let pack = try? Pack.open(data, key: key), pack.lang == lang, pack.preview != true else { return nil }
        return pack
    }

    public func kept() -> [Pack] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { $0.hasPrefix("pack-") && $0.hasSuffix(".json") }.compactMap { pack(String($0.dropFirst(5).dropLast(5))) }.sorted { $0.lang < $1.lang }
    }

    /// An older one than there is already is refused: whoever stands in between must not be able to bring back an old mistake.
    @discardableResult
    public func keep(_ data: Data, as lang: String) throws -> Pack {
        let new = try Pack.open(data, key: key)
        guard new.lang == lang, new.preview != true else { throw Pack.Flaw.foreign }
        if let old = pack(lang), old.version > new.version { throw Pack.Flaw.older }
        try write(data, to: file(lang))
        return new
    }

    /// A translation in progress: looked at, and kept nowhere.
    public func read(_ data: Data) throws(Pack.Flaw) -> Pack { try Pack.open(data, key: key) }

    /// When a language was last brought or found to be the newest.
    public func brought(_ lang: String) -> Date? { (try? FileManager.default.attributesOfItem(atPath: file(lang).path))?[.modificationDate] as? Date }
    public func look(_ lang: String) { try? FileManager.default.setAttributes([.modificationDate: Date.now], ofItemAtPath: file(lang).path) }

    public func remove(_ lang: String) {
        try? FileManager.default.removeItem(at: file(lang))
        if chosen == lang { try? choose(nil) }
    }

    /// What is spoken now. A language that is no longer here gives way to the system's.
    public func lexicon() -> Lexicon {
        guard let lang = chosen else { return Lexicon(language: Lexicon.preferred()) }
        if let pack = pack(lang) { return Lexicon(pack) }
        return Lexicon(language: Lexicon.builtIn.contains(lang) ? lang : Lexicon.preferred())
    }

    private func write(_ data: Data, to file: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var options: Data.WritingOptions = [.atomic]
        #if os(iOS)
        options.insert(.completeFileProtectionUntilFirstUserAuthentication)
        #endif
        try data.write(to: file, options: options)
    }
}
