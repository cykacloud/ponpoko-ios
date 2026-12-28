import Foundation

// Who may do what, what runs by itself, and how a project and a group are set up.

// MARK: people

/// Somebody with rights in a project or a group.
public struct Member: Codable, Sendable, Hashable, Identifiable {
    public var user: User
    public var level: Int
    /// `2027-01-31`: the rights end by themselves.
    public var expires: String?
    /// The group the rights come from, when they aren't given right here.
    public var source: String?
    public var id: Int { user.id }

    public init(user: User, level: Int, expires: String? = nil, source: String? = nil) { self.user = user; self.level = level; self.expires = expires; self.source = source }
}

/// The steps of rights. A server may have more of them, of its own making.
public enum Access: Int, Codable, Sendable, CaseIterable {
    case none = 0, minimal = 5, guest = 10, planner = 15, reporter = 20, developer = 30, maintainer = 40, owner = 50, admin = 60
    /// What a member can be given.
    public static let given: [Access] = [.guest, .planner, .reporter, .developer, .maintainer, .owner]
}

public struct Invited: Codable, Sendable, Hashable, Identifiable {
    public var inviteEmail: String
    public var accessLevel: Int
    public var createdAt: Date?
    public var expiresAt: Date?
    public var createdByName: String?
    public var id: String { inviteEmail }
}

/// Somebody who asks to be let in.
public struct Asker: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var username: String
    public var name: String
    public var avatarUrl: String?
    public var requestedAt: Date?
    public var user: User { User(id: id, username: username, name: name, avatarUrl: avatarUrl) }
}

/// A whole group let into a project or another group.
public struct SharedGroup: Codable, Sendable, Hashable, Identifiable {
    public var groupId: Int
    public var groupName: String
    public var groupFullPath: String?
    public var groupAccessLevel: Int
    public var expiresAt: String?
    public var id: Int { groupId }
}

// MARK: what runs by itself

public struct Variable: Codable, Sendable, Hashable, Identifiable {
    public var key: String
    /// nil: hidden for good, the server doesn't show it to anybody.
    public var value: String?
    /// env_var, file
    public var variableType: String?
    public var protected: Bool?
    public var masked: Bool?
    public var hidden: Bool?
    public var raw: Bool?
    /// `*`, `production`, `review/*`
    public var environmentScope: String?
    public var description: String?
    public var scope: String { environmentScope ?? "*" }
    public var id: String { key + " " + scope }
    public var isFile: Bool { variableType == "file" }

    public init(key: String, value: String?, variableType: String? = "env_var", environmentScope: String? = nil) { self.key = key; self.value = value; self.variableType = variableType; self.environmentScope = environmentScope }
}

/// A pipeline that starts by the clock.
public struct Schedule: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var description: String?
    public var ref: String
    public var cron: String
    public var cronTimezone: String?
    public var nextRunAt: Date?
    public var active: Bool
    public var owner: User?
    public var lastPipeline: Pipeline?
    /// Only the answer about one schedule has them, and only for its owner.
    public var variables: [Variable]?

    /// A branch or a tag as people call it: newer servers write `refs/heads/main`.
    public var branch: String { ref.replacing(/^refs\/(heads|tags)\//, with: "") }
}

/// A secret word that starts a pipeline from outside.
public struct Trigger: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    /// Whole for the one who made it, the first letters for everybody else.
    public var token: String
    public var description: String?
    public var lastUsed: Date?
    public var expiresAt: Date?
    public var owner: User?
}

public struct Runner: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var description: String?
    public var name: String?
    public var paused: Bool?
    /// instance_type, group_type, project_type
    public var runnerType: String?
    public var online: Bool?
    /// online, offline, stale, never_contacted
    public var status: String?
    public var jobExecutionStatus: String?
    public var createdAt: Date?
    public var contactedAt: Date?
    // only in the answer about one
    public var tagList: [String]?
    public var runUntagged: Bool?
    public var locked: Bool?
    public var maximumTimeout: Int?
    /// not_protected, ref_protected
    public var accessLevel: String?
    public var version: String?
    public var platform: String?
    public var architecture: String?
    public var maintenanceNote: String?
    public var projects: [Owned]?
    public var title: String { description.flatMap { $0.isEmpty ? nil : $0 } ?? "#\(id)" }

    public struct Owned: Codable, Sendable, Hashable, Identifiable { public var id: Int; public var name: String?; public var pathWithNamespace: String? }
    /// The word a new one signs in with, shown once.
    public struct Made: Codable, Sendable, Hashable { public var id: Int; public var token: String; public var tokenExpiresAt: Date? }
}

// MARK: guards and doors

/// A branch, or a mask for many: who may push and merge.
public struct ProtectedBranch: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var name: String
    public var pushAccessLevels: [Step]?
    public var mergeAccessLevels: [Step]?
    public var allowForcePush: Bool?
    public var codeOwnerApprovalRequired: Bool?
    /// Comes from the group and is changed there.
    public var inherited: Bool?

    public struct Step: Codable, Sendable, Hashable {
        public var id: Int?
        public var accessLevel: Int?
        public var accessLevelDescription: String?
        public var userId: Int?
        public var groupId: Int?
        public var deployKeyId: Int?
        /// One person, group or key and not a step of rights: a paid tier.
        public var isNamed: Bool { userId != nil || groupId != nil || deployKeyId != nil }
    }
}

public struct ProtectedTag: Codable, Sendable, Hashable, Identifiable {
    public var name: String
    public var createAccessLevels: [ProtectedBranch.Step]?
    public var id: String { name }
}

/// An address told about what happens.
public struct Hook: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var url: String
    public var name: String?
    public var description: String?
    public var enableSslVerification: Bool?
    public var pushEventsBranchFilter: String?
    /// executable, disabled, temporarily_disabled
    public var alertStatus: String?
    public var disabledUntil: Date?
    public var tokenPresent: Bool?
    public var createdAt: Date?
    /// What it is told about.
    public var events: Set<Event>

    public enum Event: String, Codable, Sendable, CaseIterable {
        case push = "push_events", tagPush = "tag_push_events", mergeRequests = "merge_requests_events", issues = "issues_events", confidentialIssues = "confidential_issues_events", note = "note_events", confidentialNote = "confidential_note_events",
             pipeline = "pipeline_events", job = "job_events", deployment = "deployment_events", releases = "releases_events", wikiPage = "wiki_page_events", featureFlag = "feature_flag_events", emoji = "emoji_events", milestone = "milestone_events",
             accessToken = "resource_access_token_events", member = "member_events", subgroup = "subgroup_events", project = "project_events", vulnerability = "vulnerability_events", repositoryUpdate = "repository_update_events"
        /// A delivery names its reason another way: `merge_request_hooks`, `push_hooks`.
        public init?(delivery word: String) {
            let stem = word.replacing("_hooks", with: "")
            self.init(rawValue: (["merge_request": "merge_requests", "issue": "issues", "confidential_issue": "confidential_issues", "release": "releases"][stem] ?? stem) + "_events")
        }
        /// What a test can be sent for, and its word in an address.
        public static let tested: [Event] = [.push, .tagPush, .mergeRequests, .issues, .note, .pipeline, .job, .deployment, .releases, .wikiPage, .emoji]
    }
    public var isBroken: Bool { alertStatus == "disabled" || alertStatus == "temporarily_disabled" }

    private struct Word: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(_ s: String) { stringValue = s }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
        /// The answer's names reach a decoder in camel case.
        static func camel(_ e: Event) -> Word {
            let words = e.rawValue.split(separator: "_")
            return Word(words[0] + words.dropFirst().map(\.capitalized).joined())
        }
    }
    private enum CodingKeys: String, CodingKey { case id, url, name, description, enableSslVerification, pushEventsBranchFilter, alertStatus, disabledUntil, tokenPresent, createdAt, events }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        url = try c.decode(String.self, forKey: .url)
        name = try c.decodeIfPresent(String.self, forKey: .name)
        description = try c.decodeIfPresent(String.self, forKey: .description)
        enableSslVerification = try c.decodeIfPresent(Bool.self, forKey: .enableSslVerification)
        pushEventsBranchFilter = try c.decodeIfPresent(String.self, forKey: .pushEventsBranchFilter)
        alertStatus = try c.decodeIfPresent(String.self, forKey: .alertStatus)
        disabledUntil = try c.decodeIfPresent(Date.self, forKey: .disabledUntil)
        tokenPresent = try c.decodeIfPresent(Bool.self, forKey: .tokenPresent)
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt)
        if let kept = try c.decodeIfPresent(Set<Event>.self, forKey: .events) { events = kept; return }
        let flags = try decoder.container(keyedBy: Word.self)
        events = Set(Event.allCases.filter { (try? flags.decodeIfPresent(Bool.self, forKey: .camel($0))) == true })
    }

    /// One attempt to tell.
    public struct Delivery: Codable, Sendable, Hashable, Identifiable {
        public var id: Int
        public var url: String?
        public var trigger: String?
        public var requestHeaders: [String: String]?
        public var requestData: JSON?
        public var responseHeaders: [String: String]?
        public var responseBody: String?
        public var responseStatus: String?
        public var executionDuration: Double?
        public var createdAt: Date?
        public var isFine: Bool { responseStatus?.first == "2" }
    }
}

public struct DeployKey: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var title: String
    public var key: String?
    public var fingerprint: String?
    public var fingerprintSha256: String?
    public var createdAt: Date?
    public var expiresAt: Date?
    public var canPush: Bool?
}

/// A name and a word for a machine that reads the code or the registries.
public struct DeployToken: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var name: String
    public var username: String?
    public var expiresAt: Date?
    public var scopes: [String]?
    public var revoked: Bool?
    public var expired: Bool?
    /// Only in the answer to its making.
    public var token: String?
    public static let scopes = ["read_repository", "read_registry", "write_registry", "read_package_registry", "write_package_registry"]
}

/// A key to the project's API that belongs to no person.
public struct AccessToken: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var name: String
    public var scopes: [String]?
    public var accessLevel: Int?
    public var active: Bool?
    public var revoked: Bool?
    public var createdAt: Date?
    public var lastUsedAt: Date?
    public var expiresAt: String?
    /// Only in the answer to its making.
    public var token: String?
    public static let scopes = ["read_api", "api", "read_repository", "write_repository", "read_registry", "write_registry", "create_runner", "manage_runner", "ai_features", "k8s_proxy"]
}

// MARK: switches, states, pages

public struct FeatureFlag: Codable, Sendable, Hashable, Identifiable {
    public var name: String
    public var description: String?
    public var active: Bool
    public var createdAt: Date?
    public var updatedAt: Date?
    public var strategies: [Strategy]?
    public var id: String { name }

    /// For whom it is on, and where.
    public struct Strategy: Codable, Sendable, Hashable, Identifiable {
        public enum Kind: String, Codable, Sendable, CaseIterable { case everybody = "default", percent = "gradualRolloutUserId", rollout = "flexibleRollout", people = "userWithId", list = "gitlabUserList" }
        public var id: Int?
        public var name: String
        public var parameters: [String: String]?
        public var scopes: [Scope]?
        public struct Scope: Codable, Sendable, Hashable { public var id: Int?; public var environmentScope: String }
        public var kind: Kind? { Kind(rawValue: name) }
        /// 0 to 100, of the kinds that have it.
        public var percentage: Int? { (parameters?["percentage"] ?? parameters?["rollout"]).flatMap(Int.init) }

        public init(id: Int? = nil, _ kind: Kind, _ parameters: [String: String] = [:], in scopes: [String] = ["*"]) { self.id = id; name = kind.rawValue; self.parameters = parameters; self.scopes = scopes.map { Scope(environmentScope: $0) } }
        var json: JSON {
            var out: [String: JSON] = ["name": .string(name), "parameters": .map((parameters ?? [:]).mapValues(JSON.string)), "scopes": .list((scopes ?? []).map { s in .map(["environment_scope": .string(s.environmentScope)].merging(s.id.map { ["id": .int($0)] } ?? [:]) { $1 }) })]
            if let id { out["id"] = .int(id) }
            return .map(out)
        }
    }
}

/// Terraform's memory of what it has built, kept by the project.
public struct TerraformState: Codable, Sendable, Hashable, Identifiable {
    /// `gid://gitlab/Terraform::State/1`
    public var id: String
    public var name: String
    public var lockedAt: Date?
    public var lockedBy: User?
    public var updatedAt: Date?
    public var serial: Int?
    public var downloadPath: String?
}

public struct PagesSite: Codable, Sendable, Hashable {
    public var url: String
    public var isUniqueDomainEnabled: Bool?
    public var forceHttps: Bool?
    public var primaryDomain: String?
    public var deployments: [Published]?
    public struct Published: Codable, Sendable, Hashable { public var createdAt: Date?; public var url: String; public var pathPrefix: String?; public var rootDirectory: String? }
    public struct Domain: Codable, Sendable, Hashable, Identifiable { public var domain: String; public var url: String?; public var verified: Bool?; public var autoSslEnabled: Bool?; public var id: String { domain } }
}

/// How a project or a group is set up: only what the app shows. Secrets that come along are dropped before anything is kept.
public struct Setup: Codable, Sendable, Hashable {
    public private(set) var fields: [String: JSON]
    private static let secret: Set<String> = ["runners_token", "import_url", "owner", "permissions", "_links", "container_expiration_policy", "secret_push_protection_enabled", "statistics"]

    /// The settings of a whole instance are full of keys to other services; none of them is ever kept or shown.
    private static func isSecret(_ key: String, _ value: JSON) -> Bool {
        if secret.contains(key) { return true }
        switch value { case .bool, .int, .double: return false; default: return ["token", "secret", "password", "_key", "credential", "certificate", "dsn", "salt"].contains(where: key.contains) }
    }

    public init(_ fields: [String: JSON]) { self.fields = fields.filter { $0.value != .null && !Self.isSecret($0.key, $0.value) } }
    public init(from decoder: any Decoder) throws { self.init(try decoder.singleValueContainer().decode([String: JSON].self)) }
    public func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(fields) }

    /// A setting the server doesn't know, because of its version or tier, isn't there, and isn't shown.
    public func has(_ key: String) -> Bool { fields[key] != nil }
    public func text(_ key: String) -> String? { fields[key]?.text }
    public func on(_ key: String) -> Bool? { if case let .bool(v)? = fields[key] { v } else { nil } }
    public func number(_ key: String) -> Int? { if case let .int(v)? = fields[key] { v } else { nil } }
    public func words(_ key: String) -> [String] { if case let .list(v)? = fields[key] { v.compactMap(\.text) } else { [] } }
    public subscript(_ key: String) -> JSON? { get { fields[key] } set { fields[key] = newValue } }
}

// MARK: calls

public extension Calls {
    // MARK: people

    static func add(in space: Space, member user: Int, _ level: Int, until day: String?) -> Endpoint<Nothing> {
        Endpoint(.post, space.path + ["members"], body: ["user_id": .int(user), "access_level": .int(level), "expires_at": day.map(JSON.string) ?? .null])
    }
    static func update(in space: Space, member user: Int, _ level: Int, until day: String?) -> Endpoint<Nothing> {
        Endpoint(.put, space.path + ["members", String(user)], body: ["access_level": .int(level), "expires_at": .string(day ?? "")])
    }
    static func remove(in space: Space, member user: Int) -> Endpoint<Nothing> { Endpoint(.delete, space.path + ["members", String(user)]) }
    static func people(_ words: String) -> Endpoint<[User]> { Endpoint(.get, ["users"], query: ["search": words, "active": "true", "without_project_bots": "true"]) }
    static func invitations(in space: Space) -> Endpoint<[Invited]> { Endpoint(.get, space.path + ["invitations"]) }
    static func invite(in space: Space, _ email: String, _ level: Int, until day: String?) -> Endpoint<JSON> {
        Endpoint(.post, space.path + ["invitations"], body: ["email": .string(email), "access_level": .int(level), "expires_at": day.map(JSON.string) ?? .null])
    }
    static func remove(in space: Space, invitation email: String) -> Endpoint<Nothing> { Endpoint(.delete, space.path + ["invitations", email]) }
    static func askers(in space: Space) -> Endpoint<[Asker]> { Endpoint(.get, space.path + ["access_requests"]) }
    static func admit(in space: Space, _ user: Int, _ level: Int) -> Endpoint<Nothing> { Endpoint(.put, space.path + ["access_requests", String(user), "approve"], body: ["access_level": .int(level)]) }
    static func refuse(in space: Space, _ user: Int) -> Endpoint<Nothing> { Endpoint(.delete, space.path + ["access_requests", String(user)]) }
    static func share(_ space: Space, with group: Int, _ level: Int, until day: String?) -> Endpoint<Nothing> {
        Endpoint(.post, space.path + ["share"], body: ["group_id": .int(group), "group_access": .int(level), "expires_at": day.map(JSON.string) ?? .null])
    }
    static func unshare(_ space: Space, with group: Int) -> Endpoint<Nothing> { Endpoint(.delete, space.path + ["share", String(group)]) }

    // MARK: variables

    private static func values(_ space: Space, _ rest: String...) -> [String] { (space == .instance ? ["admin", "ci"] : space.path) + ["variables"] + rest }
    static func variables(in space: Space) -> Endpoint<[Variable]> { Endpoint(.get, values(space)) }
    static func createVariable(in space: Space, _ fields: [String: JSON]) -> Endpoint<Variable> { Endpoint(.post, values(space), body: fields) }
    /// The same name may stand for several environments, so the scope is part of which one it is.
    static func update(in space: Space, variable: Variable, _ fields: [String: JSON]) -> Endpoint<Variable> {
        Endpoint(.put, values(space, variable.key), query: ["filter[environment_scope]": variable.environmentScope], body: fields)
    }
    static func delete(in space: Space, variable: Variable) -> Endpoint<Nothing> { Endpoint(.delete, values(space, variable.key), query: ["filter[environment_scope]": variable.environmentScope]) }

    // MARK: schedules and triggers

    private static func schedule(_ id: ProjectID, _ rest: String...) -> [String] { ["projects", id.raw, "pipeline_schedules"] + rest }

    static func schedules(_ id: ProjectID) -> Endpoint<[Schedule]> { Endpoint(.get, schedule(id)) }
    static func schedule(_ id: ProjectID, _ number: Int) -> Endpoint<Schedule> { Endpoint(.get, schedule(id, String(number))) }
    static func createSchedule(_ id: ProjectID, _ fields: [String: JSON]) -> Endpoint<Schedule> { Endpoint(.post, schedule(id), body: fields) }
    static func update(_ id: ProjectID, schedule number: Int, _ fields: [String: JSON]) -> Endpoint<Schedule> { Endpoint(.put, schedule(id, String(number)), body: fields) }
    static func delete(_ id: ProjectID, schedule number: Int) -> Endpoint<Nothing> { Endpoint(.delete, schedule(id, String(number))) }
    static func play(_ id: ProjectID, schedule number: Int) -> Endpoint<Nothing> { Endpoint(.post, schedule(id, String(number), "play")) }
    /// It runs with its owner's rights, and only the owner changes it.
    static func own(_ id: ProjectID, schedule number: Int) -> Endpoint<Schedule> { Endpoint(.post, schedule(id, String(number), "take_ownership")) }
    static func set(_ id: ProjectID, schedule number: Int, variable: Variable, new: Bool) -> Endpoint<Nothing> {
        let body: [String: JSON] = ["key": .string(variable.key), "value": .string(variable.value ?? ""), "variable_type": .string(variable.variableType ?? "env_var")]
        return new ? Endpoint(.post, schedule(id, String(number), "variables"), body: body) : Endpoint(.put, schedule(id, String(number), "variables", variable.key), body: body)
    }
    static func delete(_ id: ProjectID, schedule number: Int, variable key: String) -> Endpoint<Nothing> { Endpoint(.delete, schedule(id, String(number), "variables", key)) }

    static func triggers(_ id: ProjectID) -> Endpoint<[Trigger]> { Endpoint(.get, ["projects", id.raw, "triggers"]) }
    static func createTrigger(_ id: ProjectID, _ about: String) -> Endpoint<Trigger> { Endpoint(.post, ["projects", id.raw, "triggers"], body: ["description": .string(about)]) }
    static func delete(_ id: ProjectID, trigger: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "triggers", String(trigger)]) }

    // MARK: runners

    static func runners(in space: Space) -> Endpoint<[Runner]> { Endpoint(.get, space.path + (space == .instance ? ["runners", "all"] : ["runners"])) }
    static func runner(_ id: Int) -> Endpoint<Runner> { Endpoint(.get, ["runners", String(id)]) }
    static func jobs(runner id: Int) -> Endpoint<[Job]> { Endpoint(.get, ["runners", String(id), "jobs"], query: ["order_by": "id", "sort": "desc"]) }
    /// `runner_type` with `project_id` or `group_id` says whom it serves.
    static func createRunner(_ fields: [String: JSON]) -> Endpoint<Runner.Made> { Endpoint(.post, ["user", "runners"], body: fields) }
    static func update(runner id: Int, _ fields: [String: JSON]) -> Endpoint<Runner> { Endpoint(.put, ["runners", String(id)], body: fields) }
    static func delete(runner id: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["runners", String(id)]) }
    /// One that serves several projects leaves only this one.
    static func detach(_ project: ProjectID, runner id: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", project.raw, "runners", String(id)]) }

    // MARK: protection

    static func protectedBranches(_ id: ProjectID) -> Endpoint<[ProtectedBranch]> { Endpoint(.get, ["projects", id.raw, "protected_branches"]) }
    static func protect(_ id: ProjectID, branch: String, push: Int, merge: Int, force: Bool) -> Endpoint<ProtectedBranch> {
        Endpoint(.post, ["projects", id.raw, "protected_branches"], body: ["name": .string(branch), "push_access_level": .int(push), "merge_access_level": .int(merge), "allow_force_push": .bool(force)])
    }
    /// The step that is there is changed in its place; without its number a second one would be added.
    static func update(_ id: ProjectID, branch: ProtectedBranch, push: Int?, merge: Int?, force: Bool?) -> Endpoint<ProtectedBranch> {
        func step(_ list: [ProtectedBranch.Step]?, _ level: Int) -> JSON {
            .list([.map(["access_level": .int(level)].merging(list?.first { !$0.isNamed }?.id.map { ["id": .int($0)] } ?? [:]) { $1 })])
        }
        var body: [String: JSON] = [:]
        if let push { body["allowed_to_push"] = step(branch.pushAccessLevels, push) }
        if let merge { body["allowed_to_merge"] = step(branch.mergeAccessLevels, merge) }
        if let force { body["allow_force_push"] = .bool(force) }
        return Endpoint(.patch, ["projects", id.raw, "protected_branches", branch.name], body: body)
    }
    static func unprotect(_ id: ProjectID, branch: String) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "protected_branches", branch]) }
    static func protectedTags(_ id: ProjectID) -> Endpoint<[ProtectedTag]> { Endpoint(.get, ["projects", id.raw, "protected_tags"]) }
    static func protect(_ id: ProjectID, tag: String, create: Int) -> Endpoint<ProtectedTag> { Endpoint(.post, ["projects", id.raw, "protected_tags"], body: ["name": .string(tag), "create_access_level": .int(create)]) }
    static func unprotect(_ id: ProjectID, tag: String) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "protected_tags", tag]) }

    // MARK: webhooks

    static func hooks(in space: Space) -> Endpoint<[Hook]> { Endpoint(.get, space.path + ["hooks"]) }
    static func hook(in space: Space, _ id: Int) -> Endpoint<Hook> { Endpoint(.get, space.path + ["hooks", String(id)]) }
    static func createHook(in space: Space, _ fields: [String: JSON]) -> Endpoint<Hook> { Endpoint(.post, space.path + ["hooks"], body: fields) }
    static func update(in space: Space, hook id: Int, _ fields: [String: JSON]) -> Endpoint<Hook> { Endpoint(.put, space.path + ["hooks", String(id)], body: fields) }
    static func delete(in space: Space, hook id: Int) -> Endpoint<Nothing> { Endpoint(.delete, space.path + ["hooks", String(id)]) }
    /// A hook of the instance has one test for everything.
    static func test(in space: Space, hook id: Int, _ event: Hook.Event) -> Endpoint<Nothing> { Endpoint(.post, space.path + ["hooks", String(id)] + (space == .instance ? [] : ["test", event.rawValue])) }
    /// By twenty at most: a server refuses a larger page of them.
    static func deliveries(in space: Space, hook id: Int) -> Endpoint<[Hook.Delivery]> { Endpoint(.get, space.path + ["hooks", String(id), "events"]) }
    static func resend(in space: Space, hook id: Int, _ delivery: Int) -> Endpoint<Nothing> { Endpoint(.post, space.path + ["hooks", String(id), "events", String(delivery), "resend"]) }

    // MARK: keys and tokens

    static func deployKeys(_ id: ProjectID) -> Endpoint<[DeployKey]> { Endpoint(.get, ["projects", id.raw, "deploy_keys"]) }
    static func createDeployKey(_ id: ProjectID, title: String, key: String, canPush: Bool) -> Endpoint<DeployKey> {
        Endpoint(.post, ["projects", id.raw, "deploy_keys"], body: ["title": .string(title), "key": .string(key), "can_push": .bool(canPush)])
    }
    static func update(_ id: ProjectID, deployKey: Int, title: String, canPush: Bool) -> Endpoint<DeployKey> { Endpoint(.put, ["projects", id.raw, "deploy_keys", String(deployKey)], body: ["title": .string(title), "can_push": .bool(canPush)]) }
    static func delete(_ id: ProjectID, deployKey: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "deploy_keys", String(deployKey)]) }

    static func deployTokens(in space: Space) -> Endpoint<[DeployToken]> { Endpoint(.get, space.path + ["deploy_tokens"], query: ["active": "true"]) }
    static func createDeployToken(in space: Space, name: String, scopes: [String], until day: String?) -> Endpoint<DeployToken> {
        Endpoint(.post, space.path + ["deploy_tokens"], body: ["name": .string(name), "scopes": .list(scopes.map(JSON.string)), "expires_at": day.map(JSON.string) ?? .null])
    }
    static func delete(in space: Space, deployToken: Int) -> Endpoint<Nothing> { Endpoint(.delete, space.path + ["deploy_tokens", String(deployToken)]) }

    static func accessTokens(in space: Space) -> Endpoint<[AccessToken]> { Endpoint(.get, space.path + ["access_tokens"], query: ["state": "active"]) }
    static func createAccessToken(in space: Space, name: String, _ level: Int, scopes: [String], until day: String) -> Endpoint<AccessToken> {
        Endpoint(.post, space.path + ["access_tokens"], body: ["name": .string(name), "access_level": .int(level), "scopes": .list(scopes.map(JSON.string)), "expires_at": .string(day)])
    }
    /// The old word stops working at once, the new one comes back.
    static func rotate(in space: Space, accessToken: Int, until day: String) -> Endpoint<AccessToken> { Endpoint(.post, space.path + ["access_tokens", String(accessToken), "rotate"], body: ["expires_at": .string(day)]) }
    static func delete(in space: Space, accessToken: Int) -> Endpoint<Nothing> { Endpoint(.delete, space.path + ["access_tokens", String(accessToken)]) }

    // MARK: feature flags

    static func flags(_ id: ProjectID) -> Endpoint<[FeatureFlag]> { Endpoint(.get, ["projects", id.raw, "feature_flags"]) }
    static func createFlag(_ id: ProjectID, name: String, about: String, active: Bool, _ strategies: [FeatureFlag.Strategy]) -> Endpoint<FeatureFlag> {
        Endpoint(.post, ["projects", id.raw, "feature_flags"], body: ["name": .string(name), "version": "new_version_flag", "description": .string(about), "active": .bool(active), "strategies": .list(strategies.map(\.json))])
    }
    static func update(_ id: ProjectID, flag name: String, _ fields: [String: JSON]) -> Endpoint<FeatureFlag> { Endpoint(.put, ["projects", id.raw, "feature_flags", name], body: fields) }
    /// The ones that were there and aren't any more are named too, or they would stay.
    static func strategies(_ now: [FeatureFlag.Strategy], instead before: [FeatureFlag.Strategy]) -> JSON {
        let left = Set(now.compactMap(\.id))
        return .list(now.map(\.json) + before.compactMap(\.id).filter { !left.contains($0) }.map { ["id": .int($0), "_destroy": true] })
    }
    static func delete(_ id: ProjectID, flag name: String) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "feature_flags", name]) }

    // MARK: pages

    static func pages(_ id: ProjectID) -> Endpoint<PagesSite> { Endpoint(.get, ["projects", id.raw, "pages"]) }
    static func update(_ id: ProjectID, pages fields: [String: JSON]) -> Endpoint<PagesSite> { Endpoint(.patch, ["projects", id.raw, "pages"], body: fields) }
    static func unpublish(_ id: ProjectID) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "pages"]) }
    static func domains(_ id: ProjectID) -> Endpoint<[PagesSite.Domain]> { Endpoint(.get, ["projects", id.raw, "pages", "domains"]) }

    // MARK: settings

    static func settings(_ space: Space) -> Endpoint<Setup> { Endpoint(.get, space == .instance ? ["application", "settings"] : space.path, query: space.isGroup ? ["with_projects": "false"] : [:]) }
    static func update(_ space: Space, settings: [String: JSON]) -> Endpoint<Setup> { Endpoint(.put, space == .instance ? ["application", "settings"] : space.path, body: settings) }
    static func archive(_ id: ProjectID, _ on: Bool) -> Endpoint<Nothing> { Endpoint(.post, ["projects", id.raw, on ? "archive" : "unarchive"]) }
    static func transfer(_ id: ProjectID, to namespace: String) -> Endpoint<Project> { Endpoint(.put, ["projects", id.raw, "transfer"], body: ["namespace": .string(namespace)]) }
    /// On most servers it can be brought back for some days.
    static func delete(_ space: Space) -> Endpoint<Nothing> { Endpoint(.delete, space.path) }
    static func restore(_ space: Space) -> Endpoint<Nothing> { Endpoint(.post, space.path + ["restore"]) }
    static func createProject(_ fields: [String: JSON]) -> Endpoint<Project> { Endpoint(.post, ["projects"], body: fields) }
    static func createGroup(_ fields: [String: JSON]) -> Endpoint<Group> { Endpoint(.post, ["groups"], body: fields) }
    static func fork(_ id: ProjectID, _ fields: [String: JSON]) -> Endpoint<Project> { Endpoint(.post, ["projects", id.raw, "fork"], body: fields) }
    /// Where the person may put a project.
    static func namespaces(_ words: String? = nil) -> Endpoint<[Namespace]> { Endpoint(.get, ["namespaces"], query: ["search": words, "owned_only": nil]) }
}

public extension GitLab {
    /// The free edition before 19.6 changes only who may force and passes over the rest in silence: then the guard is made anew.
    @concurrent func change(_ id: ProjectID, _ guarded: ProtectedBranch, push: Int?, merge: Int?, force: Bool?) async throws -> ProtectedBranch {
        let now = try await get(Calls.update(id, branch: guarded, push: push, merge: merge, force: force))
        func has(_ list: [ProtectedBranch.Step]?, _ level: Int?) -> Bool { level == nil || (list?.contains { !$0.isNamed && $0.accessLevel == level } ?? false) }
        if has(now.pushAccessLevels, push), has(now.mergeAccessLevels, merge) { return now }
        func level(_ list: [ProtectedBranch.Step]?) -> Int { list?.first { !$0.isNamed }?.accessLevel ?? 0 }
        try await run(Calls.unprotect(id, branch: guarded.name))
        return try await get(Calls.protect(id, branch: guarded.name, push: push ?? level(now.pushAccessLevels), merge: merge ?? level(now.mergeAccessLevels), force: force ?? now.allowForcePush ?? false))
    }
}

// MARK: GraphQL

public extension GitLab {
    /// Everybody with rights here, those from the groups above too, and where the rights come from.
    @concurrent func members(in space: Space, path: String, search: String = "", after: String? = nil) async throws -> Slice<Member> {
        struct L: Decodable, Sendable { var integerValue: Int? }
        struct M: Decodable, Sendable { var id: String; var accessLevel: L?; var expiresAt: String?; var user: Graph.Person?; var project, group: Graph.Path? }
        struct S: Decodable, Sendable { var list: Graph.Nodes<M>? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let field = space.isGroup ? "groupMembers(relations: [DIRECT, INHERITED]" : "projectMembers(relations: [DIRECT, INHERITED, INVITED_GROUPS]"
        let a = try await graphQL("""
        query Members($path: ID!, $search: String, $after: String) { \(space.field)(fullPath: $path) { list: \(field), search: $search, sort: ACCESS_LEVEL_DESC, first: 50, after: $after) { \
        nodes { id accessLevel { integerValue } expiresAt user { \(Graph.person) } \(space.isGroup ? "group { fullPath }" : "... on ProjectMember { project { fullPath } } ... on GroupMember { group { fullPath } }") } pageInfo { hasNextPage endCursor } } } }
        """, ["path": .string(path), "search": search.isEmpty ? .null : .string(search), "after": after.map(JSON.string) ?? .null], as: Answer.self)
        guard let list = (a.project ?? a.group)?.list else { throw Failure.notFound }
        // the same person may come twice: by themselves and through a group. The highest rights count, and stand first
        var seen: Set<Int> = []
        return Slice(list.nodes.compactMap { m in
            guard let user = m.user?.user, seen.insert(user.id).inserted else { return nil }
            let from = m.group?.fullPath
            return Member(user: user, level: m.accessLevel?.integerValue ?? 0, expires: m.expiresAt.map { String($0.prefix(10)) }, source: from.map { $0.lowercased() == path.lowercased() && space.isGroup ? nil : $0 } ?? nil)
        }, next: list.pageInfo.flatMap { $0.hasNextPage ? $0.endCursor : nil })
    }

    @concurrent func terraform(_ project: String) async throws -> [TerraformState] {
        struct V: Decodable, Sendable { var serial: Int?; var downloadPath: String? }
        struct T: Decodable, Sendable { var id, name: String; var lockedAt, updatedAt: Date?; var lockedByUser: Graph.Person?; var latestVersion: V? }
        struct P: Decodable, Sendable { var terraformStates: Graph.Nodes<T>? }
        struct Answer: Decodable, Sendable { var project: P? }
        let a = try await graphQL("query States($path: ID!) { project(fullPath: $path) { terraformStates(first: 100) { nodes { id name lockedAt updatedAt lockedByUser { \(Graph.person) } latestVersion { serial downloadPath } } } } }", ["path": .string(project)], as: Answer.self)
        guard let list = a.project?.terraformStates else { throw Failure.notFound }
        return list.nodes.map { TerraformState(id: $0.id, name: $0.name, lockedAt: $0.lockedAt, lockedBy: $0.lockedByUser?.user, updatedAt: $0.updatedAt, serial: $0.latestVersion?.serial, downloadPath: $0.latestVersion?.downloadPath) }
    }
    @concurrent func lock(_ state: TerraformState, _ on: Bool) async throws {
        try await tell(on ? "LockState" : "UnlockState", on ? "terraformStateLock" : "terraformStateUnlock", on ? "TerraformStateLockInput" : "TerraformStateUnlockInput", ["id": .string(state.id)])
    }
    @concurrent func delete(_ state: TerraformState) async throws { try await tell("DeleteState", "terraformStateDelete", "TerraformStateDeleteInput", ["id": .string(state.id)]) }
}
