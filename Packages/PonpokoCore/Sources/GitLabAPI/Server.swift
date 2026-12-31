import Foundation

/// What a server can do, asked once at sign-in and again now and then. A screen asks this and not the version, so there
/// is one place that knows when something came to GitLab.
public struct Server: Codable, Sendable, Hashable {
    public var version: Version
    public var enterprise: Bool
    /// The token's own scopes; nil when the server didn't say, as with OAuth.
    public var scopes: [String]?
    public var expires: String?
    /// The person runs this GitLab. Said here because their own page may keep it back while the instance waits for a password.
    public var admin: Bool?
    /// They may talk to GitLab Duo.
    public var duo: Bool?

    public init(version: Version, enterprise: Bool, scopes: [String]? = nil, expires: String? = nil, admin: Bool? = nil, duo: Bool? = nil) {
        self.version = version
        self.enterprise = enterprise
        self.scopes = scopes
        self.expires = expires
        self.admin = admin
        self.duo = duo
    }

    public enum Feature: String, Sendable, CaseIterable {
        case draftReviews, live, livePipelines, glql, readConflicts, resolveConflicts, snoozeTodos, workItems, planner, hiddenVariables, duoTalks, hookEvents, bannerColours, designs, pushes
    }

    static let since: [Feature: Version] = [
        .draftReviews: "15.10", .live: "17.0", .livePipelines: "17.10", .glql: "18.7", .readConflicts: "19.4", .resolveConflicts: "19.6",
        .snoozeTodos: "17.9", .workItems: "17.0", .planner: "17.7", .hiddenVariables: "17.6", .duoTalks: "17.10",
        // before it the pictures of designs are only for a browser that is signed in
        .hookEvents: "17.4", .bannerColours: "17.6", .designs: "19.3",
        // and only where its administrator has switched them on
        .pushes: "19.3",
    ]

    public func has(_ feature: Feature) -> Bool { version >= (Self.since[feature] ?? "0.0") }

    /// Reading works with a narrower token; every change needs `api`.
    public var canWrite: Bool { scopes.map { $0.contains("api") } ?? true }

    /// The oldest version the app promises to work with.
    public static let oldest: Version = "17.0"
    public var isOld: Bool { version < Self.oldest }

    public static func ask(_ gitlab: GitLab) async throws -> Server {
        let about: Metadata
        do { about = try await gitlab.get(Calls.metadata) } catch Failure.notFound { about = try await gitlab.get(Calls.version) }
        // an OAuth token has no page of its own to ask about
        let token = try? await gitlab.get(Calls.token)
        let powers = await gitlab.powers()
        return Server(version: Version(about.version), enterprise: about.enterprise ?? about.version.hasSuffix("-ee"), scopes: token?.scopes, expires: token?.expiresAt, admin: powers.admin, duo: powers.duo)
    }
}

/// `19.7.0-ee`, `18.2.0-pre`: only the numbers are compared.
public struct Version: Codable, Sendable, Hashable, Comparable, ExpressibleByStringLiteral, CustomStringConvertible {
    public let description: String
    public init(_ text: String) { description = text }
    public init(stringLiteral value: String) { description = value }

    var numbers: [Int] {
        (description.split(whereSeparator: { $0 == "-" || $0 == "+" }).first ?? "").split(separator: ".").map { Int($0) ?? 0 }
    }

    public static func < (a: Version, b: Version) -> Bool {
        let x = a.numbers, y = b.numbers
        for i in 0..<max(x.count, y.count) {
            let m = i < x.count ? x[i] : 0, n = i < y.count ? y[i] : 0
            if m != n { return m < n }
        }
        return false
    }

    public init(from decoder: any Decoder) throws { description = try decoder.singleValueContainer().decode(String.self) }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(description)
    }
}
