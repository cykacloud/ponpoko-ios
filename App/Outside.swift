import Design
import Glance
import GitLabAPI
import Kit
import Rounds
import SwiftUI
import Texts
import UIKit
import UserNotifications
import Vault
import WidgetKit

/// What reaches the app past its screens: notifications, actions of its icon, and what the system asks of it for widgets
/// and shortcuts.
final class Delegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ app: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        let work = Workspace.shared
        work.courier.prepare()
        work.courier.resume(work)
        return true
    }

    func application(_ app: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let action = options.shortcutItem { Self.act(action) }
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }

    func application(_ app: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) { Task { await Push.shared.came(token, .shared) } }
    // the signature has no right to pushes, and most have none: the app looks for news by itself
    func application(_ app: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error) {}

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .list, .sound] }

    // Not the `async` form: it answers the system from any thread, and UIKit stops the app for that.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        let answer = Courier.Answer(response)
        nonisolated(unsafe) let done = done
        Task { @MainActor in
            await Workspace.shared.courier.answered(answer, Workspace.shared)
            done()
        }
    }

    static func act(_ item: UIApplicationShortcutItem) { if let door = URL(string: item.type).flatMap(Door.init) { Workspace.shared.door = door } }

    /// The list on a long press of the icon.
    static func offer(_ work: Workspace) {
        guard let session = work.session else { UIApplication.shared.shortcutItems = []; return }
        func item(_ door: Door, _ title: String, _ icon: Icon, _ subtitle: String? = nil) -> UIApplicationShortcutItem {
            UIApplicationShortcutItem(type: door.url.absoluteString, localizedTitle: title, localizedSubtitle: subtitle, icon: UIApplicationShortcutIcon(systemImageName: icon.symbol))
        }
        UIApplication.shared.shortcutItems = [
            item(.section(.inbox, account: nil), T.inboxTitle, .inboxFull, work.waiting > 0 ? String(work.waiting) : nil), item(.section(.reviews, account: nil), T.reviewsTitle, .gitMerge),
            item(.search, T.searchTitle, .search),
        ] + (session.canWrite ? [item(.newIssue, T.widgetsNew, .edit)] : [])
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ scene: UIWindowScene, performActionFor item: UIApplicationShortcutItem) async -> Bool { Delegate.act(item); return true }
}

extension Here {
    /// In the app itself the answers come from its open state, not from the copies widgets read.
    static func settle(_ work: Workspace) {
        accounts = { (work.book.accounts, work.session?.account) }
        gitlab = { work.gitlab(for: $0) }
        questions = { id in work.session?.id == id ? work.session?.questions ?? [] : work.common.flatMap { Question.shelf(id, in: $0.folder).read() } ?? [] }
        sieves = { id in work.session?.id == id ? work.session?.sieves ?? [] : work.common.flatMap { Sieve.shelf(id, in: $0.folder).read() } ?? [] }
        enter = { work.door = $0 }
        refresh = { await work.courier.refresh($0, work) }
        unfollow = { id in work.courier.memory.followed.filter { $0.pipeline == id }.forEach(work.courier.unfollow) }
    }
}

extension Workspace {
    /// The app is being left: what stands outside it is brought up to date.
    func leaveBehind() async {
        courier.plan(self)
        Delegate.offer(self)
        await lend()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// The demo has no server a widget could ask: it leaves its answers.
    private func lend() async {
        guard let common, let session, session.account.demo else { return }
        let glimpses = Glimpses(in: common.folder), gitlab = session.gitlab, id = session.id
        if let v = try? await gitlab.waiting() { glimpses.keep(v, .inbox, of: id) }
        if let v = try? await gitlab.reviews() { glimpses.keep(v, .reviews, of: id) }
        if let v = try? await gitlab.days(of: session.me.id, 140, known: nil) { glimpses.keep(v, .days, of: id) }
        if let v = try? await gitlab.run(in: nil, ref: nil) { glimpses.keep(Optional(v), .run(project: nil, ref: nil), of: id) }
        for q in session.questions { if let v = try? await gitlab.get(Calls.glql(q.glql.block)) { glimpses.keep(v, .question(q.id), of: id) } }
        for f in session.sieves { if let v = try? await gitlab.caught(by: f, me: session.me.username).found { glimpses.keep(v, .filter(f.id), of: id) } }
        guard let projects = try? await gitlab.page(Calls.projects(.mine), 1, size: 20).items.map(\.pathWithNamespace) else { return }
        glimpses.keep(projects, .projects, of: id)
        for p in projects { if let v = try? await gitlab.run(in: p, ref: nil) { glimpses.keep(Optional(v), .run(project: p, ref: nil), of: id) } }
    }
}
