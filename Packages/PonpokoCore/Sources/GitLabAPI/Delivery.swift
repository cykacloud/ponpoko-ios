import Foundation

// What a project gives out: releases, environments with their deployments, packages and container images.

// MARK: releases

public struct Release: Codable, Sendable, Hashable, Identifiable {
    public var tagName: String
    public var name: String?
    public var description: String?
    public var createdAt: Date?
    public var releasedAt: Date?
    public var upcomingRelease: Bool?
    public var author: User?
    public var commit: Commit?
    public var milestones: [Milestone]?
    public var assets: Assets?
    public var id: String { tagName }
    public var title: String { name.flatMap { $0.isEmpty ? nil : $0 } ?? tagName }

    public struct Assets: Codable, Sendable, Hashable { public var count: Int?; public var sources: [Source]?; public var links: [Link]? }
    /// The code as an archive.
    public struct Source: Codable, Sendable, Hashable, Identifiable { public var format: String; public var url: String; public var id: String { format } }
    public struct Link: Codable, Sendable, Hashable, Identifiable {
        public enum Kind: String, Codable, Sendable, CaseIterable { case other, package, image, runbook }
        public var id: Int
        public var name: String
        public var url: String
        /// The way to it through the release, which stays when the file moves.
        public var directAssetUrl: String?
        public var linkType: String?
        public var kind: Kind { linkType.flatMap(Kind.init) ?? .other }
    }
}

// MARK: environments

/// Where a project is put to work: production, staging, a review of one branch.
public struct DeployEnvironment: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var name: String
    /// available, stopping, stopped
    public var state: String
    /// production, staging, testing, development, other
    public var tier: String?
    public var externalUrl: String?
    public var description: String?
    public var autoStopAt: Date?
    public var createdAt: Date?
    public var updatedAt: Date?
    public var lastDeployment: Deployment?

    /// `review/one-branch` stands in the folder `review`.
    public var folder: String? { name.contains("/") ? name.split(separator: "/").first.map(String.init) : nil }
    public var isStopped: Bool { state == "stopped" }
}

public struct Deployment: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var iid: Int
    public var ref: String?
    public var sha: String?
    public var tag: Bool?
    /// created, running, success, failed, canceled, skipped, blocked
    public var status: String
    public var createdAt: Date?
    public var updatedAt: Date?
    public var user: User?
    public var environment: Named?
    /// The job that did it: run again, it puts the same code there once more.
    public var deployable: Job?
    /// How many people still have to agree, of a protected environment.
    public var pendingApprovalCount: Int?

    public struct Named: Codable, Sendable, Hashable { public var id: Int?; public var name: String }
}

// MARK: packages

public struct Package: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var name: String
    public var version: String?
    /// npm, maven, pypi, generic, …
    public var packageType: String
    /// default, hidden, processing, error, pending_destruction, deprecated
    public var status: String?
    public var createdAt: Date?
    public var lastDownloadedAt: Date?
    public var projectId: Int?
    /// Where a group's package lives.
    public var projectPath: String?
    public var pipeline: Pipeline?
    public var tags: [Label]?

    public struct Label: Codable, Sendable, Hashable { public var name: String }
    public struct File: Codable, Sendable, Hashable, Identifiable {
        public var id: Int
        public var fileName: String
        public var size: Int?
        public var createdAt: Date?
        public var fileSha256: String?
    }
}

// MARK: container images

public struct ImageRepository: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    /// Empty for the project's own one.
    public var name: String?
    public var path: String
    public var projectId: Int?
    public var location: String
    public var createdAt: Date?
    public var tagsCount: Int?
    /// delete_scheduled, delete_failed, delete_ongoing
    public var status: String?
    public var isGoing: Bool { status == "delete_scheduled" || status == "delete_ongoing" }
}

public struct ImageTag: Codable, Sendable, Hashable, Identifiable {
    public var name: String
    public var path: String?
    public var location: String
    public var digest: String?
    public var revision: String?
    public var createdAt: Date?
    public var totalSize: Int?
    public var id: String { name }
}

// MARK: calls

public extension Calls {
    // MARK: releases

    static func releases(_ id: ProjectID) -> Endpoint<[Release]> { Endpoint(.get, ["projects", id.raw, "releases"]) }
    static func release(_ id: ProjectID, _ tag: String) -> Endpoint<Release> { Endpoint(.get, ["projects", id.raw, "releases", tag]) }
    /// `from` is where the tag is put when there is none yet.
    static func createRelease(_ id: ProjectID, tag: String, from ref: String?, _ fields: [String: JSON]) -> Endpoint<Release> {
        var body = fields
        body["tag_name"] = .string(tag)
        if let ref { body["ref"] = .string(ref) }
        return Endpoint(.post, ["projects", id.raw, "releases"], body: body)
    }
    static func update(_ id: ProjectID, release tag: String, _ fields: [String: JSON]) -> Endpoint<Release> { Endpoint(.put, ["projects", id.raw, "releases", tag], body: fields) }
    /// The tag stays.
    static func delete(_ id: ProjectID, release tag: String) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "releases", tag]) }
    static func addLink(_ id: ProjectID, release tag: String, name: String, url: String, _ kind: Release.Link.Kind) -> Endpoint<Release.Link> {
        Endpoint(.post, ["projects", id.raw, "releases", tag, "assets", "links"], body: ["name": .string(name), "url": .string(url), "link_type": .string(kind.rawValue)])
    }
    static func delete(_ id: ProjectID, release tag: String, link: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "releases", tag, "assets", "links", String(link)]) }
    /// The code of a tag, whole: `zip`, `tar.gz`, `tar.bz2`, `tar`.
    static func archive(_ id: ProjectID, ref: String, format: String) -> Endpoint<Data> {
        var call = Endpoint<Data>(.get, ["projects", id.raw, "repository", "archive"], query: ["sha": ref])
        // the one word of an address whose dots a server wants as they are
        call.path += "." + format
        return call
    }

    // MARK: environments

    static func environment(_ id: ProjectID, _ number: Int) -> Endpoint<DeployEnvironment> { Endpoint(.get, ["projects", id.raw, "environments", String(number)]) }
    static func createEnvironment(_ id: ProjectID, _ fields: [String: JSON]) -> Endpoint<DeployEnvironment> { Endpoint(.post, ["projects", id.raw, "environments"], body: fields) }
    static func update(_ id: ProjectID, environment number: Int, _ fields: [String: JSON]) -> Endpoint<DeployEnvironment> { Endpoint(.put, ["projects", id.raw, "environments", String(number)], body: fields) }
    /// `force` leaves out the job that was meant to clean up after it.
    static func stop(_ id: ProjectID, environment number: Int, force: Bool = false) -> Endpoint<Nothing> {
        Endpoint(.post, ["projects", id.raw, "environments", String(number), "stop"], body: force ? ["force": true] : [:])
    }
    /// Only a stopped one goes away.
    static func delete(_ id: ProjectID, environment number: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "environments", String(number)]) }
    static func deployments(_ id: ProjectID, environment: String? = nil) -> Endpoint<[Deployment]> {
        Endpoint(.get, ["projects", id.raw, "deployments"], query: ["environment": environment, "order_by": "id", "sort": "desc"])
    }
    static func judge(_ id: ProjectID, deployment: Int, approve: Bool) -> Endpoint<Nothing> {
        Endpoint(.post, ["projects", id.raw, "deployments", String(deployment), "approval"], body: ["status": approve ? "approved" : "rejected"])
    }

    // MARK: packages

    static func packages(in space: Space, search: String? = nil, type: String? = nil) -> Endpoint<[Package]> {
        Endpoint(.get, space.path + ["packages"], query: ["order_by": "created_at", "sort": "desc", "package_name": search, "package_type": type])
    }
    static func package(_ id: ProjectID, _ number: Int) -> Endpoint<Package> { Endpoint(.get, ["projects", id.raw, "packages", String(number)]) }
    static func files(_ id: ProjectID, package: Int) -> Endpoint<[Package.File]> { Endpoint(.get, ["projects", id.raw, "packages", String(package), "package_files"]) }
    static func delete(_ id: ProjectID, package: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "packages", String(package)]) }
    static func delete(_ id: ProjectID, package: Int, file: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "packages", String(package), "package_files", String(file)]) }

    /// A file of a package. Each kind of registry gives them out at an address of its own; nil for those that want a sign-in of their own too.
    static func download(_ id: ProjectID, _ package: Package, _ file: Package.File) -> Endpoint<Data>? {
        let version = package.version ?? "", home = ["projects", id.raw, "packages", package.packageType]
        return switch package.packageType {
        case "generic": Endpoint(.get, home + [package.name, version] + file.fileName.split(separator: "/").map(String.init))
        case "npm": Endpoint(.get, home + package.name.split(separator: "/").map(String.init) + ["-"] + file.fileName.split(separator: "/").map(String.init))
        case "maven": Endpoint(.get, home + package.name.split(separator: "/").map(String.init) + [version, file.fileName])
        default: nil
        }
    }

    // MARK: container images

    static func repository(_ number: Int) -> Endpoint<ImageRepository> { Endpoint(.get, ["registry", "repositories", String(number)], query: ["tags_count": "true"]) }
    static func images(in space: Space) -> Endpoint<[ImageRepository]> { Endpoint(.get, space.path + ["registry", "repositories"], query: ["tags_count": space.isGroup ? nil : "true"]) }
    static func delete(_ id: ProjectID, images repository: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "registry", "repositories", String(repository)]) }
    static func tags(_ id: ProjectID, images repository: Int) -> Endpoint<[ImageTag]> { Endpoint(.get, ["projects", id.raw, "registry", "repositories", String(repository), "tags"]) }
    /// A list has only names; this brings the size and the day.
    static func tag(_ id: ProjectID, images repository: Int, _ name: String) -> Endpoint<ImageTag> { Endpoint(.get, ["projects", id.raw, "registry", "repositories", String(repository), "tags", name]) }
    static func delete(_ id: ProjectID, images repository: Int, tag: String) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "registry", "repositories", String(repository), "tags", tag]) }
}

public extension GitLab {
    /// With what works there now: the plain list says nothing about it.
    @concurrent func environments(_ project: String, stopped: Bool = false, search: String = "", after: String? = nil) async throws -> Slice<DeployEnvironment> {
        struct C: Decodable, Sendable { var id: String?; var shortId, title: String?; var sha: String? }
        struct D: Decodable, Sendable { var id: String?; var iid, status, ref: String?; var tag: Bool?; var createdAt, finishedAt: Date?; var commit: C?; var triggerer: Graph.Person? }
        struct E: Decodable, Sendable { var id, name, state: String; var tier, externalUrl: String?; var autoStopAt, createdAt, updatedAt: Date?; var lastDeployment: D? }
        struct P: Decodable, Sendable { var environments: Graph.Nodes<E>? }
        struct Answer: Decodable, Sendable { var project: P? }
        let a = try await graphQL("""
        query Environments($path: ID!, $states: [String!], $search: String, $after: String) { project(fullPath: $path) { environments(states: $states, search: $search, first: 50, after: $after) { \
        nodes { id name state tier externalUrl autoStopAt createdAt updatedAt lastDeployment(status: SUCCESS) { id iid status ref tag createdAt finishedAt commit { id sha shortId title } triggerer { \(Graph.person) } } } \
        pageInfo { hasNextPage endCursor } } } }
        """, ["path": .string(project), "states": .list(stopped ? ["stopped"] : ["available", "stopping"]), "search": search.count < 3 ? .null : .string(search), "after": after.map(JSON.string) ?? .null], as: Answer.self)
        // a person who may not see them gets null in place of the list
        guard let list = a.project?.environments else { throw Failure.notFound }
        return Slice(list.nodes.map { e in
            DeployEnvironment(id: Graph.number(e.id), name: e.name, state: e.state, tier: e.tier?.lowercased(), externalUrl: e.externalUrl, autoStopAt: e.autoStopAt, createdAt: e.createdAt, updatedAt: e.updatedAt,
                              lastDeployment: e.lastDeployment.map { d in
                                  Deployment(id: d.id.map(Graph.number) ?? 0, iid: d.iid.flatMap(Int.init) ?? 0, ref: d.ref, sha: d.commit?.sha, tag: d.tag, status: d.status?.lowercased() ?? "success", createdAt: d.createdAt, updatedAt: d.finishedAt, user: d.triggerer?.user,
                                             deployable: d.commit.flatMap { c in c.sha.map { Job(commit: Commit(id: $0, shortId: c.shortId, title: c.title)) } })
                              })
        }, next: list.pageInfo.flatMap { $0.hasNextPage ? $0.endCursor : nil })
    }

    /// A file by its whole address, whatever serves it. Signed only on this instance.
    @concurrent func file(at url: URL) async throws -> URL {
        var request = URLRequest(url: url)
        if url.host() == instance.url.host(), url.port == instance.url.port, url.scheme == instance.url.scheme { request = try await signed(request) }
        let (file, response) = try await Self.wrapped { [request] in try await self.transport.download(request) }
        guard (200..<300).contains(response.statusCode) else {
            try? FileManager.default.removeItem(at: file)
            throw Failure.reading(response.statusCode, Data(), response)
        }
        return file
    }

    /// What the person may do in a project or a group: 30 is a developer, 40 a maintainer, 50 an owner. Counts groups over
    /// it and an administrator's rights, which the plain answer leaves out.
    @concurrent func level(in space: Space, path: String) async throws -> Int {
        struct L: Decodable, Sendable { var integerValue: Int? }
        struct S: Decodable, Sendable { var maxAccessLevel: L? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let a = try await graphQL("query Level($path: ID!) { \(space.field)(fullPath: $path) { maxAccessLevel { integerValue } } }", ["path": .string(path)], as: Answer.self)
        return (a.project ?? a.group)?.maxAccessLevel?.integerValue ?? 0
    }
}
