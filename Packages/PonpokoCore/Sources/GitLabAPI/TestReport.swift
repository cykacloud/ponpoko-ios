import Foundation

/// How the tests of a pipeline went, in numbers: asked first, since a whole report can be large.
public struct TestSummary: Codable, Sendable, Hashable {
    public struct Total: Codable, Sendable, Hashable { public var time: Double?; public var count: Int; public var success: Int?; public var failed: Int?; public var skipped: Int?; public var error: Int? }
    public var total: Total
    /// An error is a test that didn't get as far as failing.
    public var bad: Int { (total.failed ?? 0) + (total.error ?? 0) }
}

/// Every test of a pipeline, by the job that ran it.
public struct TestReport: Codable, Sendable, Hashable {
    public struct Suite: Codable, Sendable, Hashable {
        public var name: String
        public var totalTime: Double?
        /// Why GitLab couldn't read the file with the results.
        public var suiteError: String?
        public var testCases: [Case]?
    }
    public struct Case: Codable, Sendable, Hashable {
        public struct Before: Codable, Sendable, Hashable { public var count: Int; public var baseBranch: String? }
        public var status: String
        public var name: String?
        public var classname: String?
        public var file: String?
        public var executionTime: Double?
        /// Words, or whatever the runner of the tests has put there.
        public var systemOutput: JSON?
        public var stackTrace: String?
        /// How often it has failed on the main branch lately.
        public var recentFailures: Before?

        public var outcome: Outcome { switch status { case "failed", "error": .failed; case "skipped": .skipped; default: .passed } }
        public var output: String? {
            let said = switch systemOutput { case nil, .null?: String?.none; case let .string(s)?: s; case let other?: (try? JSONEncoder().encode(other)).map { String(decoding: $0, as: UTF8.self) } }
            let all = [said, stackTrace].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            return all.isEmpty ? nil : all.joined(separator: "\n\n")
        }
    }
    public enum Outcome: String, Codable, Sendable, CaseIterable { case failed, skipped, passed }

    /// A test in its place: many have the same name, and a list wants each to be itself.
    public struct Row: Sendable, Hashable, Identifiable { public var id: Int; public var suite: String; public var test: Case }

    public var totalTime: Double?
    public var testSuites: [Suite]

    /// The failed ones first, then as the server has them.
    public var rows: [Row] {
        let all = testSuites.flatMap { s in (s.testCases ?? []).map { (s.name, $0) } }.enumerated().map { Row(id: $0.offset, suite: $0.element.0, test: $0.element.1) }
        return Outcome.allCases.flatMap { o in all.filter { $0.test.outcome == o } }
    }
    public var broken: [Suite] { testSuites.filter { $0.suiteError?.isEmpty == false } }
}

public extension Calls {
    static func testSummary(_ id: ProjectID, pipeline: Int) -> Endpoint<TestSummary> { Endpoint(.get, ["projects", id.raw, "pipelines", String(pipeline), "test_report_summary"]) }
    static func testReport(_ id: ProjectID, pipeline: Int) -> Endpoint<TestReport> { Endpoint(.get, ["projects", id.raw, "pipelines", String(pipeline), "test_report"]) }

    /// What a job has left behind stays until somebody takes it away.
    static func keep(_ id: ProjectID, artifactsOf job: Int) -> Endpoint<Nothing> { Endpoint(.post, ["projects", id.raw, "jobs", String(job), "artifacts", "keep"]) }
    static func delete(_ id: ProjectID, artifactsOf job: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "jobs", String(job), "artifacts"]) }
}
