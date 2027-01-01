import Foundation

/// How requests are signed. Lives in the Keychain and nowhere else; it describes itself without its secrets, so it can't
/// leak through a log or a crash report.
public enum Credential: Codable, Sendable, Equatable, CustomStringConvertible, CustomDebugStringConvertible {
    /// A personal, group or project access token.
    case token(String)
    case oauth(OAuthTokens)

    public var description: String {
        switch self {
        case .token: "access token"
        case .oauth: "OAuth"
        }
    }

    public var debugDescription: String { description }

    /// For the watch. A refresh token is taken by GitLab once, so two devices can't share it: the watch asks the phone again.
    public var lent: Credential {
        switch self {
        case .token: self
        case let .oauth(o): .oauth(OAuthTokens(access: o.access, refresh: "", expires: o.expires, client: "", redirect: ""))
        }
    }

    var header: (name: String, value: String) {
        switch self {
        case let .token(t): ("PRIVATE-TOKEN", t)
        case let .oauth(o): ("Authorization", "Bearer \(o.access)")
        }
    }
}

extension Credential: CustomReflectable {
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}

public struct OAuthTokens: Codable, Sendable, Equatable, CustomStringConvertible, CustomReflectable {
    public var access: String
    public var refresh: String
    public var expires: Date
    /// Public by design: the app has no client secret.
    public var client: String
    public var redirect: String

    public init(access: String, refresh: String, expires: Date, client: String, redirect: String) {
        self.access = access
        self.refresh = refresh
        self.expires = expires
        self.client = client
        self.redirect = redirect
    }

    public var description: String { "OAuth tokens" }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}
