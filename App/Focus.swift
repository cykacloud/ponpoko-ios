import AppIntents
import Foundation
import Kit

/// The app's filter in a Focus of the system: one account at work, another at home. It is called when the Focus begins,
/// and once more without an account when it ends.
struct AccountFocus: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "focus.intent"
    static let description: IntentDescription? = "focus.intent.about"
    @Parameter(title: "entity.account") var account: AccountEntity?

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(account?.name ?? "")", subtitle: "\(account?.server ?? "")") }

    /// Notifications carry the account they are of, and the others don't sound while it lasts.
    var appContext: FocusFilterAppContext {
        FocusFilterAppContext(notificationFilterPredicate: account.map { NSPredicate(format: "SELF IN %@", [$0.id.uuidString]) })
    }

    @MainActor func perform() async throws -> some IntentResult { Workspace.shared.focused(on: account?.id); return .result() }
}
