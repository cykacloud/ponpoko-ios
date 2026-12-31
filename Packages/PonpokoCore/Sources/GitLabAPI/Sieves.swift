import Foundation

/// A filter a person has given a name: where to look, for what, and on which conditions.
public struct Sieve: Codable, Sendable, Hashable, Identifiable {
    public enum Realm: Codable, Sendable, Hashable {
        /// Mine, wherever it is.
        case assigned, created
        /// Waits for my review: only merge requests do.
        case review
        case space(Space)

        public var space: Space? { if case let .space(s) = self { s } else { nil } }
    }

    public var id: UUID
    public var name: String
    public var kind: Thing.Kind
    public var realm: Realm
    public var filter: IssueFilter

    public init(id: UUID = UUID(), name: String = "", kind: Thing.Kind, realm: Realm, filter: IssueFilter = IssueFilter()) { self.id = id; self.name = name; self.kind = kind; self.realm = realm; self.filter = filter }

    /// Without what this kind of thing hasn't got.
    public var fitted: Sieve {
        var new = self
        new.filter = filter.fitted(to: kind)
        if kind == .issue, realm == .review { new.realm = .assigned }
        return new
    }
    /// Under what its answer is kept on the device.
    public var key: String { "filter \(kind.rawValue) \(realm) \(filter)" }
}

public extension IssueFilter {
    /// The conditions a list of issues has and one of merge requests hasn't, and the other way round, are taken off.
    func fitted(to kind: Thing.Kind) -> IssueFilter {
        var new = self
        if kind == .issue { new.reviewer = nil; new.draft = nil; new.target = nil; if state == "merged" { new.state = "closed" } } else { new.type = nil; new.iteration = nil; new.confidential = false }
        return new
    }

    func added(to endpoint: Endpoint<[MergeRequest]>) -> Endpoint<[MergeRequest]> {
        func who(_ w: Whose?) -> (name: String?, id: String?) { switch w { case .nobody: (nil, "None"); case .anybody: (nil, "Any"); case let .user(u): (u.username, nil); case nil: (nil, nil) } }
        let does = who(assignee), reads = who(reviewer)
        // a merge request has no day of its own, only its milestone's
        return endpoint.with([
            "state": state, "order_by": order == .due ? "milestone_due" : order.rawValue, "sort": goesUp ? "asc" : "desc", "with_labels_details": "true", "search": search.isEmpty ? nil : search,
            "labels": labels.isEmpty ? nil : labels.joined(separator: ","), "assignee_username[]": does.name, "assignee_id": does.id, "reviewer_username": reads.name, "reviewer_id": reads.id,
            "author_username": author?.username, "milestone": milestone, "wip": draft.map { $0 ? "yes" : "no" }, "target_branch": target,
        ])
    }
}

public extension Calls {
    static func mergeRequests(in space: Space, _ filter: IssueFilter) -> Endpoint<[MergeRequest]> { filter.added(to: Endpoint(.get, space.path + ["merge_requests"], query: ["scope": "all"])) }

    static func issues(_ sieve: Sieve) -> Endpoint<[Issue]> {
        switch sieve.realm { case let .space(space): issues(in: space, sieve.filter); case .created: issues(.created, sieve.filter); case .assigned, .review: issues(.assigned, sieve.filter) }
    }
    static func mergeRequests(_ sieve: Sieve, me: String) -> Endpoint<[MergeRequest]> {
        switch sieve.realm {
        case let .space(space): mergeRequests(in: space, sieve.filter)
        case .assigned, .created: sieve.filter.added(to: Endpoint(.get, ["merge_requests"], query: ["scope": (sieve.realm == .created ? Scope.created : .assigned).rawValue]))
        case .review: { var mine = sieve.filter; mine.reviewer = nil; return mine.added(to: Endpoint(.get, ["merge_requests"], query: ["scope": "all", "reviewer_username": me])) }()
        }
    }
}

/// What a filter lets through now: how many, and the first of them.
public struct Caught: Codable, Sendable {
    public var count: Int
    public var issues: [Issue]
    public var requests: [Brief]
    public init(count: Int, issues: [Issue] = [], requests: [Brief] = []) { self.count = count; self.issues = issues; self.requests = requests }

    /// As a widget draws it: the same rows as the answer to a question in GLQL.
    public var found: Found {
        func item(_ id: Int, _ title: String, _ reference: String, _ state: String, _ url: String, _ project: String, draft: Bool = false) -> Found.Item {
            .init(["id": .int(id), "title": .string(title), "reference": .string(reference), "state": .string(state), "webUrl": .string(url), "draft": .bool(draft), "project": ["fullPath": .string(project)]])
        }
        return Found(count: count, fields: [], items: issues.map { item($0.id, $0.title, "#\($0.iid)", $0.state, $0.webUrl, $0.path) } + requests.map { item($0.iid, $0.title, "!\($0.iid)", $0.state, $0.webUrl, $0.project, draft: $0.draft) })
    }
}

public extension GitLab {
    @concurrent func caught(by sieve: Sieve, me: String, most: Int = 20) async throws -> Caught {
        if sieve.kind == .issue {
            let page = try await page(Calls.issues(sieve), 1, size: most)
            return Caught(count: page.total ?? page.items.count, issues: page.items)
        }
        let page = try await page(Calls.mergeRequests(sieve, me: me), 1, size: most)
        return Caught(count: page.total ?? page.items.count, requests: await rows(page.items))
    }

    /// A page of merge requests as rows show them.
    @concurrent func briefs(_ endpoint: Endpoint<[MergeRequest]>, after: String? = nil, size: Int = 30) async throws -> Slice<Brief> {
        let page = try await page(endpoint, Int(after ?? "1") ?? 1, size: size)
        return Slice(await rows(page.items), next: page.next.map(String.init))
    }

    /// Lists of the API say nothing of pipelines, approvals and sizes: a second question brings them for all at once, and
    /// without an answer to it the rows are as the list gave them.
    private func rows(_ all: [MergeRequest]) async -> [Brief] {
        let plain = all.map(Brief.init), homes = plain.map(\.project).once
        guard !homes.isEmpty else { return [] }
        var words: [String: JSON] = [:], names: [String] = [], parts: [String] = []
        for (i, home) in homes.enumerated() {
            words["p\(i)"] = .string(home)
            words["n\(i)"] = .list(plain.filter { $0.project == home }.map { .string(String($0.iid)) })
            names.append("$p\(i): ID!, $n\(i): [String!]")
            parts.append("r\(i): project(fullPath: $p\(i)) { mergeRequests(iids: $n\(i), first: 100) { nodes { ...Row } } }")
        }
        struct Home: Decodable, Sendable { var mergeRequests: Graph.Nodes<Graph.MR>? }
        guard let answer = try? await graphQL("query Rows(\(names.joined(separator: ", "))) { \(parts.joined(separator: " ")) } \(Graph.row)", words, as: [String: Home?].self) else { return plain }
        let known = Dictionary(answer.values.compactMap { $0?.mergeRequests?.nodes }.joined().map { let b = Brief($0); return (b.id, b) }) { a, _ in a }
        return plain.map { known[$0.id] ?? $0 }
    }

    /// Labels, milestones and people of what is mine, wherever it is: no one project has them all.
    @concurrent func words(of realm: Sieve.Realm, _ kind: Thing.Kind, me: String) async throws -> (labels: [Label], milestones: [Milestone], people: [User]) {
        var all = Sieve(kind: kind, realm: realm)
        all.filter.state = "all"
        let labels: [Label], milestones: [Milestone], people: [User]
        if kind == .issue {
            let items = try await page(Calls.issues(all), 1, size: 100).items
            (labels, milestones, people) = (items.flatMap { $0.labels ?? [] }, items.compactMap(\.milestone), items.flatMap { ($0.assignees ?? []) + [$0.author].compactMap(\.self) })
        } else {
            let items = try await page(Calls.mergeRequests(all, me: me), 1, size: 100).items
            (labels, milestones, people) = (items.flatMap { $0.labels ?? [] }, items.compactMap(\.milestone), items.flatMap { ($0.assignees ?? []) + ($0.reviewers ?? []) + [$0.author].compactMap(\.self) })
        }
        func each<A, K: Hashable>(_ list: [A], _ key: (A) -> K) -> [A] { var seen: Set<K> = []; return list.filter { seen.insert(key($0)).inserted } }
        return (each(labels, \.name).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }, each(milestones, \.title), each(people, \.id).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending })
    }
}
