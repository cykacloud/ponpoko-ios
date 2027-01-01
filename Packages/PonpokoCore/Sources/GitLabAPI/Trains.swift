import Foundation

// Branches that take merge requests one after another, each checked together with all before it: a paid tier's merge trains.

/// A merge request on its way into a branch, in its place among the others.
public struct TrainCar: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var mergeRequest: Passenger
    /// Who has put it there.
    public var user: User?
    public var pipeline: Pipeline?
    public var createdAt: Date
    public var mergedAt: Date?
    public var targetBranch: String
    /// idle, fresh, stale, merging, merged, skip_merged
    public var status: String
    /// Seconds from joining to being merged.
    public var duration: Int?

    public struct Passenger: Codable, Sendable, Hashable { public var id: Int; public var iid: Int; public var projectId: Int; public var title: String; public var state: String?; public var webUrl: String }
}

public extension Calls {
    /// The first to go comes first; of those that have gone, the last one.
    static func train(_ id: ProjectID, _ branch: String?, gone: Bool = false) -> Endpoint<[TrainCar]> {
        Endpoint(.get, ["projects", id.raw, "merge_trains"] + (branch.map { [$0] } ?? []), query: ["scope": gone ? "complete" : "active", "sort": gone ? "desc" : "asc"])
    }
    /// `later`: once its own pipeline has passed. The older name of it was dropped for a newer one, and a server ignores the one it doesn't know.
    static func board(_ id: ProjectID, _ iid: Int, sha: String, squash: Bool, later: Bool) -> Endpoint<Nothing> {
        var body: [String: JSON] = ["sha": .string(sha), "squash": .bool(squash)]
        if later { body["auto_merge"] = true; body["when_pipeline_succeeds"] = true }
        return Endpoint(.post, ["projects", id.raw, "merge_trains", "merge_requests", String(iid)], body: body)
    }
}

// MARK: letters

public extension Calls {
    /// Whoever writes to a project by email is this one person to GitLab.
    static let postman = "support-bot"
    static func letters(in id: ProjectID, state: String, search: String) -> Endpoint<[Issue]> {
        Endpoint(.get, ["projects", id.raw, "issues"], query: ["author_username": postman, "state": state, "scope": "all", "order_by": "updated_at", "with_labels_details": "true", "search": search.isEmpty ? nil : search])
    }

    // MARK: what has changed

    struct Changelog: Decodable, Sendable { public var notes: String }
    /// What the commits themselves say in their `Changelog:` lines, put together by the server. Without `from` it starts at the release before.
    static func changelog(_ id: ProjectID, version: String, from: String? = nil, to: String?) -> Endpoint<Changelog> {
        Endpoint(.get, ["projects", id.raw, "repository", "changelog"], query: ["version": version, "from": from, "to": to])
    }
}

public extension Calls.Changelog {
    /// Without the heading, which a release has of its own. Empty when no commit said anything.
    var words: String {
        var lines = notes.components(separatedBy: "\n")
        if lines.first?.hasPrefix("## ") == true { lines.removeFirst() }
        let text = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.contains("\n") || text.hasPrefix("#") || text.hasPrefix("-") ? text : ""
    }
}
