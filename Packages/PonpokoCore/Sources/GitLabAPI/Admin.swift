import Foundation

// The whole instance, for whoever runs it. An OAuth sign-in of an administrator may do all of this; an access token has to
// carry `admin_mode` as well where the instance asks its administrators for the password once more.

/// How much there is of everything.
public struct Counts: Codable, Sendable, Hashable {
    public var users, activeUsers, groups, projects, issues, mergeRequests, notes, snippets, sshKeys, milestones, forks: Int
    private enum CodingKeys: String, CodingKey { case users, activeUsers, groups, projects, issues, mergeRequests, notes, snippets, sshKeys, milestones, forks }

    /// The server writes them for people to read: `"1,234"`.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func number(_ key: CodingKeys) -> Int { (try? c.decode(Int.self, forKey: key)) ?? (try? c.decode(String.self, forKey: key)).flatMap { Int($0.filter(\.isNumber)) } ?? 0 }
        users = number(.users); activeUsers = number(.activeUsers); groups = number(.groups); projects = number(.projects); issues = number(.issues); mergeRequests = number(.mergeRequests)
        notes = number(.notes); snippets = number(.snippets); sshKeys = number(.sshKeys); milestones = number(.milestones); forks = number(.forks)
    }
}

/// Sidekiq: what the server does by itself, behind the pages.
public struct Workshop: Codable, Sendable, Hashable {
    /// `latency`: seconds the oldest one has been waiting.
    public struct Queue: Codable, Sendable, Hashable { public var backlog: Int; public var latency: Double? }
    public struct Process: Codable, Sendable, Hashable, Identifiable {
        public var hostname: String
        public var pid: Int
        public var startedAt: Date?
        public var concurrency: Int?
        public var busy: Int?
        public var id: String { "\(hostname):\(pid)" }
    }
    public struct Jobs: Codable, Sendable, Hashable { public var processed, failed, enqueued: Int; public var dead: Int? }
    public var queues: [String: Queue]?
    public var processes: [Process]?
    public var jobs: Jobs?
    public var isDown: Bool { processes?.isEmpty == true }
    public var latency: Double { queues?.values.compactMap(\.latency).max() ?? 0 }
}

/// A long rewriting of a table that goes on in the background after an update. The next update waits for all of them.
public struct Migration: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var jobClassName: String
    public var tableName: String?
    /// active, paused, failed, finished, finalizing…
    public var status: String
    public var progress: Double?
    public var isOver: Bool { status == "finished" || status == "finalized" }

    private enum CodingKeys: String, CodingKey { case id, jobClassName, tableName, status, progress }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try (try? c.decode(String.self, forKey: .id)) ?? String(c.decode(Int.self, forKey: .id))
        jobClassName = try c.decode(String.self, forKey: .jobClassName)
        tableName = try c.decodeIfPresent(String.self, forKey: .tableName)
        status = try c.decode(String.self, forKey: .status)
        progress = try c.decodeIfPresent(Double.self, forKey: .progress)
    }
}

public struct License: Codable, Sendable, Hashable {
    public var plan: String?
    public var startsAt: Date?
    public var expiresAt: Date?
    public var expired: Bool?
    public var userLimit: Int?
    public var activeUsers: Int?
    public var maximumUserCount: Int?
    public var overage: Int?
}

/// Somebody with an account here, as an administrator sees them.
public struct Resident: Codable, Sendable, Hashable, Identifiable {
    public enum State: String, Codable, Sendable { case active, blocked, banned, deactivated, waiting = "blocked_pending_approval", ldap = "ldap_blocked" }
    public var id: Int
    public var username: String
    public var name: String
    public var state: String?
    public var avatarUrl: String?
    public var webUrl: String?
    public var email: String?
    public var createdAt: Date?
    public var confirmedAt: Date?
    public var lastSignInAt: Date?
    public var currentSignInAt: Date?
    /// A day without an hour.
    public var lastActivityOn: String?
    public var isAdmin: Bool?
    public var isAuditor: Bool?
    public var external: Bool?
    public var bot: Bool?
    public var locked: Bool?
    public var twoFactorEnabled: Bool?
    public var projectsLimit: Int?
    public var canCreateGroup: Bool?
    /// Written by administrators for administrators.
    public var note: String?
    public var usingLicenseSeat: Bool?
    public var createdBy: User?

    public var user: User { User(id: id, username: username, name: name, avatarUrl: avatarUrl, webUrl: webUrl, isAdmin: isAdmin, bot: bot, state: state) }
    public var standing: State { state.flatMap(State.init) ?? .active }

    /// The list, cut the ways an administrator looks at it.
    public enum Cut: String, Codable, Sendable, CaseIterable { case active, waiting, admins, external, open, blocked, bots, all }
    /// A project or a group they are in.
    public struct Membership: Codable, Sendable, Hashable, Identifiable {
        public var sourceId: Int
        public var sourceName: String
        /// Project, Namespace
        public var sourceType: String
        public var accessLevel: Int
        public var isProject: Bool { sourceType == "Project" }
        public var id: String { sourceType + String(sourceId) }
    }
    public struct Associations: Codable, Sendable, Hashable { public var groupsCount, projectsCount, issuesCount, mergeRequestsCount: Int? }
    /// What can be done to an account in one word; the server has a call for each.
    public enum Step: String, Codable, Sendable { case approve, reject, block, unblock, ban, unban, deactivate, activate }
}

/// Words over every page of the instance, or a notice in its corner.
public struct Announcement: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var message: String
    public var startsAt: Date?
    public var endsAt: Date?
    /// banner, notification
    public var broadcastType: String?
    /// indigo, light-indigo, blue, light-blue, green, light-green, red, light-red, dark, light
    public var theme: String?
    public var dismissable: Bool?
    public var targetPath: String?
    public var targetAccessLevels: [Int]?
    public var active: Bool?
    public static let themes = ["indigo", "light-indigo", "blue", "light-blue", "green", "light-green", "red", "light-red", "dark", "light"]
    public var isNotice: Bool { broadcastType == "notification" }
}

/// An application that signs people in with this GitLab.
public struct Client: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var applicationId: String
    public var applicationName: String
    public var callbackUrl: String
    public var confidential: Bool?
    public var scopes: [String]?
    /// Only in the answer to its making.
    public var secret: String?
}

/// One line of the journal of who did what. A paid tier.
public struct AuditEvent: Codable, Sendable, Hashable, Identifiable {
    public struct Details: Codable, Sendable, Hashable {
        public var customMessage: String?
        public var authorName: String?
        public var targetType: String?
        public var targetDetails: String?
        public var ipAddress: String?
        public var entityPath: String?
        public var change: String?
        public var from: JSON?
        public var to: JSON?
        public var add: String?
        public var remove: String?
    }
    public var id: Int
    public var authorId: Int?
    public var entityType: String?
    public var eventName: String?
    public var details: Details?
    public var createdAt: Date?
}

// MARK: calls

public extension Calls {
    static let counts = Endpoint<Counts>(.get, ["application", "statistics"])
    static let workshop = Endpoint<Workshop>(.get, ["sidekiq", "compound_metrics"])
    static let migrations = Endpoint<[Migration]>(.get, ["admin", "batched_background_migrations"])
    static func resume(migration id: String) -> Endpoint<Nothing> { Endpoint(.put, ["admin", "batched_background_migrations", id, "resume"]) }
    static func pause(migration id: String) -> Endpoint<Nothing> { Endpoint(.put, ["admin", "batched_background_migrations", id, "pause"]) }
    /// `null` without a licence.
    static let license = Endpoint<License?>(.get, ["license"])

    // MARK: people

    /// Those who wait for approval have no filter of their own: they are found among everybody who isn't active.
    static func residents(_ cut: Resident.Cut, _ words: String = "") -> Endpoint<[Resident]> {
        let base = Endpoint<[Resident]>(.get, ["users"], query: ["search": words.isEmpty ? nil : words, "order_by": "id", "sort": "desc"])
        return switch cut {
        case .active: base.with(["active": "true", "humans": "true"])
        case .waiting: base.with(["exclude_active": "true", "humans": "true"])
        case .admins: base.with(["admins": "true"])
        case .external: base.with(["external": "true"])
        case .open: base.with(["two_factor": "disabled", "active": "true", "humans": "true"])
        case .blocked: base.with(["exclude_active": "true"])
        case .bots: base.with(["exclude_humans": "true"])
        case .all: base
        }
    }
    static func resident(_ id: Int) -> Endpoint<Resident> { Endpoint(.get, ["users", String(id)]) }
    static func resident(named name: String) -> Endpoint<[Resident]> { Endpoint(.get, ["users"], query: ["username": name]) }
    static func memberships(_ user: Int) -> Endpoint<[Resident.Membership]> { Endpoint(.get, ["users", String(user), "memberships"]) }
    static func associations(_ user: Int) -> Endpoint<Resident.Associations> { Endpoint(.get, ["users", String(user), "associations_count"]) }
    static func take(_ step: Resident.Step, _ user: Int) -> Endpoint<Nothing> { Endpoint(.post, ["users", String(user), step.rawValue]) }
    static func createUser(_ fields: [String: JSON]) -> Endpoint<Resident> { Endpoint(.post, ["users"], body: fields) }
    static func update(user id: Int, _ fields: [String: JSON]) -> Endpoint<Resident> { Endpoint(.put, ["users", String(id)], body: fields) }
    static func dropTwoFactor(_ user: Int) -> Endpoint<Nothing> { Endpoint(.patch, ["users", String(user), "disable_two_factor"]) }
    /// `whole`: with everything they wrote and every group only they own. Otherwise that goes to a ghost.
    static func delete(user id: Int, whole: Bool) -> Endpoint<Nothing> { Endpoint(.delete, ["users", String(id)], query: ["hard_delete": whole ? "true" : "false"]) }

    // MARK: everything there is

    /// By size only an administrator may sort, and only an administrator sees them all.
    static func everyProject(_ words: String = "", by order: String = "storage_size") -> Endpoint<[Project]> {
        Endpoint(.get, ["projects"], query: ["search": words.isEmpty ? nil : words, "search_namespaces": words.isEmpty ? nil : "true", "statistics": "true", "order_by": order, "sort": "desc"])
    }
    static func everyGroup(_ words: String = "") -> Endpoint<[Group]> { Endpoint(.get, ["groups"], query: ["search": words.isEmpty ? nil : words, "statistics": "true", "all_available": "true", "order_by": words.isEmpty ? "name" : "similarity"]) }

    // MARK: how it looks and what it says

    static let appearance = Endpoint<Setup>(.get, ["application", "appearance"])
    static func update(appearance fields: [String: JSON]) -> Endpoint<Setup> { Endpoint(.put, ["application", "appearance"], body: fields) }
    static let announcements = Endpoint<[Announcement]>(.get, ["broadcast_messages"])
    static func createAnnouncement(_ fields: [String: JSON]) -> Endpoint<Announcement> { Endpoint(.post, ["broadcast_messages"], body: fields) }
    static func update(announcement id: Int, _ fields: [String: JSON]) -> Endpoint<Announcement> { Endpoint(.put, ["broadcast_messages", String(id)], body: fields) }
    static func delete(announcement id: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["broadcast_messages", String(id)]) }

    // MARK: applications

    static let clients = Endpoint<[Client]>(.get, ["applications"])
    static func createClient(name: String, address: String, scopes: [String], confidential: Bool) -> Endpoint<Client> {
        Endpoint(.post, ["applications"], body: ["name": .string(name), "redirect_uri": .string(address), "scopes": .string(scopes.joined(separator: " ")), "confidential": .bool(confidential)])
    }
    static func delete(client id: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["applications", String(id)]) }

    static let audit = Endpoint<[AuditEvent]>(.get, ["audit_events"])
}
