import Foundation

/// The same repository somewhere else: this one is pushed there after every change, or is itself taken from there.
public struct RepoMirror: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    /// The server hides the password in it.
    public var url: String?
    public var enabled: Bool?
    /// none, scheduled, started, to_retry, finished, failed
    public var updateStatus: String?
    public var lastUpdateAt: Date?
    public var lastUpdateStartedAt: Date?
    public var lastSuccessfulUpdateAt: Date?
    public var lastError: String?
    public var onlyProtectedBranches: Bool?
    public var keepDivergentRefs: Bool?

    public var isGoing: Bool { updateStatus == "started" || updateStatus == "scheduled" || updateStatus == "to_retry" }
    public var hasFailed: Bool { lastError?.isEmpty == false || updateStatus == "failed" }
    /// Without the name and the password.
    public var place: String {
        guard let url, var c = URLComponents(string: url) else { return url ?? "" }
        (c.user, c.password, c.scheme) = (nil, nil, nil)
        return (c.string ?? url).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
}

public extension Calls {
    static func mirrors(_ id: ProjectID) -> Endpoint<[RepoMirror]> { Endpoint(.get, ["projects", id.raw, "remote_mirrors"]) }
    static func addMirror(_ id: ProjectID, _ fields: [String: JSON]) -> Endpoint<RepoMirror> { Endpoint(.post, ["projects", id.raw, "remote_mirrors"], body: fields) }
    static func update(_ id: ProjectID, mirror: Int, _ fields: [String: JSON]) -> Endpoint<RepoMirror> { Endpoint(.put, ["projects", id.raw, "remote_mirrors", String(mirror)], body: fields) }
    static func delete(_ id: ProjectID, mirror: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "remote_mirrors", String(mirror)]) }
    /// Since GitLab 16.11; no more often than every five minutes.
    static func sync(_ id: ProjectID, mirror: Int) -> Endpoint<Nothing> { Endpoint(.post, ["projects", id.raw, "remote_mirrors", String(mirror), "sync"]) }
    /// Where the project itself is taken from: a paid tier's, and an error where there is no such place.
    static func source(_ id: ProjectID) -> Endpoint<RepoMirror> { Endpoint(.get, ["projects", id.raw, "mirror", "pull"]) }
    static func pull(_ id: ProjectID) -> Endpoint<Nothing> { Endpoint(.post, ["projects", id.raw, "mirror", "pull"]) }
}
