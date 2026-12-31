import Foundation
import GitLabAPI
import Vault

/// What a GitLab says in a push of its own, from 19.3. We ask it to send nothing but numbers, so Apple carries no names and no
/// words: what they mean is asked of the server right on the device.
public struct Pushed: Sendable, Hashable {
    public var todo: Int
    public var user: Int

    public init?(_ info: [AnyHashable: Any]) {
        guard let gitlab = info["gitlab"] as? [String: Any], gitlab["type"] as? String == "todo", let todo = gitlab["todo_id"] as? Int, let user = gitlab["user_id"] as? Int else { return nil }
        self.todo = todo
        self.user = user
    }

    /// Nothing in a push names its server, and people on two servers may have one number: it is the one whose list has this to-do.
    public func find(in accounts: [Account], _ client: (Account) -> GitLab?) async -> (Account, Todo)? {
        for account in accounts where account.user.id == user {
            // it was made a moment ago, so it is among the first
            guard let gitlab = client(account), let page = try? await gitlab.page(Calls.todos(), 1, size: 50), let found = page.items.first(where: { $0.id == todo }) else { continue }
            return (account, found)
        }
        return nil
    }

    // MARK: what was told already

    private static func shelf(_ common: Common) -> Shelf<[UUID: [Int]]> { Shelf("pushed", in: common.folder) }

    /// The app looks at the server by itself too, and a to-do is told of once.
    public static func told(_ account: UUID, _ common: Common) -> Set<Int> { Set(shelf(common).read()?[account] ?? []) }
    public static func tell(_ todo: Int, _ account: UUID, _ common: Common) {
        var all = shelf(common).read() ?? [:]
        all[account] = Array(((all[account] ?? []).filter { $0 != todo } + [todo]).suffix(60))
        try? shelf(common).write(all)
    }
}

public extension Calls {
    /// This device wants the pushes of this server. `token` is Apple's name for the app on it.
    static func push(to token: String, sandbox: Bool, app: String, version: String, language: String) -> Endpoint<Nothing> {
        Endpoint(.post, ["user", "push_subscriptions"], body: [
            "device_token": .string(token), "platform": "ios", "apns_environment": .string(sandbox ? "sandbox" : "production"), "bundle_id": .string(app),
            "app_version": .string(version), "locale": .string(language), "payload_mode": "id_only",
        ])
    }
    static func noPush(to token: String) -> Endpoint<Nothing> { Endpoint(.delete, ["user", "push_subscriptions"], body: ["device_token": .string(token)]) }
}
