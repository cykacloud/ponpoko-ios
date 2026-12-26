import CryptoKit
import Foundation

/// Authorization code with PKCE: no secret in the app, so a client id may be published.
public enum OAuth {
    /// One attempt to sign in. The page is opened with `page`, and what came back is given to `finish`.
    public struct Attempt: Sendable {
        public let page: URL
        let state: String
        let verifier: String
        let client: String
        let redirect: String
        let instance: Instance

        public init(instance: Instance, client: String, redirect: String, scopes: [String]) {
            state = Self.random()
            verifier = Self.random() + Self.random()
            self.client = client
            self.redirect = redirect
            self.instance = instance
            let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URL
            page = instance.url.appending(path: "oauth/authorize").appending(queryItems: [
                URLQueryItem(name: "client_id", value: client), URLQueryItem(name: "redirect_uri", value: redirect),
                URLQueryItem(name: "response_type", value: "code"), URLQueryItem(name: "state", value: state),
                URLQueryItem(name: "scope", value: scopes.joined(separator: " ")),
                URLQueryItem(name: "code_challenge", value: challenge), URLQueryItem(name: "code_challenge_method", value: "S256"),
            ])
        }

        private static func random() -> String {
            Data((0..<32).map { _ in UInt8.random(in: .min ... .max) }).base64URL
        }

        public func finish(_ callback: URL, through transport: any Transport = Wire()) async throws -> OAuthTokens {
            let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
            // somebody else's answer, or an old one
            guard value("state") == state else { throw Failure.invalid(message: "state") }
            guard let code = value("code") else { throw Failure.forbidden(message: value("error_description"), scope: false) }
            return try await OAuth.ask([
                "client_id": client, "code": code, "grant_type": "authorization_code", "redirect_uri": redirect, "code_verifier": verifier,
            ], client: client, redirect: redirect, at: instance, through: transport)
        }
    }

    static func refresh(_ old: OAuthTokens, at instance: Instance, through transport: any Transport) async throws -> OAuthTokens {
        do {
            return try await ask(["client_id": old.client, "refresh_token": old.refresh, "grant_type": "refresh_token", "redirect_uri": old.redirect],
                                 client: old.client, redirect: old.redirect, at: instance, through: transport)
        } catch let Failure.invalid(message) where message.contains("grant") || message.contains("revoked") {
            throw Failure.signedOut
        }
    }

    /// Best effort: the tokens are forgotten here whether the server heard or not.
    public static func revoke(_ tokens: OAuthTokens, at instance: Instance, through transport: any Transport = Wire()) async {
        _ = try? await transport.send(form("oauth/revoke", ["client_id": tokens.client, "token": tokens.refresh], instance))
    }

    private static func ask(_ fields: [String: String], client: String, redirect: String, at instance: Instance, through transport: any Transport) async throws -> OAuthTokens {
        struct Answer: Decodable { var accessToken: String; var refreshToken: String; var expiresIn: Double?; var createdAt: Double? }
        let (data, response) = try await GitLab.wrapped { try await transport.send(form("oauth/token", fields, instance)) }
        guard response.statusCode == 200 else { throw Failure.reading(response.statusCode == 401 ? 400 : response.statusCode, data, response) }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let a = try? decoder.decode(Answer.self, from: data) else { throw Failure.unreadable("oauth") }
        return OAuthTokens(access: a.accessToken, refresh: a.refreshToken, expires: Date(timeIntervalSinceNow: a.expiresIn ?? 7200), client: client, redirect: redirect)
    }

    private static func form(_ path: String, _ fields: [String: String], _ instance: Instance) -> URLRequest {
        var r = URLRequest(url: instance.url.appending(path: path))
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        r.httpBody = Data(fields.map { "\($0.key)=\(Endpoint<Nothing>.escape($0.value))" }.joined(separator: "&").utf8)
        return r
    }
}

extension Data {
    var base64URL: String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
}
