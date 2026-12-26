import Foundation

// Every REST call of the app, by area. A screen never writes a path of its own.

/// A project is named by its number or its whole path: GitLab takes either.
public struct ProjectID: Sendable, Hashable, Codable, ExpressibleByStringLiteral, ExpressibleByIntegerLiteral {
    public let raw: String
    public init(_ id: Int) { raw = String(id) }
    public init(path: String) { raw = path }
    public init(stringLiteral value: String) { raw = value }
    public init(integerLiteral value: Int) { raw = String(value) }
}

public enum Calls {
    // MARK: the instance and the person

    public static var metadata: Endpoint<Metadata> { Endpoint(.get, ["metadata"]) }
    public static var version: Endpoint<Metadata> { Endpoint(.get, ["version"]) }
    public static var me: Endpoint<User> { Endpoint(.get, ["user"]) }
    public static var token: Endpoint<TokenInfo> { Endpoint(.get, ["personal_access_tokens", "self"]) }
    public static func user(_ id: Int) -> Endpoint<User> { Endpoint(.get, ["users", String(id)]) }
    public static func events(of user: Int) -> Endpoint<[Event]> { Endpoint(.get, ["users", String(user), "events"]) }
    public static var events: Endpoint<[Event]> { Endpoint(.get, ["events"], query: ["scope": "all"]) }

    // MARK: to-dos

    public static func todos(done: Bool = false) -> Endpoint<[Todo]> { Endpoint(.get, ["todos"], query: ["state": done ? "done" : "pending"]) }
    public static func done(todo id: Int) -> Endpoint<Nothing> { Endpoint(.post, ["todos", String(id), "mark_as_done"]) }
    public static var allTodosDone: Endpoint<Nothing> { Endpoint(.post, ["todos", "mark_as_done"]) }

    // MARK: projects and groups

    public enum ProjectList: String, Sendable, CaseIterable { case mine, starred, all }

    public static func projects(_ list: ProjectList, search: String? = nil) -> Endpoint<[Project]> {
        Endpoint(.get, ["projects"], query: [
            "membership": list == .mine ? "true" : nil, "starred": list == .starred ? "true" : nil, "order_by": "last_activity_at",
            "search": search, "search_namespaces": search == nil ? nil : "true", "archived": list == .all ? nil : "false",
        ])
    }

    public static func project(_ id: ProjectID) -> Endpoint<Project> { Endpoint(.get, ["projects", id.raw]) }
    public static func star(_ id: ProjectID, _ on: Bool) -> Endpoint<Nothing> { Endpoint(.post, ["projects", id.raw, on ? "star" : "unstar"]) }
    public static func events(in id: ProjectID) -> Endpoint<[Event]> { Endpoint(.get, ["projects", id.raw, "events"]) }
    public static func groups(search: String? = nil) -> Endpoint<[Group]> {
        Endpoint(.get, ["groups"], query: ["top_level_only": search == nil ? "true" : nil, "search": search, "order_by": "name", "min_access_level": search == nil ? "10" : nil])
    }
    public static func subgroups(_ id: Int) -> Endpoint<[Group]> { Endpoint(.get, ["groups", String(id), "subgroups"]) }
    public static func projects(group id: Int) -> Endpoint<[Project]> {
        Endpoint(.get, ["groups", String(id), "projects"], query: ["order_by": "last_activity_at", "archived": "false"])
    }

    // MARK: the repository

    public static func tree(_ id: ProjectID, path: String, ref: String?) -> Endpoint<[TreeItem]> {
        Endpoint(.get, ["projects", id.raw, "repository", "tree"], query: ["path": path.isEmpty ? nil : path, "ref": ref])
    }
    public static func file(_ id: ProjectID, _ path: String, ref: String) -> Endpoint<RepositoryFile> {
        Endpoint(.get, ["projects", id.raw, "repository", "files", path], query: ["ref": ref])
    }
    public static func branches(_ id: ProjectID, search: String? = nil) -> Endpoint<[Branch]> {
        Endpoint(.get, ["projects", id.raw, "repository", "branches"], query: ["search": search])
    }
    public static func commits(_ id: ProjectID, ref: String?, path: String? = nil) -> Endpoint<[Commit]> {
        Endpoint(.get, ["projects", id.raw, "repository", "commits"], query: ["ref_name": ref, "path": path])
    }
    public static func commit(_ id: ProjectID, _ sha: String) -> Endpoint<Commit> {
        Endpoint(.get, ["projects", id.raw, "repository", "commits", sha], query: ["stats": "true"])
    }
    public static func diff(_ id: ProjectID, commit sha: String) -> Endpoint<[DiffFile]> { Endpoint(.get, ["projects", id.raw, "repository", "commits", sha, "diff"]) }

    // MARK: merge requests

    public enum Scope: String, Sendable { case assigned = "assigned_to_me", created = "created_by_me", all }

    public static func mergeRequests(_ scope: Scope, state: String = "opened") -> Endpoint<[MergeRequest]> {
        Endpoint(.get, ["merge_requests"], query: ["scope": scope.rawValue, "state": state, "order_by": "updated_at", "with_labels_details": "true"])
    }
    public static func toReview(by username: String) -> Endpoint<[MergeRequest]> {
        Endpoint(.get, ["merge_requests"], query: ["scope": "all", "reviewer_username": username, "state": "opened", "order_by": "updated_at", "with_labels_details": "true"])
    }
    public static func mergeRequests(in id: ProjectID, state: String, search: String? = nil) -> Endpoint<[MergeRequest]> {
        Endpoint(.get, ["projects", id.raw, "merge_requests"], query: ["state": state, "order_by": "updated_at", "with_labels_details": "true", "search": search])
    }

    private static func mr(_ id: ProjectID, _ iid: Int, _ rest: String...) -> [String] { ["projects", id.raw, "merge_requests", String(iid)] + rest }

    public static func mergeRequest(_ id: ProjectID, _ iid: Int) -> Endpoint<MergeRequest> {
        Endpoint(.get, mr(id, iid), query: ["include_diverged_commits_count": "true", "include_rebase_in_progress": "true"])
    }
    /// Labels come as bare names from the call above; this one brings their colours.
    public static func labels(_ id: ProjectID) -> Endpoint<[Label]> { Endpoint(.get, ["projects", id.raw, "labels"]) }
    public static func diffs(_ id: ProjectID, _ iid: Int) -> Endpoint<[DiffFile]> { Endpoint(.get, mr(id, iid, "diffs")) }
    public static func commits(_ id: ProjectID, mr iid: Int) -> Endpoint<[Commit]> { Endpoint(.get, mr(id, iid, "commits")) }
    public static func pipelines(_ id: ProjectID, mr iid: Int) -> Endpoint<[Pipeline]> { Endpoint(.get, mr(id, iid, "pipelines")) }
    public static func approvals(_ id: ProjectID, _ iid: Int) -> Endpoint<Approvals> { Endpoint(.get, mr(id, iid, "approvals")) }
    public static func approve(_ id: ProjectID, _ iid: Int, sha: String?) -> Endpoint<Nothing> {
        Endpoint(.post, mr(id, iid, "approve"), body: sha.map { ["sha": .string($0)] } ?? [:])
    }
    public static func unapprove(_ id: ProjectID, _ iid: Int) -> Endpoint<Nothing> { Endpoint(.post, mr(id, iid, "unapprove")) }
    public static func rebase(_ id: ProjectID, _ iid: Int) -> Endpoint<Nothing> { Endpoint(.put, mr(id, iid, "rebase")) }

    /// `sha` is what the person has looked at: GitLab refuses when something was pushed since.
    public static func merge(_ id: ProjectID, _ iid: Int, sha: String, squash: Bool, removeBranch: Bool, whenPipelineSucceeds: Bool) -> Endpoint<Nothing> {
        var body: [String: JSON] = ["sha": .string(sha), "squash": .bool(squash), "should_remove_source_branch": .bool(removeBranch)]
        // `auto_merge` replaced the older name in 17.11; a server ignores the one it doesn't know
        if whenPipelineSucceeds { body["auto_merge"] = true; body["merge_when_pipeline_succeeds"] = true }
        return Endpoint(.put, mr(id, iid, "merge"), body: body)
    }
    public static func createMergeRequest(_ id: ProjectID, from source: String, to target: String, title: String, description: String = "") -> Endpoint<MergeRequest> {
        Endpoint(.post, ["projects", id.raw, "merge_requests"], body: ["source_branch": .string(source), "target_branch": .string(target), "title": .string(title), "description": .string(description)])
    }
    public static func cancelAutoMerge(_ id: ProjectID, _ iid: Int) -> Endpoint<Nothing> { Endpoint(.post, mr(id, iid, "cancel_merge_when_pipeline_succeeds")) }
    public static func update(_ id: ProjectID, mr iid: Int, _ fields: [String: JSON]) -> Endpoint<MergeRequest> { Endpoint(.put, mr(id, iid), body: fields) }

    // MARK: talking

    public enum Subject: Sendable, Hashable, Codable {
        case mergeRequest(ProjectID, Int), issue(ProjectID, Int)
        var path: [String] {
            switch self {
            case let .mergeRequest(p, iid): ["projects", p.raw, "merge_requests", String(iid)]
            case let .issue(p, iid): ["projects", p.raw, "issues", String(iid)]
            }
        }
    }

    public static func discussions(_ on: Subject) -> Endpoint<[Discussion]> { Endpoint(.get, on.path + ["discussions"]) }
    public static func comment(_ on: Subject, _ body: String) -> Endpoint<Note> { Endpoint(.post, on.path + ["notes"], body: ["body": .string(body)]) }
    public static func discuss(_ on: Subject, _ body: String, at position: Position?) -> Endpoint<Discussion> {
        Endpoint(.post, on.path + ["discussions"], body: position.map { ["body": .string(body), "position": $0.json] } ?? ["body": .string(body)])
    }
    public static func reply(_ on: Subject, _ discussion: String, _ body: String) -> Endpoint<Note> {
        Endpoint(.post, on.path + ["discussions", discussion, "notes"], body: ["body": .string(body)])
    }
    public static func edit(_ on: Subject, note: Int, _ body: String) -> Endpoint<Note> { Endpoint(.put, on.path + ["notes", String(note)], body: ["body": .string(body)]) }
    public static func delete(_ on: Subject, note: Int) -> Endpoint<Nothing> { Endpoint(.delete, on.path + ["notes", String(note)]) }
    public static func resolve(_ on: Subject, _ discussion: String, _ yes: Bool) -> Endpoint<Nothing> {
        Endpoint(.put, on.path + ["discussions", discussion], body: ["resolved": .bool(yes)])
    }
    public static func apply(suggestion id: Int) -> Endpoint<Nothing> { Endpoint(.put, ["suggestions", String(id), "apply"]) }

    // a review nobody sees until it is sent
    public static func drafts(_ id: ProjectID, _ iid: Int) -> Endpoint<[DraftNote]> { Endpoint(.get, mr(id, iid, "draft_notes")) }
    public static func draft(_ id: ProjectID, _ iid: Int, _ body: String, at position: Position?, replyTo discussion: String?) -> Endpoint<DraftNote> {
        var fields: [String: JSON] = ["note": .string(body)]
        if let position { fields["position"] = position.json }
        if let discussion { fields["in_reply_to_discussion_id"] = .string(discussion) }
        return Endpoint(.post, mr(id, iid, "draft_notes"), body: fields)
    }
    public static func dropDraft(_ id: ProjectID, _ iid: Int, _ draft: Int) -> Endpoint<Nothing> { Endpoint(.delete, mr(id, iid, "draft_notes", String(draft))) }
    public static func sendDrafts(_ id: ProjectID, _ iid: Int) -> Endpoint<Nothing> { Endpoint(.post, mr(id, iid, "draft_notes", "bulk_publish")) }

    // MARK: writing code

    public enum Change: Sendable, Hashable {
        case create(String, text: String), update(String, text: String), delete(String), move(from: String, to: String)
        var json: JSON {
            switch self {
            case let .create(path, text): ["action": "create", "file_path": .string(path), "content": .string(text)]
            case let .update(path, text): ["action": "update", "file_path": .string(path), "content": .string(text)]
            case let .delete(path): ["action": "delete", "file_path": .string(path)]
            case let .move(from, to): ["action": "move", "file_path": .string(to), "previous_path": .string(from)]
            }
        }
    }
    /// Several files in one commit. `from` makes the branch out of another one first.
    public static func commit(_ id: ProjectID, on branch: String, from start: String? = nil, _ message: String, _ changes: [Change]) -> Endpoint<Commit> {
        var body: [String: JSON] = ["branch": .string(branch), "commit_message": .string(message), "actions": .list(changes.map(\.json))]
        if let start { body["start_branch"] = .string(start) }
        return Endpoint(.post, ["projects", id.raw, "repository", "commits"], body: body)
    }

    // MARK: issues

    public static func issues(_ scope: Scope, state: String = "opened") -> Endpoint<[Issue]> {
        Endpoint(.get, ["issues"], query: ["scope": scope.rawValue, "state": state, "order_by": "updated_at", "with_labels_details": "true"])
    }
    public static func issues(in id: ProjectID, state: String, search: String? = nil) -> Endpoint<[Issue]> {
        Endpoint(.get, ["projects", id.raw, "issues"], query: ["state": state, "order_by": "updated_at", "with_labels_details": "true", "search": search])
    }
    /// A list of one: only lists bring the labels' colours.
    public static func issue(_ id: ProjectID, _ iid: Int) -> Endpoint<[Issue]> {
        Endpoint(.get, ["projects", id.raw, "issues"], query: ["iids[]": String(iid), "with_labels_details": "true", "scope": "all"])
    }
    public static func createIssue(_ id: ProjectID, title: String, description: String) -> Endpoint<Nothing> {
        Endpoint(.post, ["projects", id.raw, "issues"], body: ["title": .string(title), "description": .string(description)])
    }
    public static func update(_ id: ProjectID, issue iid: Int, _ fields: [String: JSON]) -> Endpoint<Nothing> {
        Endpoint(.put, ["projects", id.raw, "issues", String(iid)], body: fields)
    }

    // MARK: pipelines

    public static func pipelines(_ id: ProjectID, ref: String? = nil, status: String? = nil) -> Endpoint<[Pipeline]> {
        Endpoint(.get, ["projects", id.raw, "pipelines"], query: ["ref": ref, "status": status])
    }
    public static func pipeline(_ id: ProjectID, _ number: Int) -> Endpoint<Pipeline> { Endpoint(.get, ["projects", id.raw, "pipelines", String(number)]) }
    public static func jobs(_ id: ProjectID, pipeline: Int) -> Endpoint<[Job]> {
        Endpoint(.get, ["projects", id.raw, "pipelines", String(pipeline), "jobs"], query: ["include_retried": "false"])
    }
    public static func retry(_ id: ProjectID, pipeline: Int) -> Endpoint<Nothing> { Endpoint(.post, ["projects", id.raw, "pipelines", String(pipeline), "retry"]) }
    public static func cancel(_ id: ProjectID, pipeline: Int) -> Endpoint<Nothing> { Endpoint(.post, ["projects", id.raw, "pipelines", String(pipeline), "cancel"]) }
    public static func run(_ id: ProjectID, ref: String, variables: [(String, String)] = []) -> Endpoint<Pipeline> {
        Endpoint(.post, ["projects", id.raw, "pipeline"], body: ["ref": .string(ref), "variables": variablesJSON(variables)])
    }
    public static func job(_ id: ProjectID, _ number: Int) -> Endpoint<Job> { Endpoint(.get, ["projects", id.raw, "jobs", String(number)]) }
    public static func log(_ id: ProjectID, job: Int) -> Endpoint<String> { Endpoint(.get, ["projects", id.raw, "jobs", String(job), "trace"]) }
    public static func artifacts(_ id: ProjectID, job: Int) -> Endpoint<Data> { Endpoint(.get, ["projects", id.raw, "jobs", String(job), "artifacts"]) }

    public enum JobAction: String, Sendable { case play, retry, cancel }
    public static func act(_ id: ProjectID, job: Int, _ action: JobAction, variables: [(String, String)] = []) -> Endpoint<Job> {
        Endpoint(.post, ["projects", id.raw, "jobs", String(job), action.rawValue],
                 body: action == .play && !variables.isEmpty ? ["job_variables_attributes": variablesJSON(variables)] : nil)
    }
    private static func variablesJSON(_ v: [(String, String)]) -> JSON { .list(v.map { .map(["key": .string($0.0), "value": .string($0.1)]) }) }

    // MARK: search

    public static func search<A>(_ text: String, scope: String, in project: ProjectID? = nil) -> Endpoint<[A]> {
        Endpoint(.get, (project.map { ["projects", $0.raw] } ?? []) + ["search"], query: ["scope": scope, "search": text])
    }
}
