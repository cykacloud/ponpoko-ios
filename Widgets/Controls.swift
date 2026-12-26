import AppIntents
import Glance
import Rounds
import Signs
import SwiftUI
import Texts
import WidgetKit

// Buttons for Control Centre, the lock screen and the Action button.

struct InboxControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "control.inbox", provider: Count()) { count in
            ControlWidgetButton(action: OpenSection(.inbox)) { Label(T.inboxTitle, .inboxFull); if let count { Text(String(count)) } }
        }
        .displayName("setup.inbox")
    }

    struct Count: ControlValueProvider {
        let previewValue: Int? = nil
        func currentValue() async -> Int? {
            guard let outpost = Outpost(), let account = outpost.account(nil) else { return nil }
            let look: (value: Waiting?, at: Date?, failure: Any?) = await outpost.look(.inbox, account) { try await $0.waiting() }
            return look.value?.count
        }
    }
}

struct NewIssueControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "control.new") { ControlWidgetButton(action: StartIssue()) { Label(T.widgetsNew, .edit) } }.displayName("intent.new")
    }
}

struct SearchControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "control.search") { ControlWidgetButton(action: OpenSection(.search)) { Label(T.widgetsSearch, .search) } }.displayName("intent.find")
    }
}
