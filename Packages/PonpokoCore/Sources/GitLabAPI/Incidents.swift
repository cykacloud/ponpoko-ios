import Foundation

/// How bad an incident or a weakness is, the worst last.
public enum Severity: String, Codable, Sendable, CaseIterable, Comparable {
    case info = "INFO", unknown = "UNKNOWN", low = "LOW", medium = "MEDIUM", high = "HIGH", critical = "CRITICAL"
    /// The steps an incident can have.
    public static let ofIncident: [Severity] = [.unknown, .low, .medium, .high, .critical]
    public static func < (a: Severity, b: Severity) -> Bool { allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)! }
}

/// What happened during an incident, and when: some of it GitLab writes itself, the rest people do.
public struct Happening: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var note: String?
    public var occurredAt: Date
    /// False for what GitLab wrote.
    public var editable: Bool
    public var author: Author?
    public struct Author: Codable, Sendable, Hashable { public var name: String }
}

public extension GitLab {
    @concurrent func happenings(_ project: String, issue id: Int) async throws -> [Happening] {
        struct P: Decodable, Sendable { var incidentManagementTimelineEvents: Graph.Nodes<Happening>? }
        struct Answer: Decodable, Sendable { var project: P? }
        let a = try await graphQL("""
            query Happenings($path: ID!, $id: IssueID!) { project(fullPath: $path) { incidentManagementTimelineEvents(incidentId: $id, first: 100) { nodes { id note occurredAt editable author { name } } } } }
            """, ["path": .string(project), "id": .string("gid://gitlab/Issue/\(id)")], as: Answer.self)
        return (a.project?.incidentManagementTimelineEvents?.nodes ?? []).sorted { $0.occurredAt < $1.occurredAt }
    }

    @concurrent func add(happening note: String, at time: Date, toIssue id: Int) async throws {
        try await tell("AddHappening", "timelineEventCreate", "TimelineEventCreateInput", ["incidentId": .string("gid://gitlab/Issue/\(id)"), "note": .string(note), "occurredAt": .string(time.formatted(.iso8601))])
    }
    @concurrent func delete(happening id: String) async throws { try await tell("DeleteHappening", "timelineEventDestroy", "TimelineEventDestroyInput", ["id": .string(id)]) }
    @concurrent func set(_ severity: Severity, project: String, issue iid: Int) async throws {
        try await tell("SetSeverity", "issueSetSeverity", "IssueSetSeverityInput", ["projectPath": .string(project), "iid": .string(String(iid)), "severity": .string(severity.rawValue)])
    }
}
