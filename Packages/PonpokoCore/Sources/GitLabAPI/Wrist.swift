import Foundation

/// What a watch asks for: only what fits on it. Half of the watches count in 32 bits, and the numbers of to-dos, pipelines
/// and jobs on gitlab.com have long outgrown them, so none of these is an `Int` here.
public enum Wrist {
    /// A to-do.
    public struct Errand: Codable, Sendable, Hashable, Identifiable {
        public var id: Int64
        public var actionName: String
        public var targetType: String
        public var body: String?
        public var createdAt: Date
        public var author: Name?
        public var project: Home?
        public var target: Target?
        public struct Home: Codable, Sendable, Hashable { public var name: String; public var pathWithNamespace: String? }
        public struct Target: Codable, Sendable, Hashable { public var iid: Int?; public var title: String? }

        public var title: String { target?.title ?? body ?? "" }
        /// The merge request it is about.
        public var review: (project: ProjectID, iid: Int)? { if targetType == "MergeRequest", let path = project?.pathWithNamespace, let iid = target?.iid { (ProjectID(path: path), iid) } else { nil } }
    }
    public struct Name: Codable, Sendable, Hashable { public var username: String; public var name: String }

    public struct Review: Codable, Sendable, Hashable {
        public var iid: Int
        public var title: String
        public var description: String?
        public var state: String
        public var draft: Bool?
        public var author: Name?
        public var sourceBranch: String
        public var targetBranch: String
        public var sha: String?
        public var hasConflicts: Bool?
        public var changesCount: String?
        public var headPipeline: Run?
        public struct Run: Codable, Sendable, Hashable { public var status: String }
    }

    /// A project with its newest pipeline.
    public struct Beat: Codable, Sendable, Hashable, Identifiable {
        /// `gid://gitlab/Ci::Pipeline/12`
        public var id: String
        public var project: String
        public var name: String
        public var status: String
        public var ref: String?
        public var at: Date
        public init(id: String, project: String, name: String, status: String, ref: String?, at: Date) { (self.id, self.project, self.name, self.status, self.ref, self.at) = (id, project, name, status, ref, at) }
    }
    /// A pipeline by stages.
    public struct Course: Codable, Sendable, Hashable {
        public var status: String
        public var ref: String?
        public var commit: String?
        public var startedAt: Date?
        public var duration: Double?
        public var stages: [Stage]
        public struct Stage: Codable, Sendable, Hashable { public var name: String; public var status: String; public var jobs: [Job] }
        public struct Job: Codable, Sendable, Hashable { public var name: String; public var status: String; public var duration: Double? }
        public var going: Bool { ["created", "waiting_for_resource", "preparing", "waiting_for_callback", "pending", "running", "canceling"].contains(status) }
    }
}

public extension Calls {
    static func errands() -> Endpoint<[Wrist.Errand]> { Endpoint(.get, ["todos"], query: ["state": "pending"]) }
    static func done(errand id: Int64) -> Endpoint<Nothing> { Endpoint(.post, ["todos", String(id), "mark_as_done"]) }
    static func look(_ id: ProjectID, _ iid: Int) -> Endpoint<Wrist.Review> { Endpoint(.get, ["projects", id.raw, "merge_requests", String(iid)]) }
}

public extension GitLab {
    @concurrent func beats(_ count: Int = 12) async throws -> [Wrist.Beat] {
        struct Answer: Decodable, Sendable { var projects: Graph.Nodes<P>?; struct P: Decodable, Sendable { var fullPath, name: String; var pipelines: Graph.Nodes<Run>? } }
        struct Run: Decodable, Sendable { var id, status: String; var ref: String?; var createdAt: Date }
        let a = try await graphQL("query Pulses($n: Int) { projects(membership: true, sort: \"latest_activity_desc\", first: $n) { nodes { fullPath name pipelines(first: 1) { nodes { id status ref createdAt } } } } }", ["n": .int(count)], as: Answer.self)
        return (a.projects?.nodes ?? []).compactMap { p in p.pipelines?.nodes.first.map { Wrist.Beat(id: $0.id, project: p.fullPath, name: p.name, status: $0.status.lowercased(), ref: $0.ref, at: $0.createdAt) } }.sorted { $0.at > $1.at }
    }

    @concurrent func course(_ beat: Wrist.Beat) async throws -> Wrist.Course {
        struct Answer: Decodable, Sendable { var project: P?; struct P: Decodable, Sendable { var pipeline: Whole? } }
        struct Title: Decodable, Sendable { var title: String? }
        struct Whole: Decodable, Sendable { var status: String, ref: String?, startedAt: Date?, duration: Double?, commit: Title?, stages: Graph.Nodes<Stage>? }
        struct Stage: Decodable, Sendable { var name, status: String?; var jobs: Graph.Nodes<Job>? }
        struct Job: Decodable, Sendable { var name, status: String?; var duration: Double? }
        let a = try await graphQL("""
        query Flow($path: ID!, $id: CiPipelineID!) { project(fullPath: $path) { pipeline(id: $id) { status ref startedAt duration commit { title } \
        stages { nodes { name status jobs(first: 50) { nodes { name status duration } } } } } } }
        """, ["path": .string(beat.project), "id": .string(beat.id)], as: Answer.self)
        guard let p = a.project?.pipeline else { throw Failure.notFound }
        return Wrist.Course(status: p.status.lowercased(), ref: p.ref, commit: p.commit?.title, startedAt: p.startedAt, duration: p.duration, stages: (p.stages?.nodes ?? []).map { s in
            Wrist.Course.Stage(name: s.name ?? "", status: (s.status ?? "created").lowercased(), jobs: (s.jobs?.nodes ?? []).map { Wrist.Course.Job(name: $0.name ?? "", status: ($0.status ?? "created").lowercased(), duration: $0.duration) })
        })
    }
}
