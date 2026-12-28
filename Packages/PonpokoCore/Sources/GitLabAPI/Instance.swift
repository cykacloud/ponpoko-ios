import Foundation

/// Where a GitLab lives. Read from what a person types or pastes: `gitlab.example.com`, a link to a project on it, or
/// an instance under a path (`https://example.com/gitlab`).
public struct Instance: Hashable, Codable, Sendable {
    /// Without a slash at the end: `https://gitlab.com`, `https://example.com/gitlab`.
    public let url: URL

    public static let gitlabCom = Instance(url: URL(string: "https://gitlab.com")!)

    public init(url: URL) { self.url = url }

    public enum Problem: Error, Hashable, Sendable {
        case empty
        case invalid
        /// Plain http to anything but this device or the local network: a token would travel in the open.
        case insecure
    }

    /// `path` keeps a path the person typed, for an instance that isn't at the root of its host.
    public init(typed: String) throws(Problem) {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw .empty }
        guard var parts = URLComponents(string: text.contains("://") ? text : "https://" + text),
              let scheme = parts.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = parts.host?.lowercased(), !host.isEmpty, parts.user == nil, parts.password == nil
        else { throw .invalid }
        guard host.contains(".") || host == "localhost" || host.contains(":") else { throw .invalid }
        guard scheme == "https" || Self.isLocal(host) else { throw .insecure }
        parts.scheme = scheme
        parts.host = host
        parts.query = nil
        parts.fragment = nil
        // a pasted link to a page: what is before `/-/` is a project, so only the host is the instance
        var path = parts.path
        if path.contains("/-/") || path.contains("/users/") || path.contains("/dashboard") { path = "" }
        while path.hasSuffix("/") { path.removeLast() }
        parts.path = path
        guard let url = parts.url else { throw .invalid }
        self.url = url
    }

    /// The same address at the root of its host: tried when a path turns out to be a project and not an instance.
    public var root: Instance {
        var parts = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        parts.path = ""
        return Instance(url: parts.url!)
    }

    static func isLocal(_ host: String) -> Bool {
        if host == "localhost" || host.hasSuffix(".local") || host == "::1" || host == "[::1]" { return true }
        let numbers = host.split(separator: ".").compactMap { UInt8($0) }
        guard numbers.count == 4, host.split(separator: ".").count == 4 else { return false }
        return switch (numbers[0], numbers[1]) {
        case (127, _), (10, _), (192, 168): true
        case (172, 16...31): true
        default: false
        }
    }

    /// `gitlab.example.com`, or with a path when there is one.
    public var name: String {
        let host = url.host(percentEncoded: false) ?? url.absoluteString
        let port = url.port.map { ":\($0)" } ?? ""
        return host + port + url.path(percentEncoded: false)
    }

    public var isGitLabCom: Bool { url.host() == "gitlab.com" }

    /// The page that makes a token, filled in: the person only has to press "Create".
    public func tokenPage(name: String, scopes: [String]) -> URL {
        url.appending(path: "-/user_settings/personal_access_tokens").appending(queryItems: [
            URLQueryItem(name: "name", value: name), URLQueryItem(name: "scopes", value: scopes.joined(separator: ",")),
        ])
    }

    /// Websocket for live updates.
    var cable: URL {
        var parts = URLComponents(url: url.appending(path: "-/cable"), resolvingAgainstBaseURL: false)!
        parts.scheme = parts.scheme == "http" ? "ws" : "wss"
        return parts.url!
    }

    /// The same picture by the API. The site shows a private project's pictures only to a browser that is signed in, and
    /// the API gives them for a token: avatars of projects and groups, uploads, and files of a repository.
    public func viaAPI(_ address: URL) -> URL? {
        let base = url.absoluteString + "/", all = address.absoluteString
        guard all.hasPrefix(base), !all.hasPrefix(base + "api/") else { return nil }
        let path = String(all.dropFirst(base.count).prefix { $0 != "?" && $0 != "#" })
        guard path.contains("uploads/") || path.contains("/-/") else { return nil }
        let api = base + "api/v4/"
        func whole(_ s: Substring) -> String { String(s).removingPercentEncoding.flatMap { $0.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(.init(charactersIn: "-._~"))) } ?? String(s) }
        if let m = path.wholeMatch(of: /uploads\/-\/system\/(project|group)\/avatar\/(\d+)\/[^\/]+/) { return URL(string: "\(api)\(m.1)s/\(m.2)/avatar") }
        if let m = path.wholeMatch(of: /-\/project\/(\d+)\/uploads\/(\w+)\/([^\/]+)/) { return URL(string: "\(api)projects/\(m.1)/uploads/\(m.2)/\(m.3)") }
        if let m = path.wholeMatch(of: /(.+?)\/uploads\/(\w{32})\/([^\/]+)/) { return URL(string: "\(api)projects/\(whole(m.1))/uploads/\(m.2)/\(m.3)") }
        // a branch with a slash in its name can't be told from a folder: the usual one has none
        if let m = path.wholeMatch(of: /(.+?)\/-\/(?:raw|blob)\/([^\/]+)\/(.+)/) { return URL(string: "\(api)projects/\(whole(m.1))/repository/files/\(whole(m.3))/raw?ref=\(whole(m.2))&lfs=true") }
        return nil
    }

    /// What a browser would send as its origin; the websocket refuses a connection without it.
    public var origin: String {
        "\(url.scheme ?? "https")://\(url.host() ?? "")" + (url.port.map { ":\($0)" } ?? "")
    }
}

extension String {
    /// What a person means by an address in a field: `example.com/look` is as good as `https://example.com/look`. Nil if it isn't one.
    public var asAddress: String? {
        let text = trimmingCharacters(in: .whitespacesAndNewlines), whole = text.contains("://") ? text : "https://" + text
        // "https:" on its way to "https://" isn't a host yet
        guard !text.contains(where: \.isWhitespace), whole == text || !text.lowercased().hasPrefix("http:") && !text.lowercased().hasPrefix("https:"), let host = URL(string: whole)?.host(), !host.isEmpty else { return nil }
        return whole
    }
}
