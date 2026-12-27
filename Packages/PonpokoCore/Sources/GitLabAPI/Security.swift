import Foundation

// What scanners find: weaknesses in the code, in what it is built from, in its containers. GitLab shows it in its highest
// tier only, and answers null to everybody else, so the first thing asked is whether there is anything to see.

/// A weakness, as a row and its page show it.
public struct Vulnerability: Codable, Sendable, Hashable, Identifiable {
    public enum State: String, Codable, Sendable, CaseIterable { case detected = "DETECTED", confirmed = "CONFIRMED", dismissed = "DISMISSED", resolved = "RESOLVED" }
    public enum Reason: String, Codable, Sendable, CaseIterable { case risk = "ACCEPTABLE_RISK", mistake = "FALSE_POSITIVE", control = "MITIGATING_CONTROL", tests = "USED_IN_TESTS", unrelated = "NOT_APPLICABLE" }
    public struct Link: Codable, Sendable, Hashable { public var name: String?; public var url: String? }
    /// A file and a line, a package in an image, a page of a site: whatever the scanner looked at.
    public struct Location: Codable, Sendable, Hashable {
        public struct Package: Codable, Sendable, Hashable { public var package: Name?; public var version: String?; public struct Name: Codable, Sendable, Hashable { public var name: String? } }
        public var file: String?
        public var startLine: String?
        public var image: String?
        public var operatingSystem: String?
        public var hostname: String?
        public var path: String?
        public var dependency: Package?

        public var line: Int? { startLine.flatMap(Int.init) }
        /// The package that has it, with its version.
        public var package: String? { dependency?.package?.name.map { [$0, dependency?.version].compactMap(\.self).joined(separator: " ") } }
        public var words: String? {
            if let file { return file + (startLine.map { ":" + $0 } ?? "") }
            return image ?? hostname.map { $0 + (path ?? "") } ?? package
        }
    }
    public struct Mention: Codable, Sendable, Hashable { public var iid: String; public var title: String; public var state: String?; public var webUrl: String? }

    /// `gid://gitlab/Vulnerability/12`; of a finding nobody has looked at yet, its uuid.
    public var id: String
    public var title: String
    public var severity: Severity
    public var state: State
    /// SAST, DEPENDENCY_SCANNING…
    public var kind: String?
    public var detectedAt: Date?
    public var location: Location?
    /// Gone from the main branch: only the state is left to change.
    public var gone: Bool
    public var project: String?
    public var projectName: String?
    // the rest is only on its page
    public var about: String?
    public var solution: String?
    public var scanner: String?
    public var identifiers: [Link]
    public var links: [Link]
    public var reason: Reason?
    public var comment: String?
    public var issues: [Mention]
    public var mergeRequest: Mention?
    /// The commit where its file was looked at.
    public var blob: String?
    public var webUrl: String?

    public var number: Int { Graph.number(id) }
}

/// How many of each severity.
public struct Severities: Codable, Sendable, Hashable {
    public var critical, high, medium, low, info, unknown: Int?
    public subscript(_ s: Severity) -> Int {
        let count = switch s { case .critical: critical; case .high: high; case .medium: medium; case .low: low; case .info: info; case .unknown: unknown }
        return count ?? 0
    }
    public var all: Int { Severity.allCases.reduce(0) { $0 + self[$1] } }
    /// Those worth waking up for.
    public var grave: Int { self[.critical] + self[.high] }
}

public struct VulnerabilityFilter: Codable, Sendable, Hashable {
    public var states: Set<Vulnerability.State> = [.detected, .confirmed]
    public var severities: Set<Severity> = []
    public var kinds: Set<String> = []
    public init() {}
    /// How many conditions stand besides those a person starts with.
    public var count: Int { (states == Self.open ? 0 : 1) + (severities.isEmpty ? 0 : 1) + (kinds.isEmpty ? 0 : 1) }
    static let open: Set<Vulnerability.State> = [.detected, .confirmed]
    /// The kinds of scanners, as GitLab calls them.
    public static let kinds = ["SAST", "SECRET_DETECTION", "DEPENDENCY_SCANNING", "CONTAINER_SCANNING", "DAST", "API_FUZZING", "COVERAGE_FUZZING"]

    var variables: [String: JSON] {
        var v: [String: JSON] = ["state": .list(states.map(\.rawValue).sorted().map(JSON.string))]
        if !severities.isEmpty { v["severity"] = .list(severities.map(\.rawValue).sorted().map(JSON.string)) }
        if !kinds.isEmpty { v["kind"] = .list(kinds.sorted().map(JSON.string)) }
        return v
    }
}

/// Something a project is built from.
public struct Component: Codable, Sendable, Hashable, Identifiable {
    public struct Weakness: Codable, Sendable, Hashable { public var id: Int?; public var name: String?; public var severity: String? }
    public struct License: Codable, Sendable, Hashable { public var name: String? }
    public var name: String
    public var version: String?
    public var packageManager: String?
    public var dependencyFilePath: String?
    public var vulnerabilities: [Weakness]?
    public var licenses: [License]?
    public var id: String { [packageManager, name, version, dependencyFilePath].compactMap(\.self).joined(separator: " ") }
    public var worst: Severity? { vulnerabilities?.compactMap { $0.severity.flatMap { Severity(rawValue: $0.uppercased()) } }.max() }
}

public extension Calls {
    /// An issue about a weakness, tied to it.
    static func tie(vulnerability id: Int, to issue: Int, of project: Int) -> Endpoint<Nothing> { Endpoint(.post, ["vulnerabilities", String(id), "issue_links"], query: ["target_project_id": String(project), "target_issue_iid": String(issue), "link_type": "related"]) }
    static func components(_ id: ProjectID) -> Endpoint<[Component]> { Endpoint(.get, ["projects", id.raw, "dependencies"]) }
}

extension Graph {
    struct Weakness: Decodable, Sendable {
        struct Scanner: Decodable, Sendable { var name: String? }
        struct Issue: Decodable, Sendable { var issue: Vulnerability.Mention? }
        struct Place: Decodable, Sendable { var blobPath: String? }
        var id, uuid, title, name, description, solution, webUrl, stateComment: String?
        var severity: Severity?, state: Vulnerability.State?, reportType: String?, detectedAt: Date?, resolvedOnDefaultBranch: Bool?
        var location: Vulnerability.Location?, blob: Place?, project: Path?, scanner: Scanner?
        var identifiers, links: [Vulnerability.Link]?, dismissalReason: Vulnerability.Reason?
        var issueLinks: Nodes<Issue>?, mergeRequest: Vulnerability.Mention?

        var whole: Vulnerability {
            Vulnerability(id: id ?? uuid ?? title ?? "", title: title ?? name ?? "", severity: severity ?? .unknown, state: state ?? .detected, kind: reportType, detectedAt: detectedAt, location: location, gone: resolvedOnDefaultBranch ?? false,
                          project: project?.fullPath, projectName: project?.name, about: description, solution: solution, scanner: scanner?.name, identifiers: identifiers ?? [], links: links ?? [], reason: dismissalReason, comment: stateComment,
                          issues: issueLinks?.nodes.compactMap(\.issue) ?? [], mergeRequest: mergeRequest, blob: blob?.blobPath, webUrl: webUrl)
        }
    }
    /// A location is one of eight types with fields of their own.
    static let spot = """
        location { ... on VulnerabilityLocationSast { file startLine } ... on VulnerabilityLocationSecretDetection { file startLine } ... on VulnerabilityLocationDependencyScanning { file dependency { version package { name } } } \
        ... on VulnerabilityLocationContainerScanning { image operatingSystem dependency { version package { name } } } ... on VulnerabilityLocationDast { hostname path } }
        """
    static let weakness = "id title severity state reportType detectedAt resolvedOnDefaultBranch project { fullPath name } \(spot)"
}

public extension GitLab {
    /// How many weaknesses stand open; nil where this GitLab has nothing of the kind, or it isn't for this person.
    @concurrent func severities(in space: Space, path: String, _ filter: VulnerabilityFilter = VulnerabilityFilter()) async throws -> Severities? {
        struct S: Decodable, Sendable { var vulnerabilitySeveritiesCount: Severities? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let a = try await graphQL("""
            query Severities($path: ID!, $state: [VulnerabilityState!], $severity: [VulnerabilitySeverity!], $kind: [VulnerabilityReportType!]) { \(space.field)(fullPath: $path) { \
            vulnerabilitySeveritiesCount(state: $state, severity: $severity, reportType: $kind) { critical high medium low info unknown } } }
            """, filter.variables.merging(["path": .string(path)]) { $1 }, as: Answer.self)
        return (a.project ?? a.group)?.vulnerabilitySeveritiesCount
    }

    /// Empty where there is nothing of the kind as well: whether there is, `severities` tells.
    @concurrent func vulnerabilities(in space: Space, path: String, _ filter: VulnerabilityFilter, after: String? = nil) async throws -> Slice<Vulnerability> {
        struct S: Decodable, Sendable { var vulnerabilities: Graph.Nodes<Graph.Weakness>? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let a = try await graphQL("""
            query Vulnerabilities($path: ID!, $state: [VulnerabilityState!], $severity: [VulnerabilitySeverity!], $kind: [VulnerabilityReportType!], $after: String) { \(space.field)(fullPath: $path) { \
            vulnerabilities(state: $state, severity: $severity, reportType: $kind, sort: severity_desc, first: 30, after: $after) { nodes { \(Graph.weakness) } pageInfo { hasNextPage endCursor } } } }
            """, filter.variables.merging(["path": .string(path), "after": after.map(JSON.string) ?? .null]) { $1 }, as: Answer.self)
        guard let list = (a.project ?? a.group)?.vulnerabilities else { throw Failure.forbidden(message: nil, scope: false) }
        return Slice(list.nodes.map(\.whole), next: list.pageInfo.flatMap { $0.hasNextPage ? $0.endCursor : nil })
    }

    @concurrent func vulnerability(_ number: Int) async throws -> Vulnerability {
        struct Answer: Decodable, Sendable { var vulnerability: Graph.Weakness? }
        let mention = "iid title state webUrl"
        let a = try await graphQL("""
            query Vulnerability($id: VulnerabilityID!) { vulnerability(id: $id) { \(Graph.weakness) description solution webUrl stateComment dismissalReason scanner { name } identifiers { name url } links { name url } \
            blob: location { ... on VulnerabilityLocationSast { blobPath } ... on VulnerabilityLocationSecretDetection { blobPath } ... on VulnerabilityLocationDependencyScanning { blobPath } } \
            issueLinks(first: 20) { nodes { issue { \(mention) } } } mergeRequest { \(mention) } } }
            """, ["id": .string("gid://gitlab/Vulnerability/\(number)")], as: Answer.self)
        guard let found = a.vulnerability else { throw Failure.notFound }
        return found.whole
    }

    /// `why` and `comment` go with a dismissal; a confirmation and a resolution take a comment since 17.0 as well.
    @concurrent func set(_ state: Vulnerability.State, of id: String, because why: Vulnerability.Reason? = nil, _ comment: String = "") async throws {
        let (name, mutation) = switch state {
        case .confirmed: ("ConfirmVulnerability", "vulnerabilityConfirm")
        case .dismissed: ("DismissVulnerability", "vulnerabilityDismiss")
        case .resolved: ("ResolveVulnerability", "vulnerabilityResolve")
        case .detected: ("ReopenVulnerability", "vulnerabilityRevertToDetected")
        }
        var input: [String: JSON] = ["id": .string(id)]
        if !comment.isEmpty { input["comment"] = .string(comment) }
        if state == .dismissed, let why { input["dismissalReason"] = .string(why.rawValue) }
        try await tell(name, mutation, mutation.prefix(1).uppercased() + mutation.dropFirst() + "Input", input)
    }

    /// What the scanners of one pipeline have found; nil where the server doesn't say.
    @concurrent func findings(_ project: String, pipeline iid: Int, after: String? = nil) async throws -> Slice<Vulnerability>? {
        struct P: Decodable, Sendable { var pipeline: R? }
        struct R: Decodable, Sendable { var securityReportFindings: Graph.Nodes<Graph.Weakness>? }
        struct Answer: Decodable, Sendable { var project: P? }
        let a = try await graphQL("""
            query Findings($path: ID!, $iid: ID!, $after: String) { project(fullPath: $path) { pipeline(iid: $iid) { securityReportFindings(first: 50, after: $after) { \
            nodes { uuid title severity state reportType description solution scanner { name } identifiers { name url } links { name url } \(Graph.spot) } pageInfo { hasNextPage endCursor } } } } }
            """, ["path": .string(project), "iid": .string(String(iid)), "after": after.map(JSON.string) ?? .null], as: Answer.self)
        guard let list = a.project?.pipeline?.securityReportFindings else { return nil }
        return Slice(list.nodes.map(\.whole), next: list.pageInfo.flatMap { $0.hasNextPage ? $0.endCursor : nil })
    }
}
