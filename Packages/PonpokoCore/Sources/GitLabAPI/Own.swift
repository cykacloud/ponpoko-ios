import CryptoKit
import Foundation

// What a person has for themselves on a server: a status, a picture, keys and addresses.

/// What somebody says of themselves next to their name.
public struct Mood: Codable, Sendable, Hashable {
    /// For how long it stands.
    public enum Span: String, Codable, Sendable, CaseIterable { case halfHour = "30_minutes", threeHours = "3_hours", eightHours = "8_hours", day = "1_day", threeDays = "3_days", week = "7_days", month = "30_days" }

    /// By its name, as in `:coffee:`.
    public var emoji: String?
    public var message: String?
    /// `busy` or `not_set`.
    public var availability: String?
    public var clearStatusAt: Date?
    public init(emoji: String? = nil, message: String? = nil, busy: Bool = false, until: Date? = nil) { self.emoji = emoji; self.message = message; availability = busy ? "busy" : "not_set"; clearStatusAt = until }

    public var isBusy: Bool { availability == "busy" }
    public var words: String? { message.flatMap { $0.isEmpty ? nil : $0 } }
    /// GitLab gives a speech balloon to one who has set nothing.
    public var isEmpty: Bool { words == nil && !isBusy && (emoji == nil || emoji == "speech_balloon" || emoji == "") }
}

public struct SSHKey: Codable, Sendable, Hashable, Identifiable {
    public enum Use: String, Codable, Sendable, CaseIterable { case both = "auth_and_signing", auth, signing }
    public var id: Int
    public var title: String
    public var key: String
    public var usageType: String?
    public var createdAt: Date?
    public var expiresAt: Date?
    public var lastUsedAt: Date?

    public var use: Use { usageType.flatMap(Use.init) ?? .both }
    /// `SHA256:…`, as `ssh-keygen -l` writes it.
    public var fingerprint: String? { Self.fingerprint(key) }
    /// `ED25519`, `RSA`.
    public var sort: String { Self.sort(key) ?? "SSH" }

    static func body(_ key: String) -> Data? {
        let parts = key.split(whereSeparator: \.isWhitespace)
        guard parts.count > 1, let data = Data(base64Encoded: String(parts[1])), data.count > 8 else { return nil }
        // the body begins with the same name as the line does
        let n = data.prefix(4).reduce(0) { $0 << 8 | Int($1) }
        return n < data.count - 4 && data.dropFirst(4).prefix(n).elementsEqual(parts[0].utf8) ? data : nil
    }
    public static func fingerprint(_ key: String) -> String? { body(key).map { "SHA256:" + Data(SHA256.hash(data: $0)).base64EncodedString().replacing("=", with: "") } }
    public static func sort(_ key: String) -> String? {
        guard let name = key.split(whereSeparator: \.isWhitespace).first.map(String.init) else { return nil }
        let kinds = [("sk-", "FIDO"), ("ed25519", "ED25519"), ("ecdsa", "ECDSA"), ("rsa", "RSA"), ("dss", "DSA")]
        return kinds.first { name.contains($0.0) }?.1
    }
    /// The words after the key, usually where it was made.
    public static func comment(_ key: String) -> String? {
        let parts = key.split(maxSplits: 2, whereSeparator: \.isWhitespace)
        return parts.count == 3 ? parts[2].trimmingCharacters(in: .whitespacesAndNewlines) : nil
    }
    /// A public key in one line. A private one never leaves the device, whatever was pasted.
    public static func isPublic(_ key: String) -> Bool { !key.contains("PRIVATE KEY") && body(key) != nil }
}

public struct GPGKey: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var key: String
    public var createdAt: Date?

    /// What the armour holds: the fingerprint of its first key and whom it names.
    public struct Inside: Sendable, Hashable { public var fingerprint: String; public var people: [String] }
    public var inside: Inside? { Self.read(key) }

    public static func isPublic(_ key: String) -> Bool { !key.contains("PRIVATE KEY") && read(key) != nil }

    /// RFC 9580 as far as this needs: packets of keys and of names, in both of their shapes.
    public static func read(_ armour: String) -> Inside? {
        let lines = armour.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        guard let start = lines.firstIndex(of: "-----BEGIN PGP PUBLIC KEY BLOCK-----"), let end = lines.firstIndex(where: { $0.hasPrefix("-----END") }), let gap = lines[start..<end].firstIndex(of: "") else { return nil }
        guard let data = Data(base64Encoded: lines[gap..<end].filter { !$0.hasPrefix("=") }.joined()) else { return nil }
        let bytes = [UInt8](data)
        var i = 0, print: String?, people: [String] = []
        func number(_ n: Int) -> Int? { defer { i += n }; return i + n <= bytes.count ? bytes[i..<i + n].reduce(0) { $0 << 8 | Int($1) } : nil }
        while i < bytes.count {
            let head = bytes[i], tag: UInt8, size: Int?
            guard head & 0x80 != 0 else { return nil }
            i += 1
            if head & 0x40 != 0 {
                tag = head & 0x3f
                guard let a = number(1) else { return nil }
                size = a < 192 ? a : a < 224 ? number(1).map { (a - 192) << 8 + $0 + 192 } : a == 255 ? number(4) : nil
            } else {
                tag = head >> 2 & 0x0f
                size = [1, 2, 4].indices.contains(Int(head & 3)) ? number([1, 2, 4][Int(head & 3)]) : nil
            }
            guard let size, i + size <= bytes.count else { return nil }
            let body = Array(bytes[i..<i + size])
            i += size
            if tag == 6, print == nil {
                switch body.first {
                case 4: print = hex(Insecure.SHA1.hash(data: [0x99, UInt8(size >> 8 & 255), UInt8(size & 255)] + body))
                case 6: print = hex(SHA256.hash(data: [0x9b] + [24, 16, 8, 0].map { UInt8(size >> $0 & 255) } + body))
                default: return nil
                }
            }
            if tag == 13 { people.append(String(decoding: body, as: UTF8.self)) }
        }
        return print.map { Inside(fingerprint: $0, people: people) }
    }
    private static func hex(_ bytes: some Sequence<UInt8>) -> String { bytes.map { String(format: "%02X", $0) }.joined() }
}

/// An address besides the main one.
public struct Mail: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var email: String
    /// nil until the person has opened the letter GitLab sent there.
    public var confirmedAt: Date?
}

/// The addresses in the profile itself.
public struct OwnMail: Codable, Sendable, Hashable {
    public var email: String?
    public var publicEmail: String?
    public var commitEmail: String?
}

/// The person's own pages that the app has.
public enum OwnPart: String, Sendable, Hashable, Codable, CaseIterable {
    case keys, gpg, emails
    /// The page of the web with the same.
    public var address: String { switch self { case .keys: "-/user_settings/ssh_keys"; case .gpg: "-/user_settings/gpg_keys"; case .emails: "-/profile/emails" } }
    init?(web words: some Sequence<String>) {
        let words = Array(words)
        guard words.count > 2, words[0] == "-", ["user_settings", "profile"].contains(words[1]) else { return nil }
        switch words[2] { case "ssh_keys", "keys": self = .keys; case "gpg_keys": self = .gpg; case "emails": self = .emails; default: return nil }
    }
}

public extension Calls {
    static let mood = Endpoint<Mood>(.get, ["user", "status"])
    static func mood(of user: Int) -> Endpoint<Mood> { Endpoint(.get, ["users", String(user), "status"]) }
    /// `span` nil: the end that was set before stays, or there is none.
    /// Nothing comes back when it is taken off.
    static func set(_ mood: Mood, for span: Mood.Span?) -> Endpoint<Mood?> {
        var body: [String: JSON] = ["emoji": .string(mood.emoji ?? ""), "message": .string(mood.message ?? ""), "availability": .string(mood.availability ?? "not_set")]
        if let span { body["clear_status_after"] = .string(span.rawValue) }
        // a PUT takes away what it doesn't name
        return Endpoint(span == nil && mood.clearStatusAt != nil ? .patch : .put, ["user", "status"], body: body)
    }

    static let ownKeys = Endpoint<[SSHKey]>(.get, ["user", "keys"])
    static func addKey(_ title: String, _ key: String, for use: SSHKey.Use, until day: String?) -> Endpoint<SSHKey> {
        var body: [String: JSON] = ["title": .string(title), "key": .string(key), "usage_type": .string(use.rawValue)]
        if let day { body["expires_at"] = .string(day) }
        return Endpoint(.post, ["user", "keys"], body: body)
    }
    static func delete(key: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["user", "keys", String(key)]) }

    static let ownGPG = Endpoint<[GPGKey]>(.get, ["user", "gpg_keys"])
    static func addGPG(_ key: String) -> Endpoint<GPGKey> { Endpoint(.post, ["user", "gpg_keys"], body: ["key": .string(key)]) }
    static func delete(gpg: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["user", "gpg_keys", String(gpg)]) }

    static let mails = Endpoint<[Mail]>(.get, ["user", "emails"])
    static let ownMail = Endpoint<OwnMail>(.get, ["user"])
    static func add(mail: String) -> Endpoint<Mail> { Endpoint(.post, ["user", "emails"], body: ["email": .string(mail)]) }
    static func delete(mail: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["user", "emails", String(mail)]) }
}

public extension GitLab {
    /// The person's own picture. GitLab takes 200 KB at most; the address of the new one comes back. The name is another each
    /// time: it stands in the address, and pictures are kept by theirs.
    @concurrent func set(avatar: Data) async throws -> String? {
        struct Made: Codable, Sendable { var avatarUrl: String? }
        let made: Made = try await form([:], file: avatar, field: "avatar", name: "me-\(Int(Date.now.timeIntervalSince1970)).jpg", type: "image/jpeg", method: "PUT") { try self.request(Endpoint<Made>(.put, ["user", "avatar"])) }
        return made.avatarUrl
    }
}
