import Foundation

// One deed on many things at once: a label, somebody to do it, a milestone, an end.

/// An issue or a merge request by its address.
public struct Thing: Codable, Sendable, Hashable, Identifiable {
    public enum Kind: String, Codable, Sendable, CaseIterable { case issue, mergeRequest }
    public var kind: Kind
    public var project: String
    public var iid: Int
    public init(_ kind: Kind, _ project: String, _ iid: Int) { self.kind = kind; self.project = project; self.iid = iid }
    public init?(_ place: Place) {
        switch place { case let .issue(p, n): self.init(.issue, p.raw, n); case let .mergeRequest(p, n): self.init(.mergeRequest, p.raw, n); default: return nil }
    }
    /// As GitLab writes it: `group/project#12`, `group/project!12`.
    public var id: String { "\(project)\(kind == .issue ? "#" : "!")\(iid)" }
}

/// What has to be known of it before it is changed.
public struct Held: Sendable, Hashable, Identifiable {
    public var thing: Thing
    public var title: String
    /// opened, closed, merged, locked
    public var state: String
    public var labels: [Label]
    public var assignees: [User]
    public var milestone: Milestone?
    public var id: String { thing.id }

    init(_ i: Issue, _ thing: Thing) { self.thing = thing; title = i.title; state = i.state; labels = i.labels ?? []; assignees = i.assignees ?? []; milestone = i.milestone }
    init(_ m: MergeRequest, _ thing: Thing) { self.thing = thing; title = m.title; state = m.state; labels = m.labels ?? []; assignees = m.assignees ?? []; milestone = m.milestone }
}

public enum Deed: Sendable, Hashable {
    /// Names of labels. Those a thing has already, and those it hasn't, are left as they are.
    case label(add: [String], remove: [String])
    /// This person and nobody else: more than one is of a paid tier. Nil is nobody.
    case assign(User?)
    case milestone(Milestone?)
    case close, reopen

    /// What is asked of the server for this one; nil when it is so already or can't be.
    public func fields(for held: Held) -> [String: JSON]? {
        switch self {
        case let .label(add, remove):
            let own = Set(held.labels.map(\.name)), new = add.filter { !own.contains($0) }, gone = remove.filter(own.contains)
            guard !new.isEmpty || !gone.isEmpty else { return nil }
            var out: [String: JSON] = [:]
            // a comma parts one label from another, and none has it in its name
            if !new.isEmpty { out["add_labels"] = .string(new.joined(separator: ",")) }
            if !gone.isEmpty { out["remove_labels"] = .string(gone.joined(separator: ",")) }
            return out
        case let .assign(user): return held.assignees.map(\.id) == [user?.id].compactMap(\.self) ? nil : ["assignee_ids": .list(user.map { [.int($0.id)] } ?? [])]
        // zero takes it away, for issues and for merge requests alike
        case let .milestone(m): return held.milestone?.id == m?.id ? nil : ["milestone_id": .int(m?.id ?? 0)]
        case .close: return held.state == "opened" ? ["state_event": "close"] : nil
        // what is merged stays merged
        case .reopen: return held.state == "closed" ? ["state_event": "reopen"] : nil
        }
    }

    /// Those it changes, and those that stay as they are.
    public func parted(_ all: [Held]) -> (touched: [Held], left: [Held]) { (all.filter { fields(for: $0) != nil }, all.filter { fields(for: $0) == nil }) }
}

public extension [Held] {
    /// How many of them have the label.
    func having(_ label: String) -> Int { count { $0.labels.contains { $0.name == label } } }
    /// Every project they are in, once.
    var projects: [String] { map(\.thing.project).once }
}

public extension [String] {
    /// Each one once, where it stood first.
    var once: [String] { var seen: Set<String> = []; return filter { seen.insert($0).inserted } }
}

public extension GitLab {
    /// What they are now, not what a list said some time ago. One that is gone isn't among them.
    @concurrent func held(_ things: [Thing]) async throws -> [Held] {
        struct Home: Hashable { var kind: Thing.Kind; var project: String }
        // an address has to stay shorter than a server lets it be
        let asked = Dictionary(grouping: things) { Home(kind: $0.kind, project: $0.project) }.flatMap { home, all in stride(from: 0, to: all.count, by: 50).map { (home, Array(all[$0..<min($0 + 50, all.count)])) } }
        let found = try await withThrowingTaskGroup(of: [Held].self) { group in
            for (home, some) in asked {
                group.addTask {
                    let numbers = some.map { URLQueryItem(name: "iids[]", value: String($0.iid)) }
                    func ask<A: Decodable & Sendable>(_ what: String) async throws -> [A] {
                        var endpoint = Endpoint<[A]>(.get, ["projects", home.project, what], query: ["scope": "all", "with_labels_details": "true"])
                        endpoint.query += numbers
                        return try await self.page(endpoint, 1, size: 100).items
                    }
                    return home.kind == .issue ? try await (ask("issues") as [Issue]).map { Held($0, Thing(.issue, home.project, $0.iid)) }
                        : try await (ask("merge_requests") as [MergeRequest]).map { Held($0, Thing(.mergeRequest, home.project, $0.iid)) }
                }
            }
            return try await group.reduce(into: []) { $0 += $1 }
        }
        let known = Dictionary(found.map { ($0.id, $0) }) { a, _ in a }
        return things.compactMap { known[$0.id] }
    }

    /// Does it to one after another, a few at a time. `each` hears how every one of them went; once it answers false no new one
    /// is begun, and those on their way are waited for: nobody could tell otherwise what has become of them.
    @concurrent func `do`(_ deed: Deed, to all: [Held], together: Int = 4, each: @escaping @Sendable (String, Failure?) async -> Bool) async {
        let work = all.compactMap { h in deed.fields(for: h).map { (h.thing, $0) } }
        await withTaskGroup(of: (String, Failure?).self) { group in
            var rest = work[...]
            func begin() { if let (thing, fields) = rest.popFirst() { group.addTask { await (thing.id, self.change(thing, fields)) } } }
            for _ in 0..<together { begin() }
            for await (id, failure) in group { if await each(id, failure) { begin() } else { rest = [] } }
        }
    }

    private func change(_ thing: Thing, _ fields: [String: JSON]) async -> Failure? {
        let id = ProjectID(path: thing.project)
        func once() async throws { if thing.kind == .issue { _ = try await data(Calls.update(id, issue: thing.iid, fields)) } else { _ = try await data(Calls.update(id, mr: thing.iid, fields)) } }
        do {
            do { try await once() } catch Failure.busy(let until) {
                // it was turned away and not begun, so it can be asked for once more when the server has rested
                try await Task.sleep(for: .seconds(min(60, max(1, until?.timeIntervalSinceNow ?? 5))))
                try await once()
            }
            return nil
        } catch { return error as? Failure ?? .unreadable("\(error)") }
    }

    /// Labels, people and milestones that every one of the projects knows: what one of them hasn't can't be given to all.
    @concurrent func labels(sharedBy projects: [String]) async throws -> [Label] { try await shared(projects, by: \.name) { try await self.all(Calls.labels(in: .project(ProjectID(path: $0)))) } }
    @concurrent func people(sharedBy projects: [String], search: String?) async throws -> [User] { try await shared(projects, by: \.id) { try await self.page(Calls.members(in: .project(ProjectID(path: $0)), search: search), 1, size: 100).items } }
    @concurrent func milestones(sharedBy projects: [String], search: String?) async throws -> [Milestone] { try await shared(projects, by: \.id) { try await self.page(Calls.milestones(in: .project(ProjectID(path: $0)), search: search), 1, size: 100).items } }

    private func shared<A: Sendable, K: Hashable & Sendable>(_ projects: [String], by key: @Sendable (A) -> K, _ ask: @escaping @Sendable (String) async throws -> [A]) async throws -> [A] {
        guard let first = projects.first else { return [] }
        async let start = ask(first)
        let others = try await withThrowingTaskGroup(of: [A].self) { group in
            for p in projects.dropFirst() { group.addTask { try await ask(p) } }
            return try await group.reduce(into: [Set<K>]()) { $0.append(Set($1.map(key))) }
        }
        return try await start.filter { a in others.allSatisfy { $0.contains(key(a)) } }
    }
}
