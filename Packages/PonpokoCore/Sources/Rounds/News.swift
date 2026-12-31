import Foundation
import GitLabAPI
import Texts
import UserNotifications
import Vault

/// A pipeline somebody waits for.
public struct Followed: Codable, Sendable, Hashable, Identifiable {
    public var account: UUID
    public var project: String
    public var name: String
    public var pipeline: Int
    public var ref: String?
    public var title: String?
    public var typical: Double?
    public var since: Date
    public var status: String
    public var id: String { "\(account.uuidString) \(pipeline)" }

    public init(account: UUID, run: Run, since: Date = .now) {
        self.account = account
        project = run.project
        name = run.name
        pipeline = run.flow.pipeline.id
        ref = run.flow.pipeline.ref
        title = run.flow.pipeline.name ?? run.flow.commit
        typical = run.typical
        status = run.flow.pipeline.status
        self.since = since
    }
    public var place: Place { .pipeline(ProjectID(path: project), pipeline) }
    public var isOver: Bool { Self.over.contains(status) }
    static let over: Set = ["success", "failed", "canceled", "skipped", "manual"]
}

/// What the app remembers between its looks at the servers.
public struct Memory: Codable, Sendable, Hashable {
    /// The newest to-do each account was told of. Numbers only grow, so one is enough.
    public var newest: [UUID: Int] = [:]
    public var waiting: [UUID: Int] = [:]
    public var followed: [Followed] = []
    public var looked: Date?
    public init() {}

    /// To-dos nobody was told of, the oldest first. The first look at an account only learns what there is.
    public mutating func fresh(_ todos: [Todo], of account: UUID) -> [Todo] {
        let top = todos.map(\.id).max() ?? 0
        guard let known = newest[account] else { newest[account] = top; return [] }
        newest[account] = max(known, top)
        return todos.filter { $0.id > known && $0.state == "pending" }.sorted { $0.id < $1.id }
    }

    /// The person has seen the list itself.
    public mutating func saw(_ todos: [Todo], of account: UUID) { newest[account] = max(newest[account] ?? 0, todos.map(\.id).max() ?? 0) }

    public mutating func forget(_ account: UUID) {
        newest[account] = nil
        waiting[account] = nil
        followed.removeAll { $0.account == account }
    }
}

/// One notification, before the system has it.
public struct News: Sendable, Hashable, Identifiable {
    public var id: String
    /// Notifications of one project are stacked.
    public var thread: String
    public var title: String
    public var subtitle: String
    public var body: String
    public var address: String
    public var account: UUID
    /// The to-do it is about: one that was dealt with elsewhere takes its notification away.
    public var todo: Int?

    public static func id(todo: Int, of account: UUID) -> String { "todo \(account.uuidString) \(todo)" }
    static func id(run: Followed) -> String { "run \(run.id)" }

    /// `hidden` when the app is locked: a notification then says that there is something and not what.
    public init(_ todo: Todo, of account: UUID, hidden: Bool, plain: (String) -> String) {
        let words = plain(todo.body ?? ""), title = todo.target?.title ?? words
        self.id = Self.id(todo: todo.id, of: account)
        self.account = account
        self.todo = todo.id
        address = todo.targetUrl
        thread = hidden ? account.uuidString : todo.project?.pathWithNamespace ?? account.uuidString
        if hidden {
            (self.title, subtitle, body) = (T.newsHidden, "", todo.phrase)
        } else {
            self.title = todo.author?.name ?? todo.project?.name ?? "GitLab"
            subtitle = title
            body = todo.kind == .mentions && !words.isEmpty && words != title ? words : [todo.phrase, todo.target?.references?.full ?? todo.project?.pathWithNamespace].compactMap(\.self).joined(separator: " · ")
        }
    }

    public init(_ run: Followed, address: String, length: String?, hidden: Bool) {
        id = Self.id(run: run)
        account = run.account
        self.address = address
        thread = hidden ? run.account.uuidString : run.project
        title = switch run.status { case "success": T.newsRunGood; case "failed": T.newsRunBad; case "canceled": T.newsRunStopped; case "manual": T.newsRunManual; default: T.newsRunOver }
        subtitle = hidden ? "" : [run.name, run.ref.map(Ref.short)].compactMap(\.self).joined(separator: " · ")
        body = hidden ? "" : [run.title, length].compactMap(\.self).filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

public extension Todo {
    /// What happened, in the app's words.
    var phrase: String {
        switch actionName {
        case "assigned": T.todoAssigned
        case "mentioned": T.todoMentioned
        case "directly_addressed": T.todoAddressed
        case "review_requested": T.todoReview
        case "review_submitted": T.todoReviewed
        case "approval_required", "added_approver": T.todoApproval
        case "build_failed": T.todoBuild
        case "unmergeable": T.todoUnmergeable
        case "merge_train_removed": T.todoTrain
        case "marked": T.todoMarked
        case "member_access_requested": T.todoAccess
        default: actionName.replacing("_", with: " ")
        }
    }
}

public extension News {
    /// As the system takes it: what is on it, and what its buttons and a tap need to know.
    func fill(_ content: UNMutableNotificationContent, _ todo: Todo) {
        fill(content)
        content.userInfo["todo"] = todo.id
        content.categoryIdentifier = todo.kind == .mentions ? "mention" : "todo"
    }

    func fill(_ content: UNMutableNotificationContent) {
        (content.title, content.subtitle, content.body) = (title, subtitle, body)
        content.threadIdentifier = thread
        content.sound = .default
        content.userInfo["account"] = account.uuidString
        content.userInfo["url"] = address
    }
}
