import Foundation

/// Everything that can go wrong with a request, in the terms a screen needs.
public enum Failure: Error, Hashable, Sendable {
    /// No connection, or the server doesn't answer.
    case offline
    /// The token is wrong, expired or revoked.
    case signedOut
    /// The token or the person may not do this. `scope` when the token itself is too narrow.
    case forbidden(message: String?, scope: Bool)
    /// Not there, or not to be seen: GitLab answers the same to both.
    case notFound
    /// Changed in the meantime, can't be merged, already exists.
    case conflict(message: String?)
    case invalid(message: String)
    case busy(until: Date?)
    case server(status: Int, message: String?)
    /// The answer isn't what this version of the app knows.
    case unreadable(String)
    /// Not a GitLab.
    case notGitLab

    public var isOffline: Bool { self == .offline }
}

extension Failure {
    /// GitLab says what went wrong in several shapes: `{"message": "…"}`, `{"message": {"title": ["is too short"]}}`,
    /// `{"error": "…"}`, `{"error_description": "…"}`.
    static func message(in data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        for key in ["message", "error_description", "error"] {
            guard let value = object[key] else { continue }
            if let text = flat(value), !text.isEmpty { return text }
        }
        return nil
    }

    private static func flat(_ value: Any) -> String? {
        switch value {
        case let s as String: s
        case let list as [Any]: list.compactMap(flat).joined(separator: ", ")
        case let map as [String: Any]:
            map.sorted { $0.key < $1.key }.compactMap { key, v in flat(v).map { key == "base" ? $0 : "\(key): \($0)" } }.joined(separator: "; ")
        default: nil
        }
    }

    static func reading(_ status: Int, _ data: Data, _ headers: HTTPURLResponse) -> Failure {
        let message = message(in: data)
        let limited = status == 429 || (status == 403 && headers.value(forHTTPHeaderField: "Retry-After") != nil)
        if limited { return .busy(until: retryDate(headers)) }
        return switch status {
        case 401: .signedOut
        case 403: .forbidden(message: message == "403 Forbidden" ? nil : message, scope: message?.contains("insufficient_scope") == true || message?.contains("higher privileges") == true)
        case 404: .notFound
        case 405, 406, 409, 412: .conflict(message: message)
        case 400, 422: .invalid(message: message ?? "")
        default: .server(status: status, message: message)
        }
    }

    static func retryDate(_ headers: HTTPURLResponse) -> Date? {
        if let after = headers.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init) { return Date(timeIntervalSinceNow: after) }
        return headers.value(forHTTPHeaderField: "RateLimit-Reset").flatMap(TimeInterval.init).map { Date(timeIntervalSince1970: $0) }
    }
}
