import Foundation

// The shapes of GitLab's answers, as far as the app reads them. What a server may leave out, because of its version, its
// tier or the person's rights, is optional: a missing field never fails a whole answer.

public struct User: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var username: String
    public var name: String
    public var avatarUrl: String?
    public var webUrl: String?
    public var bio: String?
    public var isAdmin: Bool?
    public var bot: Bool?
    public var state: String?
    public var location: String?
    public var jobTitle: String?
    public var createdAt: Date?
}

public struct Metadata: Codable, Sendable, Hashable {
    public var version: String
    public var revision: String?
    public var enterprise: Bool?
}

public struct TokenInfo: Codable, Sendable, Hashable {
    public var id: Int?
    public var name: String?
    public var scopes: [String]?
    public var expiresAt: String?
    public var active: Bool?
    public var createdAt: Date?
    public var lastUsedAt: Date?
    /// Its secret: only in the answer to a renewal, and only once.
    public var token: String?
}

public struct Project: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var name: String
    public var path: String?
    public var pathWithNamespace: String
    public var nameWithNamespace: String?
    public var description: String?
    public var avatarUrl: String?
    public var webUrl: String
    public var defaultBranch: String?
    public var visibility: String?
    public var starCount: Int?
    public var forksCount: Int?
    public var openIssuesCount: Int?
    public var lastActivityAt: Date?
    public var archived: Bool?
    public var topics: [String]?
    public var readmeUrl: String?
    public var httpUrlToRepo: String?
    public var sshUrlToRepo: String?
    public var issuesEnabled: Bool?
    public var mergeRequestsEnabled: Bool?
    public var jobsEnabled: Bool?
    public var wikiEnabled: Bool?
    public var snippetsEnabled: Bool?
    public var emptyRepo: Bool?
    public var namespace: Namespace?
    public var forkedFromProject: Parent?
    public var permissions: Permissions?
    public var statistics: Statistics?
    // what the project uses: enabled, private (its people only), disabled
    public var releasesAccessLevel: String?
    public var repositoryAccessLevel: String?
    public var environmentsAccessLevel: String?
    public var featureFlagsAccessLevel: String?
    public var infrastructureAccessLevel: String?
    public var pagesAccessLevel: String?
    public var containerRegistryAccessLevel: String?
    public var packageRegistryAccessLevel: String?
    public var packagesEnabled: Bool?
    public var containerRegistryEnabled: Bool?
    public var sharedWithGroups: [SharedGroup]?
    public var markedForDeletionOn: String?
    /// A paid tier's: merge requests go in one after another.
    public var mergeTrainsEnabled: Bool?
    public var serviceDeskEnabled: Bool?
    /// Where to write to, for somebody without an account.
    public var serviceDeskAddress: String?

    /// A server that doesn't say hasn't switched it off either.
    public func uses(_ level: KeyPath<Project, String?>) -> Bool { self[keyPath: level] != "disabled" }

    public struct Parent: Codable, Sendable, Hashable { public var id: Int; public var pathWithNamespace: String }
    public struct Statistics: Codable, Sendable, Hashable { public var commitCount: Int?; public var repositorySize: Int?; public var storageSize: Int? }
    public struct Permissions: Codable, Sendable, Hashable {
        public var projectAccess: Access?
        public var groupAccess: Access?
        public struct Access: Codable, Sendable, Hashable { public var accessLevel: Int }
        /// 30 is a developer, 40 a maintainer, 50 an owner.
        public var level: Int { max(projectAccess?.accessLevel ?? 0, groupAccess?.accessLevel ?? 0) }
    }

    public var readmePath: String? {
        guard let readmeUrl, let branch = defaultBranch, let found = readmeUrl.range(of: "/-/blob/\(branch)/") else { return nil }
        return String(readmeUrl[found.upperBound...]).removingPercentEncoding
    }
}

public struct Namespace: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var name: String
    public var path: String?
    public var kind: String?
    public var fullPath: String?
    public var avatarUrl: String?

    public init(id: Int, name: String, path: String? = nil, kind: String? = nil, fullPath: String? = nil, avatarUrl: String? = nil) {
        (self.id, self.name, self.path, self.kind, self.fullPath, self.avatarUrl) = (id, name, path, kind, fullPath, avatarUrl)
    }
}

public struct Group: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var name: String
    public var fullPath: String
    public var fullName: String?
    public var description: String?
    public var avatarUrl: String?
    public var webUrl: String
    public var visibility: String?
    public var parentId: Int?
    public var sharedWithGroups: [SharedGroup]?
    public var markedForDeletionOn: String?
    public var statistics: Project.Statistics?
}

public struct Label: Codable, Sendable, Hashable, Identifiable {
    public var id: Int?
    public var name: String
    public var color: String
    public var textColor: String?
    public var description: String?

    public init(name: String, color: String = "#8E8A9A", id: Int? = nil, description: String? = nil) {
        self.id = id
        self.name = name
        self.color = color
        self.description = description
    }

    enum CodingKeys: String, CodingKey { case id, name, color, textColor, description }

    /// Lists bring whole labels, and the answer about one thing only their names.
    public init(from decoder: any Decoder) throws {
        if let name = try? decoder.singleValueContainer().decode(String.self) { self.init(name: name); return }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(name: try c.decode(String.self, forKey: .name), color: try c.decodeIfPresent(String.self, forKey: .color) ?? "#8E8A9A",
                  id: try c.decodeIfPresent(Int.self, forKey: .id), description: try c.decodeIfPresent(String.self, forKey: .description))
        textColor = try c.decodeIfPresent(String.self, forKey: .textColor)
    }
}

public struct Milestone: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var iid: Int?
    public var title: String
    public var state: String?
    public var dueDate: String?
    public var webUrl: String?
    public var description: String?
    public var startDate: String?
    public var expired: Bool?
    public var projectId: Int?
    public var groupId: Int?
    /// How many issues it has and how many of them are closed, where the list was asked for them.
    public var all: Int?
    public var closed: Int?

    public init(id: Int, iid: Int? = nil, title: String, state: String? = nil, dueDate: String? = nil, webUrl: String? = nil, startDate: String? = nil, expired: Bool? = nil, all: Int? = nil, closed: Int? = nil) {
        self.id = id
        self.iid = iid
        self.title = title
        self.state = state
        self.dueDate = dueDate
        self.webUrl = webUrl
        self.startDate = startDate
        self.expired = expired
        self.all = all
        self.closed = closed
    }
}

public struct References: Codable, Sendable, Hashable { public var short: String?; public var relative: String?; public var full: String? }

/// Time in seconds, and as the server says it.
public struct TimeStats: Codable, Sendable, Hashable {
    public var timeEstimate: Int?
    public var totalTimeSpent: Int?
    public var humanTimeEstimate: String?
    public var humanTotalTimeSpent: String?
}

public struct Todo: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var actionName: String
    public var targetType: String
    public var targetUrl: String
    public var body: String?
    public var state: String
    public var createdAt: Date
    public var author: User?
    public var project: ProjectName?
    public var group: ProjectName?
    public var target: Target?
    /// Put off until then.
    public var snoozedUntil: Date?

    public struct ProjectName: Codable, Sendable, Hashable {
        public var id: Int
        public var name: String
        public var pathWithNamespace: String?
    }
    /// A merge request, an issue, an alert, a commit: only what a row needs.
    public struct Target: Codable, Sendable, Hashable {
        public var iid: Int?
        public var title: String?
        public var state: String?
        public var references: References?
    }
}

public extension Todo {
    /// What a to-do is about, as people sort them.
    enum Kind: String, Codable, Sendable, CaseIterable { case mentions, reviews, assigned, builds, other }

    var kind: Kind {
        switch actionName {
        case "mentioned", "directly_addressed": .mentions
        case "review_requested", "approval_required", "review_submitted", "added_approver": .reviews
        case "assigned", "marked": .assigned
        case "build_failed", "unmergeable", "merge_train_removed": .builds
        default: .other
        }
    }
}

public struct Event: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var projectId: Int?
    public var actionName: String
    public var targetType: String?
    public var targetTitle: String?
    public var targetIid: Int?
    public var createdAt: Date
    public var author: User?
    public var pushData: Push?
    public var note: Remark?

    public struct Push: Codable, Sendable, Hashable {
        public var commitCount: Int?
        public var refType: String?
        public var ref: String?
        public var commitTitle: String?
        public var commitTo: String?
    }
    public struct Remark: Codable, Sendable, Hashable { public var body: String?; public var noteableType: String?; public var noteableIid: Int? }
}

public struct Issue: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var iid: Int
    public var projectId: Int
    public var title: String
    public var description: String?
    public var state: String
    public var createdAt: Date
    public var updatedAt: Date?
    public var closedAt: Date?
    public var author: User?
    public var assignees: [User]?
    public var labels: [Label]?
    public var milestone: Milestone?
    public var dueDate: String?
    public var userNotesCount: Int?
    public var upvotes: Int?
    public var confidential: Bool?
    public var webUrl: String
    public var references: References?
    public var issueType: String?
    /// Of an incident; everything else says `UNKNOWN`.
    public var severity: String?
    /// The address of whoever has written it by email.
    public var serviceDeskReplyTo: String?
    /// Weights are of a paid tier.
    public var weight = Known<Int>()
    public var startDate: String?
    public var timeStats: TimeStats?
    public var subscribed: Bool?
    public var closedBy: User?
    public var movedToId: Int?
    public var mergeRequestsCount: Int?
    public var hasTasks: Bool?
    public var epic: InEpic?

    public struct InEpic: Codable, Sendable, Hashable { public var id: Int; public var iid: Int; public var title: String; public var url: String?; public var groupId: Int? }

    /// `group/project`, where it lives.
    public var path: String { references?.full?.split(separator: "#").first.map(String.init) ?? String(projectId) }
}

public struct MergeRequest: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var iid: Int
    public var projectId: Int
    public var title: String
    public var description: String?
    /// opened, closed, merged, locked
    public var state: String
    public var draft: Bool?
    public var createdAt: Date
    public var updatedAt: Date?
    public var mergedAt: Date?
    public var author: User?
    public var assignees: [User]?
    public var reviewers: [User]?
    public var labels: [Label]?
    public var milestone: Milestone?
    public var sourceBranch: String
    public var targetBranch: String
    /// Another project's when the branch comes from a fork.
    public var sourceProjectId: Int?
    public var userNotesCount: Int?
    public var hasConflicts: Bool?
    public var detailedMergeStatus: String?
    public var blockingDiscussionsResolved: Bool?
    public var mergeWhenPipelineSucceeds: Bool?
    public var squash: Bool?
    public var forceRemoveSourceBranch: Bool?
    public var shouldRemoveSourceBranch: Bool?
    public var changesCount: String?
    public var sha: String?
    public var webUrl: String
    public var references: References?
    public var headPipeline: Pipeline?
    public var diffRefs: DiffRefs?
    public var divergedCommitsCount: Int?
    public var rebaseInProgress: Bool?
    public var mergeError: String?
    public var user: Rights?

    public struct Rights: Codable, Sendable, Hashable { public var canMerge: Bool? }

    /// `group/project!12`
    public var reference: String { references?.full ?? "!\(iid)" }
}

public struct DiffRefs: Codable, Sendable, Hashable {
    public var baseSha: String?
    public var headSha: String?
    public var startSha: String?
}

public struct DiffFile: Codable, Sendable, Hashable, Identifiable {
    public var oldPath: String
    public var newPath: String
    public var diff: String
    public var newFile: Bool
    public var renamedFile: Bool
    public var deletedFile: Bool
    public var generatedFile: Bool?
    public var tooLarge: Bool?
    public var collapsed: Bool?
    public var id: String { oldPath + "\u{0}" + newPath }

    public init(oldPath: String, newPath: String, diff: String, newFile: Bool, renamedFile: Bool, deletedFile: Bool) {
        self.oldPath = oldPath
        self.newPath = newPath
        self.diff = diff
        self.newFile = newFile
        self.renamedFile = renamedFile
        self.deletedFile = deletedFile
    }
}

public struct Approvals: Codable, Sendable, Hashable {
    public var approvalsRequired: Int?
    public var approvalsLeft: Int?
    public var approved: Bool?
    public var userHasApproved: Bool?
    public var userCanApprove: Bool?
    public var approvedBy: [Who]?
    public struct Who: Codable, Sendable, Hashable { public var user: User }
}

public struct Discussion: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var individualNote: Bool
    public var notes: [Note]

    public var isThread: Bool { !individualNote }
    public var resolvable: Bool { notes.first?.resolvable ?? false }
    public var resolved: Bool { resolvable && notes.allSatisfy { $0.resolvable != true || $0.resolved == true } }
}

/// A merge request as one push left it.
public struct MergeVersion: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var headCommitSha: String
    public var baseCommitSha: String?
    public var createdAt: Date
}

public extension [MergeVersion] {
    /// The one that stood when somebody looked.
    func standing(at time: Date) -> MergeVersion? { filter { $0.createdAt <= time }.max { $0.createdAt < $1.createdAt } }
}

public extension [Discussion] {
    /// When a person last said what they think: a comment, an approval, a request for changes. Everything else GitLab notes
    /// in their name, a label or a push, says nothing of what they have read.
    func lastWord(of username: String, before end: Date = .distantFuture) -> Date? {
        flatMap(\.notes).filter { n in n.author.username == username && n.createdAt < end && (!n.system || ["approved this merge request", "requested changes", "left review comments"].contains { n.body.hasPrefix($0) }) }.map(\.createdAt).max()
    }
}

public struct Note: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var body: String
    public var author: User
    public var createdAt: Date
    public var updatedAt: Date?
    public var system: Bool
    public var resolvable: Bool?
    public var resolved: Bool?
    public var position: Position?
    public var `internal`: Bool?
    public var suggestions: [Suggestion]?
}

public struct Suggestion: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var fromLine: Int?
    public var toLine: Int?
    public var appliable: Bool?
    public var applied: Bool?
    public var fromContent: String?
    public var toContent: String?
}

/// The line of a diff a comment hangs on.
public struct Position: Codable, Sendable, Hashable {
    public var baseSha: String?
    public var startSha: String?
    public var headSha: String?
    public var oldPath: String?
    public var newPath: String?
    public var oldLine: Int?
    public var newLine: Int?

    public init(refs: DiffRefs, oldPath: String, newPath: String, oldLine: Int?, newLine: Int?) {
        baseSha = refs.baseSha
        startSha = refs.startSha
        headSha = refs.headSha
        self.oldPath = oldPath
        self.newPath = newPath
        self.oldLine = oldLine
        self.newLine = newLine
    }

    var json: JSON {
        func s(_ v: String?) -> JSON { v.map(JSON.string) ?? .null }
        var map: [String: JSON] = ["position_type": "text", "base_sha": s(baseSha), "start_sha": s(startSha), "head_sha": s(headSha),
                                   "old_path": s(oldPath), "new_path": s(newPath)]
        if let oldLine { map["old_line"] = .int(oldLine) }
        if let newLine { map["new_line"] = .int(newLine) }
        return .map(map)
    }
}

/// A comment of a review that nobody else sees yet.
public struct DraftNote: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var note: String
    public var discussionId: String?
    public var position: Position?
}

public struct Pipeline: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var iid: Int?
    public var projectId: Int?
    public var status: String
    public var source: String?
    public var ref: String?
    public var sha: String
    public var name: String?
    public var webUrl: String?
    public var createdAt: Date?
    public var updatedAt: Date?
    public var startedAt: Date?
    public var finishedAt: Date?
    public var duration: Double?
    public var user: User?
}

public struct Job: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var name: String
    public var stage: String
    public var status: String
    public var ref: String?
    public var allowFailure: Bool?
    public var createdAt: Date?
    public var startedAt: Date?
    public var finishedAt: Date?
    public var duration: Double?
    public var queuedDuration: Double?
    public var failureReason: String?
    public var webUrl: String?
    public var coverage: Double?
    public var tagList: [String]?
    /// The archive with everything the job was told to keep.
    public var artifactsFile: File?
    /// The archive, and the reports the server reads by itself.
    public var artifacts: [Artifact]?
    public var artifactsExpireAt: Date?
    public var pipeline: Short?
    public var user: User?
    public var runner: Runner?
    public var commit: Commit?

    /// What a list of deployments knows of the job behind one: the commit and nothing else.
    init(commit: Commit) { (id, name, stage, status) = (0, "", "", ""); self.commit = commit }

    public struct File: Codable, Sendable, Hashable { public var filename: String?; public var size: Int? }
    public struct Artifact: Codable, Sendable, Hashable { public var fileType: String; public var size: Int?; public var filename: String? }
    public struct Short: Codable, Sendable, Hashable { public var id: Int; public var projectId: Int?; public var ref: String?; public var status: String? }
    public struct Runner: Codable, Sendable, Hashable { public var id: Int; public var description: String? }
}

public struct Commit: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var shortId: String?
    public var title: String?
    public var message: String?
    public var authorName: String?
    public var authorEmail: String?
    public var authoredDate: Date?
    public var createdAt: Date?
    public var webUrl: String?
    public var parentIds: [String]?
    public var stats: Stats?
    public var lastPipeline: Pipeline?
    /// Its first line. Who wrote each line of a file is told with whole messages and no titles.
    public var headline: String { title ?? message?.split(separator: "\n").first.map(String.init) ?? "" }
    /// Nothing was left to commit: somebody had done the same.
    public static let empty = Commit(id: "")
    init(id: String, shortId: String? = nil, title: String? = nil) { self.id = id; self.shortId = shortId; self.title = title }
    public struct Stats: Codable, Sendable, Hashable { public var additions: Int; public var deletions: Int; public var total: Int }
}

/// Where a person's picture is, when nothing else of them is known.
public struct Portrait: Codable, Sendable, Hashable {
    public var avatarUrl: String?
    public init(avatarUrl: String?) { self.avatarUrl = avatarUrl }
}

public struct Branch: Codable, Sendable, Hashable, Identifiable {
    public var name: String
    public var merged: Bool?
    public var protected: Bool?
    public var `default`: Bool?
    public var canPush: Bool?
    public var commit: Commit?
    public var id: String { name }
}

public struct TreeItem: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var name: String
    /// tree, blob, commit (a submodule)
    public var type: String
    public var path: String
    public var mode: String?
    public var isFolder: Bool { type == "tree" }

    public init(id: String, name: String, type: String, path: String, mode: String? = nil) {
        self.id = id
        self.name = name
        self.type = type
        self.path = path
        self.mode = mode
    }
}

public struct RepositoryFile: Codable, Sendable, Hashable {
    public var fileName: String
    public var filePath: String
    public var size: Int
    public var encoding: String
    public var content: String
    public var ref: String
    public var blobId: String
    public var commitId: String
    public var lastCommitId: String
    public var executeFilemode: Bool?

    public var data: Data? { Data(base64Encoded: content, options: .ignoreUnknownCharacters) }

    /// A file that didn't come from the server just now: from a copy kept on the device, or one not committed yet.
    public init(path: String, data: Data, ref: String, lastCommitId: String = "") {
        fileName = path.split(separator: "/").last.map(String.init) ?? path
        filePath = path
        size = data.count
        encoding = "base64"
        content = data.base64EncodedString()
        self.ref = ref
        blobId = ""
        commitId = ""
        self.lastCommitId = lastCommitId
    }
}

public struct FoundCode: Codable, Sendable, Hashable, Identifiable {
    public var basename: String?
    public var data: String
    public var path: String
    public var ref: String?
    public var startline: Int?
    public var projectId: Int?
    public var id: String { "\(projectId ?? 0)/\(path):\(startline ?? 0)" }

    public init(path: String, ref: String, startline: Int, data: String) { self.path = path; self.ref = ref; self.startline = startline; self.data = data }
}

public struct Tag: Codable, Sendable, Hashable, Identifiable {
    public var name: String
    public var message: String?
    public var target: String?
    public var commit: Commit?
    public var protected: Bool?
    public var createdAt: Date?
    public var id: String { name }
}

/// What one ref has and another doesn't.
public struct Comparison: Codable, Sendable, Hashable {
    public var commits: [Commit]
    public var diffs: [DiffFile]
    public var compareTimeout: Bool?
    public var compareSameRef: Bool?
}

/// Lines that came with one commit, in the order of the file.
public struct Blame: Codable, Sendable, Hashable {
    public var commit: Commit
    public var lines: [String]
}

/// What the server thinks of a pipeline's configuration.
public struct Lint: Codable, Sendable, Hashable {
    public var valid: Bool
    public var errors: [String]
    public var warnings: [String]
    /// The file with everything it includes put in.
    public var mergedYaml: String?
    public var jobs: [Job]?

    public struct Job: Codable, Sendable, Hashable, Identifiable {
        public var name: String
        public var stage: String
        public var beforeScript: [String]?
        public var script: [String]?
        public var afterScript: [String]?
        public var tagList: [String]?
        public var environment: JSON?
        public var when: String?
        public var allowFailure: Bool?
        public var id: String { name }
    }
}

public struct Reaction: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var name: String
    public var user: User?
}

/// A file put into a project's uploads.
public struct Upload: Codable, Sendable, Hashable { public var markdown: String; public var url: String?; public var fullPath: String? }

/// Names of branches and tags as people know them.
public enum Ref {
    /// `refs/merge-requests/12/head` is `!12` to a person.
    public static func short(_ ref: String) -> String {
        guard ref.hasPrefix("refs/merge-requests/") else { return ref.replacing("refs/heads/", with: "").replacing("refs/tags/", with: "") }
        return "!" + (ref.split(separator: "/").dropFirst(2).first.map(String.init) ?? "")
    }
}
