import Foundation

// A to-do can be put off until later since 17.9. Only GraphQL knows of it: REST leaves such to-dos out of its list and of
// its count, so what waits is counted right by itself.

/// When a to-do comes back, as people say it.
public enum Later: String, Sendable, CaseIterable, Identifiable {
    case hour, evening, tomorrow, monday
    public var id: Self { self }

    /// nil when it makes no sense by now: an evening that has begun, a Monday that is tomorrow.
    public func date(from now: Date = .now, _ calendar: Calendar = .current) -> Date? {
        func day(_ days: Int, at hour: Int) -> Date? { calendar.date(byAdding: .day, value: days, to: now).flatMap { calendar.date(bySettingHour: hour, minute: 0, second: 0, of: $0) } }
        switch self {
        case .hour: return now.addingTimeInterval(3600)
        case .evening: return day(0, at: 18).flatMap { $0.timeIntervalSince(now) > 3600 ? $0 : nil }
        case .tomorrow: return day(1, at: 8)
        case .monday:
            // Sunday is 1 and Monday is 2 in every calendar of the system
            let left = (9 - calendar.component(.weekday, from: now)) % 7
            return left == 1 ? nil : day(left == 0 ? 7 : left, at: 8)
        }
    }
}

public extension GitLab {
    /// Without a date it comes back at once.
    @concurrent func snooze(_ todo: Int, until date: Date?) async throws {
        var input: [String: JSON] = ["id": .string("gid://gitlab/Todo/\(todo)")]
        if let date { input["snoozeUntil"] = .string(date.formatted(.iso8601)) }
        if date == nil { try await tell("WakeTodo", "todoUnSnooze", "TodoUnSnoozeInput", input) } else { try await tell("SnoozeTodo", "todoSnooze", "TodoSnoozeInput", input) }
    }

    /// What was done waits again.
    @concurrent func restore(_ todo: Int) async throws { try await tell("RestoreTodo", "todoRestore", "TodoRestoreInput", ["id": .string("gid://gitlab/Todo/\(todo)")]) }

    /// What was put off, the one that comes back first on top.
    @concurrent func snoozed(after: String? = nil) async throws -> Slice<Todo> {
        struct Home: Decodable, Sendable { var id: String; var name: String; var fullPath: String }
        struct Target: Decodable, Sendable { var name: String? }
        struct Row: Decodable, Sendable {
            var id: String, action: String, targetType: String, targetUrl: String?, body: String?, state: String, createdAt: Date, snoozedUntil: Date?
            var author: Graph.Person?, project: Home?, targetEntity: Target?
        }
        struct Me: Decodable, Sendable { var todos: Graph.Nodes<Row>? }
        struct Answer: Decodable, Sendable { var currentUser: Me? }
        let a = try await graphQL("""
            query Snoozed($after: String) { currentUser { todos(state: pending, isSnoozed: true, first: 50, after: $after) { nodes { \
            id action targetType targetUrl body state createdAt snoozedUntil author { id username name avatarUrl } project { id name fullPath } targetEntity { name } } pageInfo { hasNextPage endCursor } } } }
            """, ["after": after.map(JSON.string) ?? .null], as: Answer.self)
        guard let list = a.currentUser?.todos else { return Slice([]) }
        let items = list.nodes.map { t in
            Todo(id: Graph.number(t.id), actionName: t.action, targetType: t.targetType == "ISSUE" ? "Issue" : t.targetType == "MERGEREQUEST" ? "MergeRequest" : t.targetType.capitalized, targetUrl: t.targetUrl ?? "", body: t.body, state: t.state,
                 createdAt: t.createdAt, author: t.author?.user, project: t.project.map { .init(id: Graph.number($0.id), name: $0.name, pathWithNamespace: $0.fullPath) }, target: t.targetEntity?.name.map { .init(title: $0, references: Self.reference(t.targetUrl, in: t.project?.fullPath)) }, snoozedUntil: t.snoozedUntil)
        }
        return Slice(items.sorted { ($0.snoozedUntil ?? .distantFuture) < ($1.snoozedUntil ?? .distantFuture) }, next: list.pageInfo.flatMap { $0.hasNextPage ? $0.endCursor : nil })
    }

    /// GraphQL names the target only by its page: `…/-/issues/92#note_1` is `hoshi/planetarium#92`.
    private static func reference(_ page: String?, in project: String?) -> References? {
        guard let project, let found = page?.firstMatch(of: /\/-\/(issues|work_items|merge_requests)\/(\d+)/) else { return nil }
        return References(full: "\(project)\(found.1 == "merge_requests" ? "!" : "#")\(found.2)")
    }
}
