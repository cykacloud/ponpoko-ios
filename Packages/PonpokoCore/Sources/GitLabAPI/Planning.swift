import Foundation

// Boards, milestones, wikis, snippets and epics: what a project and a group both have.

/// A project or a group: either has issues, boards, milestones and a wiki of its own.
public enum Space: Sendable, Hashable, Codable {
    case project(ProjectID)
    case group(String)
    /// The whole GitLab, for those who run it.
    case instance

    var path: [String] { switch self { case let .project(id): ["projects", id.raw]; case let .group(path): ["groups", path]; case .instance: [] } }
    public var raw: String { switch self { case let .project(id): id.raw; case let .group(path): path; case .instance: "" } }
    public var project: ProjectID? { if case let .project(id) = self { id } else { nil } }
    public var isGroup: Bool { if case .group = self { true } else { false } }
    /// What GraphQL calls it.
    var field: String { isGroup ? "group" : "project" }
    /// What it is kept under on the device.
    public var key: String { switch self { case let .project(id): id.raw; case let .group(path): "group " + path; case .instance: "instance" } }
}

/// What a list of issues or of merge requests is narrowed to, and how it is sorted.
public struct IssueFilter: Codable, Sendable, Hashable {
    public enum Order: String, Codable, Sendable, CaseIterable { case updated = "updated_at", created = "created_at", due = "due_date", priority, popularity, title }
    public enum Whose: Codable, Sendable, Hashable { case nobody, anybody, user(User) }
    /// Iterations are of a paid tier.
    public enum When: Codable, Sendable, Hashable { case none, any, current, one(Iteration) }

    /// opened, closed, all
    public var state: String
    public var search = ""
    public var order = Order.updated
    /// The other way round: the oldest first, the least popular first.
    public var turned = false
    public var labels: [String] = []
    public var assignee: Whose?
    public var author: User?
    /// A title, or one of GitLab's own words: `None`, `Any`.
    public var milestone: String?
    public var iteration: When?
    public var confidential = false
    /// issue, incident, task; nil is all of them.
    public var type: String?
    // only merge requests have these
    public var reviewer: Whose?
    public var draft: Bool?
    /// The branch they go into.
    public var target: String?

    public init(state: String = "opened") { self.state = state }

    /// How many conditions stand besides the state and the words.
    public var count: Int { labels.count + (assignee == nil ? 0 : 1) + (author == nil ? 0 : 1) + (milestone == nil ? 0 : 1) + (iteration == nil ? 0 : 1) + (confidential ? 1 : 0) + (type == nil ? 0 : 1) + (reviewer == nil ? 0 : 1) + (draft == nil ? 0 : 1) + (target == nil ? 0 : 1) }
    public var isPlain: Bool { count == 0 && order == .updated && !turned }

    /// Dates and names go up or down differently: the first page is what a person wants first.
    var goesUp: Bool { (order == .due || order == .title) != turned }

    func added(to endpoint: Endpoint<[Issue]>) -> Endpoint<[Issue]> {
        var name: String?, nobody: String?
        switch assignee { case .nobody: nobody = "None"; case .anybody: nobody = "Any"; case let .user(u): name = u.username; case nil: break }
        let turn: String? = switch iteration { case .none?: "None"; case .any: "Any"; case .current: "Current"; case let .one(i): String(i.id); case nil: nil }
        return endpoint.with([
            "state": state, "order_by": order.rawValue, "sort": goesUp ? "asc" : "desc", "with_labels_details": "true", "search": search.isEmpty ? nil : search,
            "labels": labels.isEmpty ? nil : labels.joined(separator: ","), "assignee_username[]": name, "assignee_id": nobody, "author_username": author?.username,
            "milestone": milestone, "iteration_id": turn, "confidential": confidential ? "true" : nil, "issue_type": type,
        ])
    }

    /// The same for a board's column, which has no order but its own.
    var board: JSON {
        var out: [String: JSON] = [:]
        if !search.isEmpty { out["search"] = .string(search) }
        if !labels.isEmpty { out["labelName"] = .list(labels.map(JSON.string)) }
        if let author { out["authorUsername"] = .string(author.username) }
        switch assignee { case .nobody: out["assigneeWildcardId"] = "NONE"; case .anybody: out["assigneeWildcardId"] = "ANY"; case let .user(u): out["assigneeUsername"] = .string(u.username); case nil: break }
        switch milestone { case "None": out["milestoneWildcardId"] = "NONE"; case "Any": out["milestoneWildcardId"] = "ANY"; case let title?: out["milestoneTitle"] = .string(title); case nil: break }
        switch iteration { case .none?: out["iterationWildcardId"] = "NONE"; case .any: out["iterationWildcardId"] = "ANY"; case .current: out["iterationWildcardId"] = "CURRENT"; case let .one(i): out["iterationId"] = .list([.string("gid://gitlab/Iteration/\(i.id)")]); case nil: break }
        if confidential { out["confidential"] = true }
        if let type { out["types"] = .list([.string(type.uppercased())]) }
        return .map(out)
    }
}

/// Another issue this one has to do with.
public struct LinkedIssue: Codable, Sendable, Hashable, Identifiable {
    public var issue: Issue
    public var linkId: Int
    /// relates_to, blocks, is_blocked_by
    public var type: String
    public var id: Int { linkId }

    enum CodingKeys: String, CodingKey { case issueLinkId, linkType }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        issue = try Issue(from: decoder)
        linkId = try c.decode(Int.self, forKey: .issueLinkId)
        type = try c.decodeIfPresent(String.self, forKey: .linkType) ?? "relates_to"
    }
    public func encode(to encoder: any Encoder) throws {
        try issue.encode(to: encoder)
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(linkId, forKey: .issueLinkId)
        try c.encode(type, forKey: .linkType)
    }
}

/// An issue among its own: what it is a part of, and the parts of it.
public struct Family: Codable, Sendable, Hashable {
    /// What GraphQL calls the thing itself.
    public var id: String
    public var parent: Member?
    public var children: [Member]
    /// What a new part would be, when the server has such a kind.
    public var taskType: String?
    /// A part of what is only for the project's own people is for them too.
    public var confidential: Bool?

    public struct Member: Codable, Sendable, Hashable, Identifiable {
        public var id: String
        public var iid: Int
        public var title: String
        public var open: Bool
        /// Issue, Task, Epic…
        public var type: String
        public var webUrl: String?
    }
}

public struct Template: Codable, Sendable, Hashable, Identifiable {
    public enum Kind: String, Sendable { case issues, mergeRequests = "merge_requests" }
    public var key: String?
    public var name: String
    public var content: String?
    public var id: String { key ?? name }
    /// The one GitLab takes by itself when nobody has chosen another.
    public var isDefault: Bool { name.lowercased() == "default" }

    /// A template of a merge request may name what is merged. GitLab fills that in on its own page and not for the API.
    public static func filled(_ text: String, from source: String, to target: String, _ commits: [Commit]) -> String {
        guard text.contains("%{") else { return text }
        func whole(_ c: Commit) -> String { (c.message ?? c.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        func rest(_ c: Commit) -> String { whole(c).split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).dropFirst().joined().trimmingCharacters(in: .whitespacesAndNewlines) }
        let first = commits.first, long = commits.first { whole($0).contains("\n") } ?? first
        let words = ["source_branch": source, "target_branch": target, "first_commit": first.map(whole) ?? "", "first_multiline_commit": long.map(whole) ?? "",
                     "first_multiline_commit_description": long.map(rest) ?? "", "all_commits": commits.map { "* " + whole($0).replacing("\n", with: "\n  ") }.joined(separator: "\n\n")]
        return words.reduce(text) { $0.replacing("%{\($1.key)}", with: $1.value) }
    }
}

/// A field that a server without the right tier leaves out altogether: an empty one can be filled in, a missing one can't.
public struct Known<Value: Codable & Sendable & Hashable>: Codable, Sendable, Hashable {
    public var isThere: Bool
    public var value: Value?
    public init(_ value: Value? = nil, isThere: Bool = false) { self.value = value; self.isThere = isThere || value != nil }
}
extension KeyedDecodingContainer {
    func decode<V>(_ type: Known<V>.Type, forKey key: Key) throws -> Known<V> { try Known(decodeIfPresent(V.self, forKey: key), isThere: contains(key)) }
}
extension KeyedEncodingContainer {
    mutating func encode<V>(_ value: Known<V>, forKey key: Key) throws { if value.isThere { try encode(value.value, forKey: key) } }
}

public struct Statistics: Codable, Sendable, Hashable {
    public struct Inside: Codable, Sendable, Hashable { public var counts: Counts }
    public struct Counts: Codable, Sendable, Hashable { public var all: Int; public var closed: Int; public var opened: Int }
    public var statistics: Inside
}

// MARK: boards

public struct Board: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var name: String
    public var columns: [Column]

    public struct Column: Codable, Sendable, Hashable, Identifiable {
        /// GraphQL's whole name of it.
        public var id: String
        /// backlog, label, assignee, milestone, iteration, status, closed
        public var type: String
        public var title: String
        public var color: String?
        public var count: Int
        public var number: Int { Graph.number(id) }
        /// Made by a person, and can be taken away.
        public var own: Bool { type != "backlog" && type != "closed" }
    }
}

// MARK: wikis

public struct WikiPage: Codable, Sendable, Hashable, Identifiable {
    /// The way to it, with folders: `guide/start`.
    public var slug: String
    public var title: String
    /// markdown, rdoc, asciidoc, org
    public var format: String?
    public var content: String?
    public var id: String { slug }
    public var folder: String { slug.split(separator: "/").dropLast().joined(separator: "/") }

    public init(slug: String, title: String, format: String? = "markdown", content: String? = nil) { self.slug = slug; self.title = title; self.format = format; self.content = content }
}

// MARK: snippets

public struct Snippet: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var title: String
    public var description: String?
    public var visibility: String?
    public var author: User?
    public var createdAt: Date?
    public var updatedAt: Date?
    public var projectId: Int?
    public var webUrl: String
    public var fileName: String?
    public var files: [File]?

    public struct File: Codable, Sendable, Hashable, Identifiable {
        public var path: String
        public var rawUrl: String?
        public var id: String { path }
        /// The address of a file has the branch it is on.
        var ref: String {
            guard let rawUrl, let found = rawUrl.range(of: "/raw/") else { return "main" }
            return rawUrl[found.upperBound...].split(separator: "/").first.map(String.init) ?? "main"
        }
    }
    /// One made long ago has a single file without a list.
    public var parts: [File] { files?.isEmpty == false ? files! : [File(path: fileName ?? "snippet.txt")] }

    public enum Change: Sendable, Hashable {
        case create(String, String), update(String, String), delete(String), move(from: String, to: String, String)
        var json: JSON {
            switch self {
            case let .create(path, text): ["action": "create", "file_path": .string(path), "content": .string(text)]
            case let .update(path, text): ["action": "update", "file_path": .string(path), "content": .string(text)]
            case let .delete(path): ["action": "delete", "file_path": .string(path)]
            case let .move(from, to, text): ["action": "move", "previous_path": .string(from), "file_path": .string(to), "content": .string(text)]
            }
        }
    }
}

// MARK: epics

public struct Epic: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var iid: Int
    public var groupId: Int
    public var parentId: Int?
    public var parentIid: Int?
    public var title: String
    public var description: String?
    public var state: String
    public var confidential: Bool?
    public var author: User?
    public var startDate: String?
    public var dueDate: String?
    public var labels: [Label]?
    public var createdAt: Date
    public var updatedAt: Date?
    public var webUrl: String
    public var references: References?
    public var color: String?

    /// `group/subgroup`, where it lives: a group's list has those of its subgroups too.
    public var group: String? { references?.full?.split(separator: "&").first.map(String.init) }
}

// MARK: calls

public extension Calls {
    // MARK: issues, wherever they are

    static func issues(_ scope: Scope, _ filter: IssueFilter) -> Endpoint<[Issue]> { filter.added(to: Endpoint(.get, ["issues"], query: ["scope": scope.rawValue])) }
    static func issues(in space: Space, _ filter: IssueFilter) -> Endpoint<[Issue]> { filter.added(to: Endpoint(.get, space.path + ["issues"])) }
    static func issueCounts(in space: Space, milestone: String? = nil) -> Endpoint<Statistics> { Endpoint(.get, space.path + ["issues_statistics"], query: ["milestone": milestone]) }
    /// Everything under a group, its subgroups' projects too.
    static func projects(under group: String, search: String? = nil) -> Endpoint<[Project]> {
        Endpoint(.get, ["groups", group, "projects"], query: ["include_subgroups": "true", "search": search, "order_by": "last_activity_at", "archived": "false"])
    }
    /// Texts a project offers for a new issue.
    static func templates(_ id: ProjectID, of kind: Template.Kind = .issues) -> Endpoint<[Template]> { Endpoint(.get, ["projects", id.raw, "templates", kind.rawValue]) }
    static func template(_ id: ProjectID, _ key: String, of kind: Template.Kind = .issues) -> Endpoint<Template> { Endpoint(.get, ["projects", id.raw, "templates", kind.rawValue, key]) }
    static func labels(in space: Space) -> Endpoint<[Label]> { Endpoint(.get, space.path + ["labels"]) }
    static func members(in space: Space, search: String? = nil) -> Endpoint<[User]> { Endpoint(.get, space.path + ["members", "all"], query: ["query": search, "state": "active"]) }

    private static func issuePath(_ id: ProjectID, _ iid: Int, _ rest: String...) -> [String] { ["projects", id.raw, "issues", String(iid)] + rest }

    /// `more` are the fields nobody has to fill in: assignees, labels, milestone, due date.
    static func createIssue(_ id: ProjectID, title: String, description: String, _ more: [String: JSON]) -> Endpoint<Issue> {
        Endpoint(.post, ["projects", id.raw, "issues"], body: (["title": .string(title), "description": .string(description)] as [String: JSON]).merging(more) { $1 })
    }
    static func delete(_ id: ProjectID, issue iid: Int) -> Endpoint<Nothing> { Endpoint(.delete, issuePath(id, iid)) }
    static func move(_ id: ProjectID, issue iid: Int, to project: Int) -> Endpoint<Issue> { Endpoint(.post, issuePath(id, iid, "move"), body: ["to_project_id": .int(project)]) }
    static func subscribe(_ id: ProjectID, issue iid: Int, _ on: Bool) -> Endpoint<Nothing> { Endpoint(.post, issuePath(id, iid, on ? "subscribe" : "unsubscribe")) }
    static func todo(_ id: ProjectID, issue iid: Int) -> Endpoint<Nothing> { Endpoint(.post, issuePath(id, iid, "todo")) }
    static func links(_ id: ProjectID, issue iid: Int) -> Endpoint<[LinkedIssue]> { Endpoint(.get, issuePath(id, iid, "links")) }
    /// `type`: relates_to, blocks, is_blocked_by. The last two need a paid tier.
    static func link(_ id: ProjectID, issue iid: Int, to project: String, _ other: Int, type: String = "relates_to") -> Endpoint<Nothing> {
        Endpoint(.post, issuePath(id, iid, "links"), body: ["target_project_id": .string(project), "target_issue_iid": .string(String(other)), "link_type": .string(type)])
    }
    static func unlink(_ id: ProjectID, issue iid: Int, _ link: Int) -> Endpoint<Nothing> { Endpoint(.delete, issuePath(id, iid, "links", String(link))) }
    static func mergeRequests(_ id: ProjectID, issue iid: Int) -> Endpoint<[MergeRequest]> { Endpoint(.get, issuePath(id, iid, "related_merge_requests")) }

    /// Time as GitLab writes it: `1h 30m`, `2d`.
    static func estimate(_ id: ProjectID, issue iid: Int, _ time: String?) -> Endpoint<TimeStats> {
        time.map { Endpoint(.post, issuePath(id, iid, "time_estimate"), body: ["duration": .string($0)]) } ?? Endpoint(.post, issuePath(id, iid, "reset_time_estimate"))
    }
    static func spend(_ id: ProjectID, issue iid: Int, _ time: String?) -> Endpoint<TimeStats> {
        time.map { Endpoint(.post, issuePath(id, iid, "add_spent_time"), body: ["duration": .string($0)]) } ?? Endpoint(.post, issuePath(id, iid, "reset_spent_time"))
    }

    // MARK: milestones

    static func milestones(in space: Space, state: String? = "active", search: String? = nil) -> Endpoint<[Milestone]> {
        Endpoint(.get, space.path + ["milestones"], query: ["state": state, "search": search, "include_ancestors": "true"])
    }
    /// A list of one: an address has the milestone's number inside its project, and the server wants the other one.
    static func milestone(in space: Space, _ iid: Int) -> Endpoint<[Milestone]> { Endpoint(.get, space.path + ["milestones"], query: ["iids[]": String(iid)]) }
    static func createMilestone(in space: Space, _ fields: [String: JSON]) -> Endpoint<Milestone> { Endpoint(.post, space.path + ["milestones"], body: fields) }
    static func update(in space: Space, milestone id: Int, _ fields: [String: JSON]) -> Endpoint<Milestone> { Endpoint(.put, space.path + ["milestones", String(id)], body: fields) }
    static func delete(in space: Space, milestone id: Int) -> Endpoint<Nothing> { Endpoint(.delete, space.path + ["milestones", String(id)]) }
    static func mergeRequests(in space: Space, state: String, search: String?) -> Endpoint<[MergeRequest]> {
        Endpoint(.get, space.path + ["merge_requests"], query: ["state": state, "scope": "all", "order_by": "updated_at", "with_labels_details": "true", "search": search])
    }
    static func mergeRequests(in space: Space, milestone title: String) -> Endpoint<[MergeRequest]> {
        Endpoint(.get, space.path + ["merge_requests"], query: ["milestone": title, "state": "all", "scope": "all", "order_by": "updated_at", "with_labels_details": "true"])
    }

    // MARK: wikis

    static func wiki(_ space: Space) -> Endpoint<[WikiPage]> { Endpoint(.get, space.path + ["wikis"]) }
    /// `drawn`: a page in a language the app doesn't read comes as the server draws it.
    static func wiki(_ space: Space, _ slug: String, drawn: Bool = false) -> Endpoint<WikiPage> { Endpoint(.get, space.path + ["wikis", slug], query: ["render_html": drawn ? "true" : nil]) }
    /// The title is the way to the page too: `guide/start` puts it into a folder.
    static func createWiki(_ space: Space, title: String, _ text: String) -> Endpoint<WikiPage> { Endpoint(.post, space.path + ["wikis"], body: ["title": .string(title), "content": .string(text)]) }
    static func update(_ space: Space, wiki slug: String, title: String, _ text: String, format: String?) -> Endpoint<WikiPage> {
        Endpoint(.put, space.path + ["wikis", slug], body: ["title": .string(title), "content": .string(text), "format": .string(format ?? "markdown")])
    }
    static func delete(_ space: Space, wiki slug: String) -> Endpoint<Nothing> { Endpoint(.delete, space.path + ["wikis", slug]) }

    // MARK: snippets

    private static func snippetPath(_ project: ProjectID?, _ rest: String...) -> [String] { (project.map { ["projects", $0.raw] } ?? []) + ["snippets"] + rest }

    /// Without a project: the person's own.
    static func snippets(_ project: ProjectID?) -> Endpoint<[Snippet]> { Endpoint(.get, snippetPath(project)) }
    static func snippet(_ project: ProjectID?, _ id: Int) -> Endpoint<Snippet> { Endpoint(.get, snippetPath(project, String(id))) }
    static func text(_ project: ProjectID?, snippet id: Int, _ file: Snippet.File) -> Endpoint<String> {
        file.rawUrl == nil ? Endpoint(.get, snippetPath(project, String(id), "raw")) : Endpoint(.get, snippetPath(project, String(id), "files", file.ref, file.path, "raw"))
    }
    static func createSnippet(_ project: ProjectID?, title: String, description: String, visibility: String, _ files: [(String, String)]) -> Endpoint<Snippet> {
        Endpoint(.post, snippetPath(project), body: ["title": .string(title), "description": .string(description), "visibility": .string(visibility),
                                                     "files": .list(files.map { ["file_path": .string($0.0), "content": .string($0.1)] })])
    }
    static func update(_ project: ProjectID?, snippet id: Int, title: String, description: String, visibility: String, _ files: [Snippet.Change]) -> Endpoint<Snippet> {
        var body: [String: JSON] = ["title": .string(title), "description": .string(description), "visibility": .string(visibility)]
        if !files.isEmpty { body["files"] = .list(files.map(\.json)) }
        return Endpoint(.put, snippetPath(project, String(id)), body: body)
    }
    static func delete(_ project: ProjectID?, snippet id: Int) -> Endpoint<Nothing> { Endpoint(.delete, snippetPath(project, String(id))) }

    // MARK: epics

    static func epics(_ group: String, state: String = "opened", search: String? = nil) -> Endpoint<[Epic]> {
        Endpoint(.get, ["groups", group, "epics"], query: ["state": state, "search": search, "order_by": "updated_at", "with_labels_details": "true"])
    }
    static func epic(_ group: String, _ iid: Int) -> Endpoint<Epic> { Endpoint(.get, ["groups", group, "epics", String(iid)]) }
    static func epics(_ group: String, in iid: Int) -> Endpoint<[Epic]> { Endpoint(.get, ["groups", group, "epics", String(iid), "epics"]) }
    static func issues(_ group: String, in iid: Int) -> Endpoint<[Issue]> { Endpoint(.get, ["groups", group, "epics", String(iid), "issues"], query: ["with_labels_details": "true"]) }
    static func createEpic(_ group: String, title: String, _ more: [String: JSON]) -> Endpoint<Epic> {
        Endpoint(.post, ["groups", group, "epics"], body: more.merging(["title": .string(title)]) { $1 })
    }
    static func update(_ group: String, epic iid: Int, _ fields: [String: JSON]) -> Endpoint<Nothing> { Endpoint(.put, ["groups", group, "epics", String(iid)], body: fields) }
    static func delete(_ group: String, epic iid: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["groups", group, "epics", String(iid)]) }
    /// The issue is named by its number over the whole server.
    static func add(_ group: String, epic iid: Int, issue id: Int) -> Endpoint<Nothing> { Endpoint(.post, ["groups", group, "epics", String(iid), "issues", String(id)]) }
}

// MARK: GraphQL

public extension GitLab {
    /// The same list as the web's, with how much of each is done.
    @concurrent func milestones(in space: Space, path: String, state: String?, search: String = "", after: String? = nil) async throws -> Slice<Milestone> {
        struct Stats: Decodable, Sendable { var totalIssuesCount: Int?; var closedIssuesCount: Int? }
        struct M: Decodable, Sendable { var id, iid, title, state: String; var dueDate, startDate: String?; var expired: Bool?; var webPath: String; var stats: Stats? }
        struct S: Decodable, Sendable { var milestones: Graph.Nodes<M>? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let a = try await graphQL("""
        query Milestones($path: ID!, $state: MilestoneStateEnum, $search: String, $after: String) { \(space.field)(fullPath: $path) { \
        milestones(state: $state, searchTitle: $search, includeAncestors: true\(space.isGroup ? ", includeDescendants: true" : ""), first: 30, after: $after) { \
        nodes { id iid title state dueDate startDate expired webPath stats { totalIssuesCount closedIssuesCount } } pageInfo { hasNextPage endCursor } } } }
        """, ["path": .string(path), "state": state.map(JSON.string) ?? .null, "search": search.isEmpty ? .null : .string(search), "after": after.map(JSON.string) ?? .null], as: Answer.self)
        guard let list = (a.project ?? a.group)?.milestones else { throw Failure.notFound }
        return Slice(list.nodes.map { m in
            Milestone(id: Graph.number(m.id), iid: Int(m.iid), title: m.title, state: m.state, dueDate: m.dueDate.map { String($0.prefix(10)) }, webUrl: instance.resolve(m.webPath)?.absoluteString,
                      startDate: m.startDate.map { String($0.prefix(10)) }, expired: m.expired, all: m.stats?.totalIssuesCount, closed: m.stats?.closedIssuesCount)
        }, next: list.pageInfo.flatMap { $0.hasNextPage ? $0.endCursor : nil })
    }

    /// Names only: a list of issues for every column would be too much to ask at once.
    @concurrent func boards(in space: Space, path: String) async throws -> [Board] {
        struct B: Decodable, Sendable { var id: String; var name: String? }
        struct S: Decodable, Sendable { var boards: Graph.Nodes<B>? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let a = try await graphQL("query Boards($path: ID!) { \(space.field)(fullPath: $path) { boards(first: 50) { nodes { id name } } } }", ["path": .string(path)], as: Answer.self)
        guard let list = (a.project ?? a.group)?.boards else { throw Failure.notFound }
        return list.nodes.map { Board(id: Graph.number($0.id), name: $0.name ?? "", columns: []) }
    }

    @concurrent func board(in space: Space, path: String, _ id: Int) async throws -> Board {
        struct L: Decodable, Sendable { var id, listType, title: String; var label: Graph.Tag?; var issuesCount: Int? }
        struct B: Decodable, Sendable { var name: String?; var lists: Graph.Nodes<L>? }
        struct S: Decodable, Sendable { var board: B? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let a = try await graphQL("""
        query Board($path: ID!, $id: BoardID!) { \(space.field)(fullPath: $path) { board(id: $id) { name lists(first: 50) { nodes { id listType title label { title color } issuesCount } } } } }
        """, ["path": .string(path), "id": .string("gid://gitlab/Board/\(id)")], as: Answer.self)
        guard let found = (a.project ?? a.group)?.board else { throw Failure.notFound }
        return Board(id: id, name: found.name ?? "", columns: (found.lists?.nodes ?? []).map { .init(id: $0.id, type: $0.listType, title: $0.title, color: $0.label?.color, count: $0.issuesCount ?? 0) })
    }

    /// One column's issues, in the order people have put them.
    @concurrent func cards(in space: Space, path: String, _ board: Int, column: String, _ filter: IssueFilter, after: String? = nil) async throws -> (count: Int, cards: Slice<Issue>) {
        struct M: Decodable, Sendable { var title: String }
        struct I: Decodable, Sendable {
            var id, iid, title, webUrl, reference, state: String; var projectId: Int?; var confidential: Bool; var dueDate: String?; var userNotesCount: Int?; var createdAt: Date; var updatedAt: Date?
            var assignees: Graph.Nodes<Graph.Person>?; var labels: Graph.Nodes<Graph.Tag>?; var milestone: M?
        }
        struct L: Decodable, Sendable { var issuesCount: Int?; var issues: Graph.Nodes<I>? }
        struct B: Decodable, Sendable { var lists: Graph.Nodes<L>? }
        struct S: Decodable, Sendable { var board: B? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let a = try await graphQL("""
        query Cards($path: ID!, $id: BoardID!, $list: ListID!, $filter: BoardIssueInput, $after: String) { \(space.field)(fullPath: $path) { board(id: $id) { lists(id: $list, issueFilters: $filter) { nodes { \
        issuesCount issues(first: 25, after: $after, filters: $filter) { nodes { id iid projectId title webUrl reference(full: true) state confidential dueDate userNotesCount createdAt updatedAt milestone { title } \
        assignees(first: 4) { nodes { \(Graph.person) } } labels(first: 8) { nodes { title color } } } pageInfo { hasNextPage endCursor } } } } } } }
        """, ["path": .string(path), "id": .string("gid://gitlab/Board/\(board)"), "list": .string(column), "filter": filter.board, "after": after.map(JSON.string) ?? .null], as: Answer.self)
        guard let list = (a.project ?? a.group)?.board?.lists?.nodes.first, let issues = list.issues else { throw Failure.notFound }
        let items = issues.nodes.map { i in
            Issue(id: Graph.number(i.id), iid: Int(i.iid) ?? 0, projectId: i.projectId ?? 0, title: i.title, state: i.state, createdAt: i.createdAt, updatedAt: i.updatedAt, assignees: i.assignees?.nodes.map(\.user),
                  labels: i.labels?.nodes.map { Label(name: $0.title, color: $0.color) }, milestone: i.milestone.map { Milestone(id: 0, title: $0.title) }, dueDate: i.dueDate.map { String($0.prefix(10)) },
                  userNotesCount: i.userNotesCount, confidential: i.confidential, webUrl: i.webUrl, references: References(full: i.reference))
        }
        return (list.issuesCount ?? items.count, Slice(items, next: issues.pageInfo.flatMap { $0.hasNextPage ? $0.endCursor : nil }))
    }

    struct Said: Decodable, Sendable { var errors: [String] }
    struct Told: Decodable, Sendable { var done: Said? }

    /// A change that answers only with what went wrong.
    func tell(_ name: String, _ mutation: String, _ type: String, _ input: [String: JSON]) async throws {
        let a = try await graphQL("mutation \(name)($input: \(type)!) { done: \(mutation)(input: $input) { errors } }", ["input": .map(input)], as: Told.self)
        if let first = a.done?.errors.first { throw Failure.invalid(message: first) }
    }

    /// Puts a card into a column between two others: `before` is the one that will stand over it, `after` the one under.
    @concurrent func move(_ issue: Issue, project path: String, on board: Int, from: Board.Column, to: Board.Column, over: Issue? = nil, under: Issue? = nil) async throws {
        var input: [String: JSON] = ["projectPath": .string(path), "iid": .string(String(issue.iid)), "boardId": .string("gid://gitlab/Board/\(board)")]
        if from.id != to.id { input["fromListId"] = .string(String(from.number)); input["toListId"] = .string(String(to.number)) }
        if let over { input["moveBeforeId"] = .string(String(over.id)) }
        if let under { input["moveAfterId"] = .string(String(under.id)) }
        try await tell("MoveCard", "issueMoveList", "IssueMoveListInput", input)
    }

    @concurrent func createBoard(in space: Space, path: String, name: String) async throws -> Int {
        struct B: Decodable, Sendable { var id: String }
        struct Made: Decodable, Sendable { var board: B?; var errors: [String] }
        struct Answer: Decodable, Sendable { var done: Made? }
        let a = try await graphQL("mutation CreateBoard($input: CreateBoardInput!) { done: createBoard(input: $input) { board { id } errors } }",
                                  ["input": .map([space.isGroup ? "groupPath" : "projectPath": .string(path), "name": .string(name)])], as: Answer.self)
        guard let id = a.done?.board?.id else { throw Failure.invalid(message: a.done?.errors.first ?? "") }
        return Graph.number(id)
    }
    @concurrent func rename(board id: Int, _ name: String) async throws { try await tell("RenameBoard", "updateBoard", "UpdateBoardInput", ["id": .string("gid://gitlab/Board/\(id)"), "name": .string(name)]) }
    @concurrent func delete(board id: Int) async throws { try await tell("DeleteBoard", "destroyBoard", "DestroyBoardInput", ["id": .string("gid://gitlab/Board/\(id)")]) }
    @concurrent func addColumn(to board: Int, label: Label, in space: Space) async throws {
        guard let id = label.id else { throw Failure.notFound }
        try await tell("AddColumn", "boardListCreate", "BoardListCreateInput", ["boardId": .string("gid://gitlab/Board/\(board)"), "labelId": .string("gid://gitlab/Label/\(id)")])
    }
    @concurrent func delete(column id: String) async throws { try await tell("DeleteColumn", "destroyBoardList", "DestroyBoardListInput", ["listId": .string(id)]) }
    /// Columns people made are counted from 0; the open ones stand before and the closed after them.
    @concurrent func move(column id: String, to position: Int) async throws { try await tell("MoveColumn", "updateBoardList", "UpdateBoardListInput", ["listId": .string(id), "position": .int(position)]) }

    // MARK: parts of an issue

    @concurrent func family(_ project: String, _ iid: Int) async throws -> Family {
        struct Kind: Decodable, Sendable { var id: String?; var name: String }
        struct W: Decodable, Sendable { var id, iid, title, state: String; var webUrl: String?; var workItemType: Kind; var member: Family.Member { .init(id: id, iid: Int(iid) ?? 0, title: title, open: state == "OPEN", type: workItemType.name, webUrl: webUrl) } }
        struct Widget: Decodable, Sendable { var parent: W?; var children: Graph.Nodes<W>? }
        struct Item: Decodable, Sendable { var id: String; var confidential: Bool?; var widgets: [Widget]? }
        struct P: Decodable, Sendable { var workItems: Graph.Nodes<Item>?; var workItemTypes: Graph.Nodes<Kind>? }
        struct Answer: Decodable, Sendable { var project: P? }
        let row = "id iid title state webUrl workItemType { name }"
        let a = try await graphQL("""
        query Family($path: ID!, $iid: String!) { project(fullPath: $path) { workItemTypes(name: TASK) { nodes { id name } } workItems(iid: $iid) { nodes { id confidential widgets { \
        ... on WorkItemWidgetHierarchy { parent { \(row) } children(first: 100) { nodes { \(row) } } } } } } } }
        """, ["path": .string(project), "iid": .string(String(iid))], as: Answer.self)
        guard let found = a.project?.workItems?.nodes.first else { throw Failure.notFound }
        let widget = found.widgets?.first { $0.children != nil || $0.parent != nil }
        return Family(id: found.id, parent: widget?.parent?.member, children: widget?.children?.nodes.map(\.member) ?? [], taskType: a.project?.workItemTypes?.nodes.first?.id, confidential: found.confidential)
    }

    @concurrent func addTask(to family: Family, in project: String, title: String) async throws {
        guard let type = family.taskType else { throw Failure.notFound }
        try await tell("AddTask", "workItemCreate", "WorkItemCreateInput", ["projectPath": .string(project), "title": .string(title), "workItemTypeId": .string(type), "confidential": .bool(family.confidential == true), "hierarchyWidget": ["parentId": .string(family.id)]])
    }
    @concurrent func set(_ member: Family.Member, open: Bool) async throws {
        try await tell("SetTask", "workItemUpdate", "WorkItemUpdateInput", ["id": .string(member.id), "stateEvent": open ? "REOPEN" : "CLOSE"])
    }
    /// The part stays, by itself.
    @concurrent func part(_ member: Family.Member) async throws { try await tell("PartTask", "workItemUpdate", "WorkItemUpdateInput", ["id": .string(member.id), "hierarchyWidget": ["parentId": .null]]) }

    /// A group's merge requests, subgroups included.
    @concurrent func mergeRequests(group: String, state: String, after: String? = nil) async throws -> Slice<Brief> {
        struct Answer: Decodable, Sendable { var group: G?; struct G: Decodable, Sendable { var mergeRequests: Graph.Nodes<Graph.MR> } }
        let a = try await graphQL("""
        query GroupReviews($path: ID!, $state: MergeRequestState, $after: String) { group(fullPath: $path) { \
        mergeRequests(includeSubgroups: true, state: $state, sort: UPDATED_DESC, first: 25, after: $after) { nodes { ...Row } pageInfo { hasNextPage endCursor } } } } \(Graph.row)
        """, ["path": .string(group), "state": state == "all" ? .null : .string(state), "after": after.map(JSON.string) ?? .null], as: Answer.self)
        guard let list = a.group?.mergeRequests else { throw Failure.notFound }
        return Slice(list.nodes.map(Brief.init), next: list.pageInfo.flatMap { $0.hasNextPage ? $0.endCursor : nil })
    }
}
