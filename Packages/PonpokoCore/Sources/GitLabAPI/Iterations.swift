import Foundation

// What a paid GitLab adds to an issue: how far on its way it is, and the iteration it is planned for.

/// Where an issue is on its way: more than open and closed. Each group makes its own.
public struct WorkStatus: Codable, Sendable, Hashable, Identifiable {
    /// What stands behind any name of it.
    public enum Kind: String, Codable, Sendable { case triage, planned = "to_do", going = "in_progress", done, cancelled = "canceled" }
    public var id: String
    public var name: String
    public var color: String?
    public var category: String?
    public var kind: Kind? { category.flatMap { Kind(rawValue: $0.lowercased()) } }
}

/// A stretch of time a team plans its work for. One made by a cadence has no title of its own, only days.
public struct Iteration: Codable, Sendable, Hashable, Identifiable {
    public struct Cadence: Codable, Sendable, Hashable, Identifiable { public var id: Int; public var title: String }
    /// Over the whole server, and in addresses too.
    public var id: Int
    public var title: String?
    public var description: String?
    public var startDate: String?
    public var dueDate: String?
    /// upcoming, current, closed
    public var state: String
    public var webUrl: String?
    public var cadence: Cadence?
}

/// An issue as a paid GitLab sees it. On a free one all of it is empty.
public struct Standing: Codable, Sendable, Hashable {
    /// What GraphQL calls the thing itself.
    public var id: String
    public var status: WorkStatus?
    /// What the status can become; empty where there are none.
    public var statuses: [WorkStatus]
    public var iteration: Iteration?
    /// Whether it can be planned for one.
    public var iterates: Bool
    public var isEmpty: Bool { statuses.isEmpty && status == nil && !iterates }
}

extension Graph {
    static let status = "id name color category"
    static let iteration = "id title description startDate dueDate state webUrl iterationCadence { id title }"
    struct Turn: Decodable, Sendable {
        struct Cadence: Decodable, Sendable { var id: String; var title: String? }
        var id: String
        var title, description, startDate, dueDate, webUrl: String?
        var state: String
        var iterationCadence: Cadence?
        var plain: Iteration {
            .init(id: Graph.number(id), title: title, description: description, startDate: startDate.map { String($0.prefix(10)) }, dueDate: dueDate.map { String($0.prefix(10)) }, state: state.lowercased(), webUrl: webUrl,
                  cadence: iterationCadence.map { .init(id: Graph.number($0.id), title: ($0.title ?? "").trimmingCharacters(in: .whitespaces)) })
        }
    }
}

public extension GitLab {
    /// Statuses came long after iterations, so a server that doesn't know the word is asked again without it.
    @concurrent func standing(_ project: String, _ iid: Int) async throws -> Standing {
        struct Definition: Decodable, Sendable { var allowedStatuses: [WorkStatus]? }
        struct Kind: Decodable, Sendable { var widgetDefinitions: [Definition]? }
        struct Widget: Decodable, Sendable { var type: String?; var status: WorkStatus?; var iteration: Graph.Turn? }
        struct Item: Decodable, Sendable { var id: String; var workItemType: Kind?; var widgets: [Widget]? }
        struct P: Decodable, Sendable { var workItems: Graph.Nodes<Item>? }
        struct Answer: Decodable, Sendable { var project: P? }
        func ask(statuses: Bool) async throws -> Answer {
            try await graphQL("""
            query Standing($path: ID!, $iid: String!) { project(fullPath: $path) { workItems(iid: $iid) { nodes { id \
            \(statuses ? "workItemType { widgetDefinitions { ... on WorkItemWidgetDefinitionStatus { allowedStatuses { \(Graph.status) } } } } " : "")\
            widgets { type \(statuses ? "... on WorkItemWidgetStatus { status { \(Graph.status) } } " : "")... on WorkItemWidgetIteration { iteration { \(Graph.iteration) } } } } } } }
            """, ["path": .string(project), "iid": .string(String(iid))], as: Answer.self)
        }
        let a: Answer
        do { a = try await ask(statuses: true) } catch Failure.invalid { a = try await ask(statuses: false) }
        guard let found = a.project?.workItems?.nodes.first else { throw Failure.notFound }
        let widgets = found.widgets ?? [], has = Set(widgets.compactMap(\.type))
        return Standing(id: found.id, status: widgets.compactMap(\.status).first, statuses: has.contains("STATUS") ? found.workItemType?.widgetDefinitions?.compactMap(\.allowedStatuses).first ?? [] : [],
                        iteration: widgets.compactMap(\.iteration).first?.plain, iterates: has.contains("ITERATION"))
    }

    @concurrent func set(_ standing: Standing, status: WorkStatus) async throws { try await tell("SetStatus", "workItemUpdate", "WorkItemUpdateInput", ["id": .string(standing.id), "statusWidget": ["status": .string(status.id)]]) }
    @concurrent func set(_ standing: Standing, iteration: Iteration?) async throws {
        try await tell("SetIteration", "workItemUpdate", "WorkItemUpdateInput", ["id": .string(standing.id), "iterationWidget": ["iterationId": iteration.map { .string("gid://gitlab/Iteration/\($0.id)") } ?? .null]])
    }

    /// `state`: opened, which is now and later, closed, all. A project has those of its groups.
    @concurrent func iterations(in space: Space, path: String, state: String, search: String = "", after: String? = nil) async throws -> Slice<Iteration> {
        struct S: Decodable, Sendable { var iterations: Graph.Nodes<Graph.Turn>? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let a = try await graphQL("""
        query Iterations($path: ID!, $state: IterationState, $search: String, $after: String) { \(space.field)(fullPath: $path) { \
        iterations(state: $state, search: $search\(search.isEmpty ? "" : ", in: [TITLE, CADENCE_TITLE]"), includeAncestors: true, sort: CADENCE_AND_DUE_DATE_\(state == "opened" ? "ASC" : "DESC"), first: 30, after: $after) { \
        nodes { \(Graph.iteration) } pageInfo { hasNextPage endCursor } } } }
        """, ["path": .string(path), "state": .string(state), "search": search.isEmpty ? .null : .string(search), "after": after.map(JSON.string) ?? .null], as: Answer.self)
        guard let list = (a.project ?? a.group)?.iterations else { throw Failure.notFound }
        return Slice(list.nodes.map(\.plain), next: list.pageInfo.flatMap { $0.hasNextPage ? $0.endCursor : nil })
    }

    @concurrent func iteration(in space: Space, path: String, _ id: Int) async throws -> Iteration {
        struct S: Decodable, Sendable { var iterations: Graph.Nodes<Graph.Turn>? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let a = try await graphQL("query Iteration($path: ID!, $id: ID) { \(space.field)(fullPath: $path) { iterations(id: $id, includeAncestors: true, first: 1) { nodes { \(Graph.iteration) } } } }",
                                  ["path": .string(path), "id": .string("gid://gitlab/Iteration/\(id)")], as: Answer.self)
        guard let found = (a.project ?? a.group)?.iterations?.nodes.first else { throw Failure.notFound }
        return found.plain
    }
}
