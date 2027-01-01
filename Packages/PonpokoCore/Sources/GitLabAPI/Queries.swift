import Foundation

// What takes one GraphQL query instead of many calls. Only fields of the free edition since GitLab 17.0 are asked for: one
// unknown field would fail the whole answer.

/// A part of a list, and where the next part starts.
public struct Slice<Item: Codable & Sendable>: Codable, Sendable {
    public var items: [Item]
    public var next: String?
    public init(_ items: [Item], next: String? = nil) { self.items = items; self.next = next }
    public init(_ page: Page<Item>) { self.init(page.items, next: page.next.map(String.init)) }
}

/// A merge request as a row shows it.
public struct Brief: Codable, Sendable, Hashable, Identifiable {
    public var project: String
    public var iid: Int
    public var title: String
    public var draft: Bool
    /// opened, closed, merged, locked
    public var state: String
    public var webUrl: String
    public var author: User?
    public var reviewers: [User]
    public var createdAt: Date
    public var updatedAt: Date?
    public var source: String
    public var target: String
    public var comments: Int
    public var conflicts: Bool
    public var approved: Bool
    public var pipeline: String?
    public var labels: [Label]
    public var added: Int?
    public var removed: Int?

    public var id: String { "\(project)!\(iid)" }
    public var place: Place { .mergeRequest(ProjectID(path: project), iid) }

    public init(_ m: MergeRequest) {
        project = m.reference.split(separator: "!").first.map(String.init) ?? String(m.projectId)
        iid = m.iid
        title = m.title
        draft = m.draft ?? false
        state = m.state
        webUrl = m.webUrl
        author = m.author
        reviewers = m.reviewers ?? []
        createdAt = m.createdAt
        updatedAt = m.updatedAt
        source = m.sourceBranch
        target = m.targetBranch
        comments = m.userNotesCount ?? 0
        conflicts = m.hasConflicts ?? false
        approved = m.detailedMergeStatus == "mergeable"
        pipeline = m.headPipeline?.status
        labels = m.labels ?? []
    }

    init(_ g: Graph.MR) {
        project = g.project.fullPath
        iid = Int(g.iid) ?? 0
        title = g.title
        draft = g.draft
        state = g.state.lowercased()
        webUrl = g.webUrl ?? ""
        author = g.author?.user
        reviewers = g.reviewers?.nodes.map(\.user) ?? []
        createdAt = g.createdAt
        updatedAt = g.updatedAt
        source = g.sourceBranch
        target = g.targetBranch
        comments = g.userNotesCount ?? 0
        conflicts = g.conflicts
        approved = g.approved
        pipeline = g.headPipeline?.status.lowercased()
        labels = g.labels?.nodes.map { Label(name: $0.title, color: $0.color) } ?? []
        added = g.diffStatsSummary?.additions
        removed = g.diffStatsSummary?.deletions
    }
}

/// What waits for me and what I wait for.
public struct Reviews: Codable, Sendable, Hashable {
    public var toReview: [Brief]
    public var assigned: [Brief]
    public var created: [Brief]
}

/// A project with its newest pipeline.
public struct Pulse: Codable, Sendable, Hashable, Identifiable {
    public var project: String
    public var name: String
    public var avatar: String?
    public var pipeline: Pipeline
    public var id: Int { pipeline.id }
    public init(project: String, name: String, avatar: String? = nil, pipeline: Pipeline) { self.project = project; self.name = name; self.avatar = avatar; self.pipeline = pipeline }
}

/// A pipeline by stages, in the order they run.
public struct Flow: Codable, Sendable, Hashable {
    public var pipeline: Pipeline
    public var stages: [Stage]
    public var downstream: [Child]
    public var cancelable: Bool
    public var retryable: Bool
    public var commit: String?

    public struct Stage: Codable, Sendable, Hashable, Identifiable {
        public var name: String
        public var status: String
        public var jobs: [Step]
        public var id: String { name }
        public init(name: String, status: String, jobs: [Step]) { self.name = name; self.status = status; self.jobs = jobs }
    }
    public struct Step: Codable, Sendable, Hashable, Identifiable {
        public var id: Int
        public var name: String
        public var status: String
        public var allowFailure: Bool
        public var playable: Bool
        public var retryable: Bool
        public var cancelable: Bool
        public var duration: Double?
        public var startedAt: Date?
    }
    public struct Child: Codable, Sendable, Hashable, Identifiable { public var id: Int; public var status: String; public var project: String; public var name: String }

    public init(pipeline: Pipeline, stages: [Stage], downstream: [Child] = [], cancelable: Bool = false, retryable: Bool = false, commit: String? = nil) { self.pipeline = pipeline; self.stages = stages; self.downstream = downstream; self.cancelable = cancelable; self.retryable = retryable; self.commit = commit }

    /// Still going, so worth asking about again.
    public var going: Bool { ["created", "waiting_for_resource", "preparing", "waiting_for_callback", "pending", "running", "canceling"].contains(pipeline.status) }
}

/// Why a merge request can't be merged, file by file.
public struct Conflicts: Codable, Sendable, Hashable {
    /// has_conflicts, no_conflicts, unchecked, branch_missing, no_push_access
    public var status: String
    public var files: [File]

    public struct File: Codable, Sendable, Hashable, Identifiable {
        public var ours: String
        public var theirs: String
        /// The whole file with git's marks in it; nil when it isn't text.
        public var text: String?
        /// nil when it can only be settled as a whole.
        public var places: [Spot]?
        public var id: String { ours + "\u{0}" + theirs }
    }
    public struct Spot: Codable, Sendable, Hashable, Identifiable { public var id: String; public var ours: [String]; public var theirs: [String] }

    public enum Answer: Sendable, Hashable {
        /// For every place: true keeps the lines of the source branch, false those of the target.
        case sides([(String, Bool)])
        case text(String)

        public static func == (a: Answer, b: Answer) -> Bool { a.json == b.json }
        public func hash(into hasher: inout Hasher) { hasher.combine(json) }
        var json: [String: JSON] {
            switch self {
            case let .sides(list): ["sections": .list(list.map { .map(["sectionId": .string($0.0), "resolution": .string($0.1 ? "OURS" : "THEIRS")]) })]
            case let .text(text): ["content": .string(text)]
            }
        }
    }
}

/// Emoji people put under a merge request or an issue, and under each comment.
public struct Cheers: Codable, Sendable, Hashable {
    public struct One: Codable, Sendable, Hashable, Identifiable {
        public var name: String
        public var people: [String]
        public var id: String { name }
        public init(name: String, people: [String]) { self.name = name; self.people = people }
    }
    /// What GraphQL calls the thing itself.
    public var subject: String
    public var own: [One]
    /// By the comment's number.
    public var notes: [Int: [One]]

    static func gathered(_ all: [(String, String)]) -> [One] {
        var out: [One] = []
        for (name, who) in all { if let i = out.firstIndex(where: { $0.name == name }) { out[i].people.append(who) } else { out.append(One(name: name, people: [who])) } }
        return out
    }
}

enum Graph {
    struct Nodes<N: Decodable & Sendable>: Decodable, Sendable { var nodes: [N]; var pageInfo: PageInfo? }
    struct PageInfo: Decodable, Sendable { var hasNextPage: Bool; var endCursor: String? }
    struct Path: Decodable, Sendable { var fullPath: String; var name: String? }
    struct Tag: Decodable, Sendable { var title: String; var color: String }
    struct Status: Decodable, Sendable { var status: String }
    struct Stats: Decodable, Sendable { var additions: Int; var deletions: Int }
    struct Person: Decodable, Sendable {
        var id: String, username: String, name: String, avatarUrl: String?
        var user: User { User(id: Graph.number(id), username: username, name: name, avatarUrl: avatarUrl) }
    }
    struct MR: Decodable, Sendable {
        var iid: String, title: String, draft: Bool, state: String, webUrl: String?, project: Path, author: Person?, reviewers: Nodes<Person>?
        var createdAt: Date, updatedAt: Date?, sourceBranch: String, targetBranch: String, userNotesCount: Int?, conflicts: Bool, approved: Bool
        var headPipeline: Status?, labels: Nodes<Tag>?, diffStatsSummary: Stats?
    }
    struct Run: Decodable, Sendable {
        var id: String, iid: String, status: String, ref: String?, sha: String?, name: String?, source: String?, createdAt: Date, startedAt: Date?, finishedAt: Date?, duration: Double?, user: Person?
        var pipeline: Pipeline {
            Pipeline(id: Graph.number(id), iid: Int(iid), status: status.lowercased(), source: source, ref: ref, sha: sha ?? "", name: name,
                     createdAt: createdAt, startedAt: startedAt, finishedAt: finishedAt, duration: duration, user: user?.user)
        }
    }

    /// The number at the end of `gid://gitlab/User/12`.
    static func number(_ gid: String) -> Int { Int(gid.split(separator: "/").last ?? "") ?? 0 }

    static let person = "id username name avatarUrl"
    static let row = """
    fragment Row on MergeRequest { iid title draft state webUrl project { fullPath } author { \(person) } reviewers(first: 5) { nodes { \(person) } } \
    createdAt updatedAt sourceBranch targetBranch userNotesCount conflicts approved headPipeline { status } labels(first: 6) { nodes { title color } } diffStatsSummary { additions deletions } }
    """
    static let run = "id iid status ref sha name source createdAt startedAt finishedAt duration user { \(person) }"
}

public extension GitLab {
    @concurrent func reviews() async throws -> Reviews {
        struct Answer: Decodable, Sendable { var currentUser: Me?; struct Me: Decodable, Sendable { var review, assigned, created: Graph.Nodes<Graph.MR> } }
        let list = "(state: opened, sort: UPDATED_DESC, first: 40) { nodes { ...Row } }"
        let a = try await graphQL("query Reviews { currentUser { review: reviewRequestedMergeRequests\(list) assigned: assignedMergeRequests\(list) created: authoredMergeRequests\(list) } } \(Graph.row)", as: Answer.self)
        guard let me = a.currentUser else { throw Failure.signedOut }
        return Reviews(toReview: me.review.nodes.map(Brief.init), assigned: me.assigned.nodes.map(Brief.init), created: me.created.nodes.map(Brief.init))
    }

    /// `state`: opened, merged, closed, all.
    @concurrent func mergeRequests(in project: String, state: String, search: String? = nil, after: String? = nil) async throws -> Slice<Brief> {
        // a project's list in GraphQL can't be searched by words
        if let search, !search.isEmpty {
            let found = try await Slice(page(Calls.mergeRequests(in: ProjectID(path: project), state: state, search: search), after.flatMap(Int.init) ?? 1))
            return Slice(found.items.map(Brief.init), next: found.next)
        }
        struct Answer: Decodable, Sendable { var project: P?; struct P: Decodable, Sendable { var mergeRequests: Graph.Nodes<Graph.MR> } }
        let a = try await graphQL("""
        query ProjectReviews($path: ID!, $state: MergeRequestState, $after: String) { project(fullPath: $path) { \
        mergeRequests(state: $state, sort: UPDATED_DESC, first: 30, after: $after) { nodes { ...Row } pageInfo { hasNextPage endCursor } } } } \(Graph.row)
        """, ["path": .string(project), "state": state == "all" ? .null : .string(state), "after": after.map(JSON.string) ?? .null], as: Answer.self)
        guard let list = a.project?.mergeRequests else { throw Failure.notFound }
        return Slice(list.nodes.map(Brief.init), next: list.pageInfo.flatMap { $0.hasNextPage ? $0.endCursor : nil })
    }

    /// The picture of who wrote a commit, the same as on the site: GraphQL knows a person by any of their emails, the call of
    /// the API only by the one they show to everybody.
    @concurrent func portrait(of commit: Commit, in project: String) async throws -> Portrait {
        struct Answer: Decodable, Sendable {
            var project: P?
            struct P: Decodable, Sendable { var repository: R? }
            struct R: Decodable, Sendable { var commit: C? }
            struct C: Decodable, Sendable { var authorGravatar: String?; var author: Portrait? }
        }
        let query = "query Author($path: ID!, $sha: String!) { project(fullPath: $path) { repository { commit(ref: $sha) { authorGravatar author { avatarUrl } } } } }"
        if let found = try? await graphQL(query, ["path": .string(project), "sha": .string(commit.id)], as: Answer.self).project?.repository?.commit {
            return Portrait(avatarUrl: found.author?.avatarUrl ?? found.authorGravatar)
        }
        // an older server doesn't know the field
        guard let email = commit.authorEmail else { return Portrait(avatarUrl: nil) }
        return try await get(Calls.portrait(of: email))
    }

    /// The newest pipeline of each project the person has been active in.
    @concurrent func pulses(_ count: Int = 12) async throws -> [Pulse] {
        struct Answer: Decodable, Sendable { var projects: Graph.Nodes<P>?; struct P: Decodable, Sendable { var fullPath, name: String; var avatarUrl: String?; var pipelines: Graph.Nodes<Graph.Run>? } }
        let a = try await graphQL("query Pulses($n: Int) { projects(membership: true, sort: \"latest_activity_desc\", first: $n) { nodes { fullPath name avatarUrl pipelines(first: 1) { nodes { \(Graph.run) } } } } }",
                                  ["n": .int(count)], as: Answer.self)
        return (a.projects?.nodes ?? []).compactMap { p in p.pipelines?.nodes.first.map { Pulse(project: p.fullPath, name: p.name, avatar: p.avatarUrl, pipeline: $0.pipeline) } }
            .sorted { ($0.pipeline.createdAt ?? .distantPast) > ($1.pipeline.createdAt ?? .distantPast) }
    }

    /// How the last finished pipeline of the default branch ended, in each project the person has been active in.
    @concurrent func mains(_ count: Int = 20) async throws -> [Pulse] {
        struct Answer: Decodable, Sendable { var projects: Graph.Nodes<P>? }
        struct P: Decodable, Sendable { var fullPath, name: String; var avatarUrl: String?; var repository: R?; var pipelines: Graph.Nodes<Graph.Run>?; struct R: Decodable, Sendable { var rootRef: String? } }
        let a = try await graphQL("query Mains($n: Int) { projects(membership: true, sort: \"latest_activity_desc\", first: $n) { nodes { fullPath name avatarUrl repository { rootRef } pipelines(first: 10) { nodes { \(Graph.run) } } } } }",
                                  ["n": .int(count)], as: Answer.self)
        return (a.projects?.nodes ?? []).compactMap { p in
            guard let root = p.repository?.rootRef, let last = p.pipelines?.nodes.first(where: { $0.ref == root && ["SUCCESS", "FAILED"].contains($0.status.uppercased()) }) else { return nil }
            return Pulse(project: p.fullPath, name: p.name, avatar: p.avatarUrl, pipeline: last.pipeline)
        }
    }

    @concurrent func flow(_ project: String, pipeline id: Int) async throws -> Flow {
        struct Answer: Decodable, Sendable { var project: P?; struct P: Decodable, Sendable { var pipeline: Whole? } }
        struct Title: Decodable, Sendable { var title: String? }
        struct Whole: Decodable, Sendable {
            var id: String, iid: String, status: String, ref: String?, sha: String?, name: String?, source: String?, createdAt: Date, startedAt: Date?, finishedAt: Date?, duration: Double?, user: Graph.Person?
            var cancelable: Bool, retryable: Bool, commit: Title?, stages: Graph.Nodes<Stage>?, downstream: Graph.Nodes<Child>?
        }
        struct Stage: Decodable, Sendable { var name: String?; var status: String?; var jobs: Graph.Nodes<Step>? }
        struct Step: Decodable, Sendable { var id: String?; var name: String?; var status: String?; var allowFailure, playable, retryable, cancelable: Bool; var duration: Double?; var startedAt: Date? }
        struct Child: Decodable, Sendable { var id: String; var status: String; var project: Graph.Path? }
        func ask(_ kind: String, _ name: String, _ value: String) async throws -> Answer { try await graphQL("""
        query Flow($path: ID!, $id: \(kind)!) { project(fullPath: $path) { pipeline(\(name): $id) { \(Graph.run) cancelable retryable commit { title } \
        stages { nodes { name status jobs(first: 100) { nodes { id name status allowFailure playable retryable cancelable duration startedAt } } } } \
        downstream { nodes { id status project { fullPath name } } } } } }
        """, ["path": .string(project), "id": .string(value)], as: Answer.self) }
        let a: Answer
        do { a = try await ask("CiPipelineID", "id", "gid://gitlab/Ci::Pipeline/\(id)") } catch Failure.invalid {
            // before 17.2 a pipeline is known there only by its number in the project
            guard let iid = try await get(Calls.pipeline(ProjectID(path: project), id)).iid else { throw Failure.notFound }
            a = try await ask("ID", "iid", String(iid))
        }
        guard let p = a.project?.pipeline else { throw Failure.notFound }
        let run = Graph.Run(id: p.id, iid: p.iid, status: p.status, ref: p.ref, sha: p.sha, name: p.name, source: p.source, createdAt: p.createdAt, startedAt: p.startedAt, finishedAt: p.finishedAt, duration: p.duration, user: p.user)
        return Flow(pipeline: run.pipeline, stages: (p.stages?.nodes ?? []).map { s in
            Flow.Stage(name: s.name ?? "", status: (s.status ?? "created").lowercased(), jobs: (s.jobs?.nodes ?? []).compactMap { j in
                j.id.map { Flow.Step(id: Graph.number($0), name: j.name ?? "", status: (j.status ?? "created").lowercased(), allowFailure: j.allowFailure, playable: j.playable, retryable: j.retryable, cancelable: j.cancelable, duration: j.duration, startedAt: j.startedAt) }
            })
        }, downstream: (p.downstream?.nodes ?? []).map { Flow.Child(id: Graph.number($0.id), status: $0.status.lowercased(), project: $0.project?.fullPath ?? "", name: $0.project?.name ?? "") },
        cancelable: p.cancelable, retryable: p.retryable, commit: p.commit?.title)
    }

    @concurrent func conflicts(_ project: String, _ iid: Int) async throws -> Conflicts {
        struct Answer: Decodable, Sendable { var project: P?; struct P: Decodable, Sendable { var mergeRequest: M? } }
        struct M: Decodable, Sendable { var conflictStatus: String?; var conflictFiles: [F]? }
        struct F: Decodable, Sendable { var content: String?; var ourPath, theirPath: String?; var sections: [S]? }
        struct S: Decodable, Sendable { var sectionId: String; var ourLines, theirLines: [String] }
        let a = try await graphQL("""
        query Conflicts($path: ID!, $iid: String!) { project(fullPath: $path) { mergeRequest(iid: $iid) { conflictStatus \
        conflictFiles { content ourPath theirPath sections { sectionId ourLines theirLines } } } } }
        """, ["path": .string(project), "iid": .string(String(iid))], as: Answer.self)
        guard let mr = a.project?.mergeRequest else { throw Failure.notFound }
        return Conflicts(status: (mr.conflictStatus ?? "unchecked").lowercased(), files: (mr.conflictFiles ?? []).map { f in
            Conflicts.File(ours: f.ourPath ?? f.theirPath ?? "", theirs: f.theirPath ?? f.ourPath ?? "", text: f.content, places: f.sections?.map { Conflicts.Spot(id: $0.sectionId, ours: $0.ourLines, theirs: $0.theirLines) })
        })
    }

    /// Makes the merge commit in the source branch. Every file that has a conflict must be answered.
    @concurrent func resolve(_ project: String, _ iid: Int, _ answers: [(Conflicts.File, Conflicts.Answer)], message: String?) async throws {
        struct Answer: Decodable, Sendable { var mergeRequestResolveConflicts: Said?; struct Said: Decodable, Sendable { var errors: [String] } }
        var input: [String: JSON] = ["projectPath": .string(project), "iid": .string(String(iid))]
        input["files"] = .list(answers.map { file, answer in .map(answer.json.merging(["ourPath": .string(file.ours), "theirPath": .string(file.theirs)]) { a, _ in a }) })
        if let message, !message.isEmpty { input["commitMessage"] = .string(message) }
        let a = try await graphQL("mutation ResolveConflicts($input: MergeRequestResolveConflictsInput!) { mergeRequestResolveConflicts(input: $input) { errors } }", ["input": .map(input)], as: Answer.self)
        if let first = a.mergeRequestResolveConflicts?.errors.first { throw Failure.invalid(message: first) }
    }

    @concurrent func cheers(_ project: String, _ on: Calls.Subject) async throws -> Cheers {
        struct Answer: Decodable, Sendable { var project: P?; var group: G?; struct P: Decodable, Sendable { var mergeRequest: S?; var issue: S? }; struct G: Decodable, Sendable { var epic: S? } }
        struct Who: Decodable, Sendable { var username: String }
        struct Award: Decodable, Sendable { var name: String; var user: Who }
        struct N: Decodable, Sendable { var id: String; var awardEmoji: Graph.Nodes<Award>? }
        struct S: Decodable, Sendable { var id: String; var awardEmoji: Graph.Nodes<Award>?; var notes: Graph.Nodes<N>? }
        let award = "awardEmoji(first: 50) { nodes { name user { username } } }", notes = "notes(filter: ONLY_COMMENTS, first: 100) { nodes { id \(award) } }"
        let (field, iid) = switch on { case let .mergeRequest(_, n): ("mergeRequest(iid: $iid) { id \(award) \(notes) }", n); case let .issue(_, n): ("issue(iid: $iid) { id \(notes) }", n); case let .epic(_, _, n): ("epic(iid: $iid) { id \(notes) }", n) }
        var grouped = false
        if case .epic = on { grouped = true }
        async let asked = graphQL("query Cheers($path: ID!, $iid: \(grouped ? "ID" : "String!")) { \(grouped ? "group" : "project")(fullPath: $path) { \(field) } }", ["path": .string(project), "iid": .string(String(iid))], as: Answer.self)
        // an issue and an epic tell their own only in REST
        var own: [(String, String)]?
        if case .mergeRequest = on {} else { own = try await all(Calls.reactions(on)).map { ($0.name, $0.user?.username ?? "") } }
        let a = try await asked
        guard let found = a.project?.mergeRequest ?? a.project?.issue ?? a.group?.epic else { throw Failure.notFound }
        func pairs(_ list: Graph.Nodes<Award>?) -> [(String, String)] { (list?.nodes ?? []).map { ($0.name, $0.user.username) } }
        return Cheers(subject: found.id, own: Cheers.gathered(own ?? pairs(found.awardEmoji)),
                      notes: Dictionary((found.notes?.nodes ?? []).filter { $0.awardEmoji?.nodes.isEmpty == false }.map { (Graph.number($0.id), Cheers.gathered(pairs($0.awardEmoji))) }) { a, _ in a })
    }

    /// The pictures a group and those over it have made into emoji, by name.
    @concurrent func emoji(of group: String) async throws -> [String: String] {
        struct One: Decodable, Sendable { var name: String; var url: String }
        struct G: Decodable, Sendable { var customEmoji: Graph.Nodes<One>? }
        struct Answer: Decodable, Sendable { var group: G? }
        let a = try await graphQL("query OwnEmoji($path: ID!) { group(fullPath: $path) { customEmoji(includeAncestorGroups: true, first: 100) { nodes { name url } } } }", ["path": .string(group)], as: Answer.self)
        return Dictionary((a.group?.customEmoji?.nodes ?? []).map { ($0.name, $0.url) }) { a, _ in a }
    }

    /// Puts an emoji, or takes it back.
    @concurrent func cheer(_ thing: String, _ name: String) async throws {
        struct Answer: Decodable, Sendable { var awardEmojiToggle: Said?; struct Said: Decodable, Sendable { var errors: [String] } }
        let a = try await graphQL("mutation Cheer($id: AwardableID!, $name: String!) { awardEmojiToggle(input: { awardableId: $id, name: $name }) { errors } }", ["id": .string(thing), "name": .string(name)], as: Answer.self)
        if let first = a.awardEmojiToggle?.errors.first { throw Failure.invalid(message: first) }
    }
}
