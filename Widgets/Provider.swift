import AppIntents
import GitLabAPI
import Glance
import Rounds
import SwiftUI
import Texts
import Vault
import WidgetKit

struct Moment<Setup: WidgetConfigurationIntent, Value: Sendable>: TimelineEntry {
    var date = Date.now
    var setup: Setup
    var sight: Sight<Value>
}

/// One provider for every widget: finds the account, asks its server, falls back on what was kept.
struct Provider<Setup: WidgetConfigurationIntent, Value: Codable & Sendable>: AppIntentTimelineProvider {
    typealias Look = (value: Value?, at: Date?, failure: Failure?)

    /// For the system's gallery, before anybody has signed in.
    let sample: Value
    let account: @Sendable (Setup) -> UUID?
    let ask: @Sendable (Setup, Outpost, Account) async -> (Look, Trouble?)
    var people: @Sendable (Value) -> [User?] = { _ in [] }
    /// How long an answer is good for.
    var life: @Sendable (Value?) -> TimeInterval = { _ in 30 * 60 }

    func placeholder(in context: Context) -> Moment<Setup, Value> { Moment(setup: Setup(), sight: Sight(sample)) }

    func snapshot(for setup: Setup, in context: Context) async -> Moment<Setup, Value> {
        let moment = await look(setup)
        // the gallery shows what a widget is for, not what is missing
        return context.isPreview && moment.sight.value == nil ? Moment(setup: setup, sight: Sight(sample)) : moment
    }

    func timeline(for setup: Setup, in context: Context) async -> Timeline<Moment<Setup, Value>> {
        let moment = await look(setup)
        return Timeline(entries: [moment], policy: .after(Date(timeIntervalSinceNow: moment.sight.old == nil ? life(moment.sight.value) : 15 * 60)))
    }

    private func look(_ setup: Setup) async -> Moment<Setup, Value> {
        Tongues.here.settle()
        guard let outpost = Outpost() else { return Moment(setup: setup, sight: Sight(trouble: .noGroup)) }
        guard let account = outpost.account(account(setup)) else { return Moment(setup: setup, sight: Sight(trouble: .nobody)) }
        let (found, trouble) = await ask(setup, outpost, account)
        var sight = Sight<Value>(found.value, who: outpost.book.accounts.count > 1 ? account.user.name : nil, account: account.id, server: account.instance, hidden: outpost.preferences.hides, accent: outpost.preferences.accent)
        if let value = found.value {
            if found.failure != nil { sight.old = found.at }
            if !sight.hidden, let gitlab = outpost.gitlab(account) { sight.faces = await Portraits(in: outpost.common.folder).of(people(value), gitlab) }
        } else { sight.trouble = trouble ?? (account.demo ? .demo : Trouble(found.failure)) }
        return Moment(setup: setup, sight: sight)
    }
}
