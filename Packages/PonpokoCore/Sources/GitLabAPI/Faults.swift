import Foundation

/// Something that breaks in a program while people use it, as Sentry or GitLab itself has counted it.
public struct Fault: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var title: String
    public var message: String?
    /// Where in the program.
    public var culprit: String?
    public var shortId: String?
    public var count: Int
    public var people: Int
    public var firstSeen: Date?
    public var lastSeen: Date?
    /// resolved, resolved_in_next_release, unresolved, ignored
    public var status: String
    public var externalUrl: String?
    /// How many times in each hour of the last day.
    public var pace: [Beat]
    public struct Beat: Codable, Sendable, Hashable { public var at: Date; public var count: Int }
    public var isOver: Bool { status.hasPrefix("resolved") }
}

/// One of them with all that is known.
public struct FaultStory: Codable, Sendable, Hashable {
    public var fault: Fault
    public var firstRelease: String?
    public var lastRelease: String?
    /// The issue made of it.
    public var issue: String?
    public var calls: [Call]

    /// A step of the way the program has come to it, the last one first.
    public struct Call: Codable, Sendable, Hashable {
        public var file: String?
        public var function: String?
        public var line: Int?
        public var lines: [Line]
        public struct Line: Codable, Sendable, Hashable { public var number: Int; public var text: String }
    }
}

extension Graph {
    struct FaultNode: Decodable, Sendable {
        struct Beat: Decodable, Sendable { var time: Date?; var count: Int? }
        var id: String
        var title, message, culprit, shortId, status, externalUrl: String?
        var count, userCount: Int?
        var firstSeen, lastSeen: Date?
        var frequency: [Beat]?
        static let fields = "id title message culprit shortId status externalUrl count userCount firstSeen lastSeen frequency { time count }"
        var fault: Fault {
            Fault(id: Graph.number(id), title: title ?? "", message: message, culprit: culprit, shortId: shortId, count: count ?? 0, people: userCount ?? 0, firstSeen: firstSeen, lastSeen: lastSeen, status: status?.lowercased() ?? "unresolved",
                  externalUrl: externalUrl, pace: (frequency ?? []).compactMap { b in b.time.map { Fault.Beat(at: $0, count: b.count ?? 0) } })
        }
    }
}

public extension GitLab {
    enum FaultOrder: String, Sendable, CaseIterable { case lastSeen = "last_seen", firstSeen = "first_seen", frequency }

    /// Only of a project that counts them: for any other the server answers with an error.
    @concurrent func faults(_ project: String, search: String = "", by order: FaultOrder = .lastSeen, after: String? = nil, first: Int = 20) async throws -> Slice<Fault> {
        struct C: Decodable, Sendable { var errors: Graph.Nodes<Graph.FaultNode>? }
        struct P: Decodable, Sendable { var sentryErrors: C? }
        struct Answer: Decodable, Sendable { var project: P? }
        let a = try await graphQL("""
        query Faults($path: ID!, $search: String, $sort: String, $after: String, $first: Int) { project(fullPath: $path) { sentryErrors { errors(searchTerm: $search, sort: $sort, after: $after, first: $first) { \
        nodes { \(Graph.FaultNode.fields) } pageInfo { hasNextPage endCursor } } } } }
        """, ["path": .string(project), "search": search.isEmpty ? .null : .string(search), "sort": .string(order.rawValue), "after": after.map(JSON.string) ?? .null, "first": .int(first)], as: Answer.self)
        guard let list = a.project?.sentryErrors?.errors else { throw Failure.notFound }
        return Slice(list.nodes.map(\.fault), next: list.pageInfo.flatMap { $0.hasNextPage ? $0.endCursor : nil })
    }

    @concurrent func fault(_ project: String, _ id: Int) async throws -> FaultStory {
        struct Line: Decodable, Sendable { var line: Int?; var code: String? }
        struct Entry: Decodable, Sendable { var function, fileName, line: String?; var traceContext: [Line]? }
        struct Trace: Decodable, Sendable { var stackTraceEntries: [Entry]? }
        struct More: Decodable, Sendable { var firstReleaseShortVersion, firstReleaseVersion, lastReleaseShortVersion, lastReleaseVersion, gitlabIssuePath: String? }
        struct C: Decodable, Sendable { var errorStackTrace: Trace? }
        struct P: Decodable, Sendable { var one: Graph.FaultNode?; var more: More? }
        struct T: Decodable, Sendable { var sentryErrors: C? }
        struct Answer: Decodable, Sendable { var project: P? }
        struct Way: Decodable, Sendable { var project: T? }
        let of: [String: JSON] = ["path": .string(project), "id": .string("gid://gitlab/Gitlab::ErrorTracking::DetailedError/\(id)")]
        async let trace = try? graphQL("query FaultTrace($path: ID!, $id: GitlabErrorTrackingDetailedErrorID!) { project(fullPath: $path) { sentryErrors { errorStackTrace(id: $id) { stackTraceEntries { function fileName line traceContext { line code } } } } } }", of, as: Way.self)
        let a = try await graphQL("""
        query Fault($path: ID!, $id: GitlabErrorTrackingDetailedErrorID!) { project(fullPath: $path) { one: sentryDetailedError(id: $id) { \(Graph.FaultNode.fields) } \
        more: sentryDetailedError(id: $id) { firstReleaseShortVersion firstReleaseVersion lastReleaseShortVersion lastReleaseVersion gitlabIssuePath } } }
        """, of, as: Answer.self)
        guard let one = a.project?.one else { throw Failure.notFound }
        let more = a.project?.more, calls = await trace?.project?.sentryErrors?.errorStackTrace?.stackTraceEntries ?? []
        return FaultStory(fault: one.fault, firstRelease: more?.firstReleaseShortVersion ?? more?.firstReleaseVersion, lastRelease: more?.lastReleaseShortVersion ?? more?.lastReleaseVersion, issue: more?.gitlabIssuePath, calls: calls.reversed().map { e in
            .init(file: e.fileName, function: e.function, line: e.line.flatMap { Int($0) }, lines: (e.traceContext ?? []).compactMap { l in l.line.map { .init(number: $0, text: l.code ?? "") } })
        })
    }
}
