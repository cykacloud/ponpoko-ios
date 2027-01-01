import Foundation

// Every REST call of the app, by area; boards, milestones, wikis, snippets and epics are in Planning.swift. A screen never
// writes a path of its own.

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
    /// The one the request is signed with stops working as the new one comes.
    public static func renewToken(until day: String) -> Endpoint<TokenInfo> { Endpoint(.post, ["personal_access_tokens", "self", "rotate"], body: ["expires_at": .string(day)]) }
    public static func user(_ id: Int) -> Endpoint<User> { Endpoint(.get, ["users", String(id)]) }
    /// `after` is a day, and that day itself isn't among them.
    public static func events(of user: Int, after: String? = nil) -> Endpoint<[Event]> { Endpoint(.get, ["users", String(user), "events"], query: after.map { ["after": $0] } ?? [:]) }
    /// Between two days, neither of them included.
    public static func events(of user: Int, between after: String, and before: String) -> Endpoint<[Event]> { Endpoint(.get, ["users", String(user), "events"], query: ["after": after, "before": before]) }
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
    /// Everybody who may be asked: the project's own people and those of its groups.
    public static func members(_ id: ProjectID, search: String? = nil) -> Endpoint<[User]> {
        Endpoint(.get, ["projects", id.raw, "members", "all"], query: ["query": search, "state": "active"])
    }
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
    /// A file as it is, and not the note that stands in the repository for a big one.
    public static func raw(_ id: ProjectID, _ path: String, ref: String) -> Endpoint<Data> {
        Endpoint(.get, ["projects", id.raw, "repository", "files", path, "raw"], query: ["ref": ref, "lfs": "true"])
    }
    /// The whole repository in one file, without history.
    public static func archive(_ id: ProjectID, ref: String) -> Endpoint<Data> { Endpoint(.get, ["projects", id.raw, "repository", "archive.tar"], query: ["sha": ref]) }
    public static func branches(_ id: ProjectID, search: String? = nil) -> Endpoint<[Branch]> {
        Endpoint(.get, ["projects", id.raw, "repository", "branches"], query: ["search": search])
    }
    public static func branch(_ id: ProjectID, _ name: String) -> Endpoint<Branch> { Endpoint(.get, ["projects", id.raw, "repository", "branches", name]) }
    public static func createBranch(_ id: ProjectID, _ name: String, from ref: String) -> Endpoint<Branch> {
        Endpoint(.post, ["projects", id.raw, "repository", "branches"], body: ["branch": .string(name), "ref": .string(ref)])
    }
    public static func deleteBranch(_ id: ProjectID, _ name: String) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "repository", "branches", name]) }
    public static func tags(_ id: ProjectID, search: String? = nil) -> Endpoint<[Tag]> { Endpoint(.get, ["projects", id.raw, "repository", "tags"], query: ["search": search]) }
    public static func createTag(_ id: ProjectID, _ name: String, at ref: String, message: String?) -> Endpoint<Nothing> {
        Endpoint(.post, ["projects", id.raw, "repository", "tags"], body: ["tag_name": .string(name), "ref": .string(ref)].merging(message.map { ["message": .string($0)] } ?? [:]) { $1 })
    }
    public static func deleteTag(_ id: ProjectID, _ name: String) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "repository", "tags", name]) }
    /// What `to` has that `from` doesn't, counted from where they parted.
    /// `straight`: the two as they are, one against the other.
    public static func compare(_ id: ProjectID, from: String, to: String, straight: Bool = false) -> Endpoint<Comparison> {
        Endpoint(.get, ["projects", id.raw, "repository", "compare"], query: ["from": from, "to": to, "straight": straight ? "true" : nil])
    }
    /// The last commit two branches have in common.
    public static func root(_ id: ProjectID, of a: String, and b: String) -> Endpoint<Commit> { Endpoint(.get, ["projects", id.raw, "repository", "merge_base"], query: ["refs[]": a, "refs[]": b]) }
    /// What the merge request was after each push, the newest first.
    public static func versions(_ id: ProjectID, _ iid: Int) -> Endpoint<[MergeVersion]> { Endpoint(.get, mr(id, iid, "versions")) }
    public static func blame(_ id: ProjectID, _ path: String, ref: String) -> Endpoint<[Blame]> {
        Endpoint(.get, ["projects", id.raw, "repository", "files", path, "blame"], query: ["ref": ref])
    }
    /// The server's own reading of `.gitlab-ci.yml`, with everything it includes.
    /// `imitating` a push to a branch, the server applies the rules and says what would really run.
    public static func lint(_ id: ProjectID, _ text: String, jobs: Bool = false, imitating branch: String? = nil) -> Endpoint<Lint> {
        var body: [String: JSON] = ["content": .string(text), "include_jobs": .bool(jobs)]
        if let branch { body["dry_run"] = true; body["ref"] = .string(branch) }
        return Endpoint(.post, ["projects", id.raw, "ci", "lint"], body: body)
    }

    public static func commits(_ id: ProjectID, ref: String?, path: String? = nil) -> Endpoint<[Commit]> {
        Endpoint(.get, ["projects", id.raw, "repository", "commits"], query: ["ref_name": ref, "path": path])
    }
    public static func commit(_ id: ProjectID, _ sha: String) -> Endpoint<Commit> {
        Endpoint(.get, ["projects", id.raw, "repository", "commits", sha], query: ["stats": "true"])
    }
    /// The picture of whoever shows this email to everybody, or the one Gravatar has for it.
    public static func portrait(of email: String) -> Endpoint<Portrait> { Endpoint(.get, ["avatar"], query: ["email": email]) }
    /// The commit again on another branch, or its opposite.
    public static func carry(_ id: ProjectID, _ sha: String, to branch: String, back: Bool) -> Endpoint<Commit> {
        Endpoint(.post, ["projects", id.raw, "repository", "commits", sha, back ? "revert" : "cherry_pick"], body: ["branch": .string(branch)])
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
    /// `more` are the fields nobody has to fill in: reviewers, assignees, labels, squash.
    public static func createMergeRequest(_ id: ProjectID, from source: String, to target: String, title: String, description: String = "", _ more: [String: JSON] = [:]) -> Endpoint<MergeRequest> {
        let body: [String: JSON] = ["source_branch": .string(source), "target_branch": .string(target), "title": .string(title), "description": .string(description)]
        return Endpoint(.post, ["projects", id.raw, "merge_requests"], body: body.merging(more) { $1 })
    }
    public static func cancelAutoMerge(_ id: ProjectID, _ iid: Int) -> Endpoint<Nothing> { Endpoint(.post, mr(id, iid, "cancel_merge_when_pipeline_succeeds")) }
    public static func update(_ id: ProjectID, mr iid: Int, _ fields: [String: JSON]) -> Endpoint<MergeRequest> { Endpoint(.put, mr(id, iid), body: fields) }

    // MARK: talking

    public enum Subject: Sendable, Hashable, Codable {
        case mergeRequest(ProjectID, Int), issue(ProjectID, Int)
        /// A group's; the server wants both of its numbers, the one over the whole server first.
        case epic(String, id: Int, iid: Int)
        var path: [String] {
            switch self {
            case let .mergeRequest(p, iid): ["projects", p.raw, "merge_requests", String(iid)]
            case let .issue(p, iid): ["projects", p.raw, "issues", String(iid)]
            case let .epic(g, id, _): ["groups", g, "epics", String(id)]
            }
        }
    }

    public static func discussions(_ on: Subject) -> Endpoint<[Discussion]> { Endpoint(.get, on.path + ["discussions"]) }
    /// `inside`: read only by the people of the project.
    public static func comment(_ on: Subject, _ body: String, inside: Bool = false) -> Endpoint<Spoken<Note>> { Endpoint(.post, on.path + ["notes"], body: inside ? ["body": .string(body), "internal": true] : ["body": .string(body)]) }
    public static func discuss(_ on: Subject, _ body: String, at position: Position?) -> Endpoint<Spoken<Discussion>> {
        Endpoint(.post, on.path + ["discussions"], body: position.map { ["body": .string(body), "position": $0.json] } ?? ["body": .string(body)])
    }
    public static func reply(_ on: Subject, _ discussion: String, _ body: String) -> Endpoint<Spoken<Note>> {
        Endpoint(.post, on.path + ["discussions", discussion, "notes"], body: ["body": .string(body)])
    }
    public static func edit(_ on: Subject, note: Int, _ body: String) -> Endpoint<Note> { Endpoint(.put, on.path + ["notes", String(note)], body: ["body": .string(body)]) }
    public static func delete(_ on: Subject, note: Int) -> Endpoint<Nothing> { Endpoint(.delete, on.path + ["notes", String(note)]) }
    public static func resolve(_ on: Subject, _ discussion: String, _ yes: Bool) -> Endpoint<Nothing> {
        Endpoint(.put, on.path + ["discussions", discussion], body: ["resolved": .bool(yes)])
    }
    public static func reactions(_ on: Subject) -> Endpoint<[Reaction]> {
        // here an epic goes by its number in the group
        if case let .epic(g, _, iid) = on { return Endpoint(.get, ["groups", g, "epics", String(iid), "award_emoji"]) }
        return Endpoint(.get, on.path + ["award_emoji"])
    }
    public struct Rendered: Decodable, Sendable { public var html: String }
    /// A text as GitLab itself draws it: what it does with a server of diagrams is seen only there.
    public static func rendered(_ text: String, in project: String?) -> Endpoint<Rendered> {
        Endpoint(.post, ["markdown"], body: ["text": .string(text), "gfm": .bool(true)].merging(project.map { ["project": .string($0)] } ?? [:]) { a, _ in a })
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
        /// `seen` is the commit that last touched the file when it was read: the server refuses to write over a later one.
        case create(String, text: String), update(String, text: String, seen: String? = nil), delete(String, seen: String? = nil), move(from: String, to: String, text: String? = nil, seen: String? = nil)
        var json: JSON {
            var out: [String: JSON]
            let last: String?
            switch self {
            case let .create(path, text): (out, last) = (["action": "create", "file_path": .string(path), "content": .string(text)], nil)
            case let .update(path, text, seen): (out, last) = (["action": "update", "file_path": .string(path), "content": .string(text)], seen)
            case let .delete(path, seen): (out, last) = (["action": "delete", "file_path": .string(path)], seen)
            case let .move(from, to, text, seen):
                (out, last) = (["action": "move", "file_path": .string(to), "previous_path": .string(from)], seen)
                if let text { out["content"] = .string(text) }
            }
            if let last { out["last_commit_id"] = .string(last) }
            return .map(out)
        }
    }
    /// Several files in one commit. `from` makes the branch out of another one first.
    public static func commit(_ id: ProjectID, on branch: String, from start: String? = nil, _ message: String, _ changes: [Change]) -> Endpoint<Commit> {
        var body: [String: JSON] = ["branch": .string(branch), "commit_message": .string(message), "actions": .list(changes.map(\.json))]
        if let start { body["start_branch"] = .string(start) }
        return Endpoint(.post, ["projects", id.raw, "repository", "commits"], body: body)
    }

    // MARK: issues

    /// A list of one: only lists bring the labels' colours.
    public static func issue(_ id: ProjectID, _ iid: Int) -> Endpoint<[Issue]> {
        Endpoint(.get, ["projects", id.raw, "issues"], query: ["iids[]": String(iid), "with_labels_details": "true", "scope": "all"])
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
