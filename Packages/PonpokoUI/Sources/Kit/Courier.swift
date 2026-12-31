import ActivityKit
import BackgroundTasks
import Design
import Foundation
import GitLabAPI
import Markup
import Observation
import Rounds
import Texts
import UIKit
import UserNotifications
import Vault
import WidgetKit

/// Looks at the servers when nobody looks at the app, and tells what is new. There is no server of ours in between: iOS
/// wakes the app when it finds it right, from some minutes to hours apart.
@Observable
public final class Courier {
    public static let look = "ponpoko.look"

    public private(set) var memory: Memory
    /// Whether the system lets the app show notifications; nil until it was asked.
    public private(set) var allowed: Bool?
    @ObservationIgnored private let shelf: Shelf<Memory>
    @ObservationIgnored private var watches: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var registered: Set<String> = []

    init(_ shelf: Shelf<Memory>) { self.shelf = shelf; memory = shelf.read() ?? Memory() }

    private func change(_ edit: (inout Memory) -> Void) {
        var new = memory
        edit(&new)
        guard new != memory else { return }
        memory = new
        try? shelf.write(new)
    }

    // MARK: permission

    private var center: UNUserNotificationCenter { .current() }

    public func ask() async -> Bool {
        let yes = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        allowed = yes
        return yes
    }

    public func readPermission() async {
        let state = await center.notificationSettings().authorizationStatus
        allowed = state == .notDetermined ? nil : state != .denied
    }

    // MARK: what the person has seen in the app

    public func saw(_ todos: [Todo], of account: UUID) { change { $0.saw(todos, of: account) } }

    public func counted(_ count: Int, of account: UUID) { change { $0.waiting[account] = count } }

    func forget(_ account: UUID) {
        for run in memory.followed where run.account == account { unfollow(run) }
        change { $0.forget(account) }
    }

    // MARK: a look at every server

    /// Asks the system to wake the app again. It decides itself when.
    public func plan(_ work: Workspace) {
        guard work.preferences.notifies || !memory.followed.isEmpty else { return }
        let request = BGAppRefreshTaskRequest(identifier: Self.look)
        request.earliestBeginDate = Date(timeIntervalSinceNow: memory.followed.isEmpty ? 15 * 60 : 3 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    public func round(_ work: Workspace) async {
        for run in memory.followed { await check(run, work) }
        if work.preferences.notifies {
            for account in work.book.accounts where !account.demo {
                guard let gitlab = work.gitlab(for: account), let waiting = try? await gitlab.waiting() else { continue }
                await tell(waiting, account, work)
                if work.preferences.watchesMain, let mains = try? await gitlab.mains() { await tell(mains, account, work) }
            }
        }
        change { $0.looked = .now }
        await badge(work)
        WidgetCenter.shared.reloadAllTimelines()
    }

    #if DEBUG
    /// For scripts/taps.sh: the demo's newest to-dos as if they had just come.
    public func pretend(_ work: Workspace) async {
        guard let session = work.session, let waiting = try? await session.gitlab.waiting(), await ask() else { return }
        let ids = waiting.todos.map(\.id).sorted()
        change { $0.newest[session.id] = ids.dropLast(2).last ?? 0 }
        await tell(waiting, session.account, work)
        if work.preferences.watchesMain, let mains = try? await session.gitlab.mains() {
            change { $0.mains = [session.id: Dictionary(mains.map { ($0.project, 0) }) { a, _ in a }] }
            await tell(mains, session.account, work)
        }
    }
    #endif

    private func tell(_ mains: [Pulse], _ account: Account, _ work: Workspace) async {
        var broken: [Pulse] = []
        change { broken = $0.broken(mains, of: account.id) }
        for p in broken.prefix(5) {
            let project = ProjectID(path: p.project), content = UNMutableNotificationContent()
            let news = News(broken: p, of: account.id, address: account.instance.page(project, "-/pipelines/\(p.pipeline.id)").absoluteString, hidden: work.preferences.hides)
            news.fill(content)
            content.userInfo["project"] = p.project
            content.userInfo["pipeline"] = p.pipeline.id
            content.categoryIdentifier = "failed"
            if work.preferences.quiet.hushes(.main) { content.hush() }
            try? await center.add(UNNotificationRequest(identifier: news.id, content: content, trigger: nil))
        }
    }

    // MARK: a Focus of the system

    /// The account to open now that a Focus has begun or ended, when it isn't open already.
    func focused(on account: UUID?, open: UUID?) -> UUID? {
        var next: UUID?
        change { next = $0.focused(on: account, open: open) }
        return next
    }

    func tell(_ waiting: Waiting, _ account: Account, _ work: Workspace) async {
        var fresh: [Todo] = []
        change { fresh = $0.fresh(waiting.todos, of: account.id); $0.waiting[account.id] = waiting.count }
        if let common = work.common { Glimpses(in: common.folder).keep(waiting, .inbox, of: account.id) }
        let told = work.common.map { Pushed.told(account.id, $0) } ?? []
        fresh = fresh.filter { work.preferences.news.contains($0.kind) && !told.contains($0.id) }
        let hidden = work.preferences.hides
        for todo in fresh.suffix(8) { await show(News(todo, of: account.id, hidden: hidden) { Prose.summary($0, most: 300) }, todo, quiet: work.preferences.quiet.hushes(todo.pass)) }
        if fresh.count > 8 {
            let more = UNMutableNotificationContent()
            more.title = T.newsMore(count: fresh.count - 8)
            more.filterCriteria = account.id.uuidString
            if work.preferences.quiet.hushes(nil) { more.hush() }
            more.userInfo = ["door": Door.section(.inbox, account: account.id).url.absoluteString]
            try? await center.add(UNNotificationRequest(identifier: "more " + account.id.uuidString, content: more, trigger: nil))
        }
        // what was dealt with elsewhere needn't stand on the lock screen
        let pending = Set(waiting.todos.map(\.id)), oldest = waiting.todos.count < waiting.count ? waiting.todos.map(\.id).min() ?? 0 : 0
        let gone = await center.deliveredNotifications().map(\.request).filter { r in
            guard r.content.userInfo["account"] as? String == account.id.uuidString, let id = r.content.userInfo["todo"] as? Int else { return false }
            return id >= oldest && !pending.contains(id)
        }
        center.removeDeliveredNotifications(withIdentifiers: gone.map(\.identifier))
    }

    private func show(_ news: News, _ todo: Todo? = nil, run: Followed? = nil, quiet: Bool = false) async {
        let content = UNMutableNotificationContent()
        if let todo { news.fill(content, todo) } else { news.fill(content) }
        if let run {
            content.userInfo["project"] = run.project
            content.userInfo["pipeline"] = run.pipeline
            content.categoryIdentifier = run.status == "failed" ? "failed" : "run"
            content.interruptionLevel = .active
        }
        if quiet { content.hush() }
        try? await center.add(UNNotificationRequest(identifier: news.id, content: content, trigger: nil))
    }

    public func badge(_ work: Workspace) async {
        let ids = Set(work.book.accounts.map(\.id))
        try? await center.setBadgeCount(work.preferences.notifies && work.preferences.badge ? memory.waiting.filter { ids.contains($0.key) }.values.reduce(0, +) : 0)
    }

    // MARK: answers from a notification

    /// The buttons under notifications. Called once, before anything can arrive.
    public func prepare() {
        let done = UNNotificationAction(identifier: "done", title: T.newsDone, options: [.authenticationRequired], icon: UNNotificationActionIcon(systemImageName: Icon.check.symbol))
        let reply = UNTextInputNotificationAction(identifier: "reply", title: T.newsReply, options: [.authenticationRequired], icon: UNNotificationActionIcon(systemImageName: Icon.arrowBackUp.symbol), textInputButtonTitle: T.newsSend, textInputPlaceholder: T.newsReplyHint)
        let retry = UNNotificationAction(identifier: "retry", title: T.newsRetry, options: [.authenticationRequired], icon: UNNotificationActionIcon(systemImageName: Icon.refresh.symbol))
        center.setNotificationCategories([
            UNNotificationCategory(identifier: "mention", actions: [reply, done], intentIdentifiers: []), UNNotificationCategory(identifier: "todo", actions: [done], intentIdentifiers: []),
            UNNotificationCategory(identifier: "failed", actions: [retry], intentIdentifiers: []), UNNotificationCategory(identifier: "run", actions: [], intentIdentifiers: []),
        ])
    }

    public struct Answer: Sendable {
        var action: String
        var text: String?
        var account: UUID?
        var url: URL?
        var door: URL?
        var todo: Int?
        var project: String?
        var pipeline: Int?

        public nonisolated init(_ response: UNNotificationResponse) {
            let info = response.notification.request.content.userInfo
            action = response.actionIdentifier
            text = (response as? UNTextInputNotificationResponse)?.userText
            account = (info["account"] as? String).flatMap(UUID.init)
            url = (info["url"] as? String).flatMap(URL.init)
            // a push nobody has read on its way says only that there is something
            door = (info["door"] as? String).flatMap(URL.init) ?? (info["account"] == nil && Pushed(info) != nil ? Door.section(.inbox, account: nil).url : nil)
            todo = info["todo"] as? Int
            project = info["project"] as? String
            pipeline = info["pipeline"] as? Int
        }
    }

    public func answered(_ answer: Answer, _ work: Workspace) async {
        if answer.action == UNNotificationDefaultActionIdentifier {
            work.door = answer.door.flatMap(Door.init) ?? answer.url.map { .page($0, account: answer.account) }
            return
        }
        guard let account = work.book.accounts.first(where: { $0.id == answer.account }), let gitlab = work.gitlab(for: account) else { return }
        do {
            switch answer.action {
            case "done": if let todo = answer.todo { try await gitlab.run(Calls.done(todo: todo)) }
            case "reply":
                guard let text = answer.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty, let place = answer.url.flatMap({ Place(url: $0, on: account.instance) }) else { return }
                switch place {
                case let .mergeRequest(p, n), let .mergeRequestPart(p, n, _): _ = try await gitlab.get(Calls.comment(.mergeRequest(p, n), text))
                case let .issue(p, n): _ = try await gitlab.get(Calls.comment(.issue(p, n), text))
                default: throw Failure.notFound
                }
                // who has answered has dealt with it
                if let todo = answer.todo { _ = try? await gitlab.run(Calls.done(todo: todo)) }
            case "retry":
                guard let project = answer.project, let pipeline = answer.pipeline else { return }
                try await gitlab.run(Calls.retry(ProjectID(path: project), pipeline: pipeline))
            default: return
            }
            change { $0.waiting[account.id] = answer.todo == nil ? $0.waiting[account.id] : max(0, ($0.waiting[account.id] ?? 1) - 1) }
            work.session?.changes += 1
        } catch {
            let content = UNMutableNotificationContent()
            content.title = T.newsFailed
            content.body = [(error as? Failure ?? .offline).words, answer.text ?? ""].filter { !$0.isEmpty }.joined(separator: "\n")
            content.userInfo = ["account": account.id.uuidString, "url": answer.url?.absoluteString ?? ""]
            try? await center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
        }
        await badge(work)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: following a pipeline

    public func follows(_ pipeline: Int, _ account: UUID) -> Followed? { memory.followed.first { $0.pipeline == pipeline && $0.account == account } }

    /// The person asked to be told when it is over.
    public func follow(_ run: Run, _ account: Account, _ work: Workspace) async {
        guard run.flow.going, follows(run.flow.pipeline.id, account.id) == nil else { return }
        _ = await ask()
        let item = Followed(account: account.id, run: run)
        change { $0.followed.append(item) }
        if work.preferences.following == .own || !submit(item, work) { card(item, run.flow, work); watch(item, work) }
        plan(work)
    }

    public func unfollow(_ run: Followed) {
        watches.removeValue(forKey: run.id)?.cancel()
        change { $0.followed.removeAll { $0.id == run.id } }
        let id = run.pipeline, account = run.account
        Task { for a in Activity<RunActivity>.activities where a.attributes.pipeline == id && a.attributes.account == account { await a.end(nil, dismissalPolicy: .immediate) } }
    }

    /// After a launch: those that were followed before it are followed on.
    public func resume(_ work: Workspace) {
        for run in memory.followed where watches[run.id] == nil { watch(run, work) }
    }

    private func address(_ run: Followed, _ work: Workspace) -> URL? {
        work.book.accounts.first { $0.id == run.account }.map { $0.instance.page(ProjectID(path: run.project), "-/pipelines/\(run.pipeline)") }
    }

    /// The card of our own. Refused when the person has turned Live Activities off: the notification still comes.
    private func card(_ run: Followed, _ flow: GitLabAPI.Flow, _ work: Workspace) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, let address = address(run, work) else { return }
        _ = try? Activity.request(attributes: RunActivity(run, address: Door.page(address, account: run.account).url, hidden: work.preferences.hides), content: content(flow, run))
    }

    private func content(_ flow: GitLabAPI.Flow, _ run: Followed) -> ActivityContent<RunActivity.ContentState> {
        ActivityContent(state: .init(flow, typical: run.typical), staleDate: flow.going ? Date(timeIntervalSinceNow: 4 * 60) : nil, relevanceScore: 100)
    }

    /// Asks again and again while the app may run; put to sleep with it, and goes on when it wakes.
    private func watch(_ run: Followed, _ work: Workspace, _ step: (@MainActor (GitLabAPI.Flow) -> Void)? = nil) {
        watches[run.id]?.cancel()
        watches[run.id] = Task { [weak self] in
            var tries = 0
            while !Task.isCancelled, let self, self.memory.followed.contains(where: { $0.id == run.id }) {
                if await self.check(run, work, step) { tries = 0 } else { tries += 1 }
                try? await Task.sleep(for: .seconds(min(60, 6 + 6 * tries)))
            }
        }
    }

    /// One look at a followed pipeline. False when the server didn't answer.
    @discardableResult
    private func check(_ run: Followed, _ work: Workspace, _ step: (@MainActor (GitLabAPI.Flow) -> Void)? = nil) async -> Bool {
        guard let account = work.book.accounts.first(where: { $0.id == run.account }), let gitlab = work.gitlab(for: account) else { return false }
        let flow: GitLabAPI.Flow
        do { flow = try await gitlab.flow(run.project, pipeline: run.pipeline) } catch Failure.notFound { unfollow(run); return true } catch { return false }
        // it may have been let go while the server thought
        guard memory.followed.contains(where: { $0.id == run.id }) else { return true }
        step?(flow)
        let content = content(flow, run), over = !flow.going
        for a in Activity<RunActivity>.activities where a.attributes.pipeline == run.pipeline && a.attributes.account == run.account {
            if over { await a.end(content, dismissalPolicy: .after(Date(timeIntervalSinceNow: 20 * 60))) } else { await a.update(content) }
        }
        guard over else { return true }
        var ended = run
        ended.status = flow.pipeline.status
        change { $0.followed.removeAll { $0.id == run.id }; $0.told(run) }
        watches.removeValue(forKey: run.id)
        await show(News(ended, address: address(run, work)?.absoluteString ?? "", length: flow.pipeline.duration.map(Ago.length), hidden: work.preferences.hides), run: ended, quiet: work.preferences.quiet.hushes(.followed))
        work.session?.changes += 1
        WidgetCenter.shared.reloadAllTimelines()
        return true
    }

    /// The button on the lock screen.
    public func refresh(_ pipeline: Int, _ work: Workspace) async { for run in memory.followed where run.pipeline == pipeline { await check(run, work) } }

    // MARK: the system's own card

    /// A task the system lets run on after the app is left, with its progress on the lock screen and in the Island. False
    /// when it won't have it now: then there is our own card.
    private func submit(_ run: Followed, _ work: Workspace) -> Bool {
        let known = Bundle.main.object(forInfoDictionaryKey: "BGTaskSchedulerPermittedIdentifiers") as? [String] ?? []
        guard let mine = known.first(where: { $0.hasSuffix(".follow.*") }) else { return false }
        let id = String(mine.dropLast()) + String(run.pipeline)
        if !registered.contains(id) {
            // a second handler under one name ends the app
            guard BGTaskScheduler.shared.register(forTaskWithIdentifier: id, using: .main, launchHandler: { [weak self, weak work] task in
                MainActor.assumeIsolated {
                    guard let self, let work, let task = task as? BGContinuedProcessingTask, let run = self.memory.followed.first(where: { id.hasSuffix(".\($0.pipeline)") }) else { return task.setTaskCompleted(success: false) }
                    self.carry(task, run, work)
                }
            }) else { return false }
            registered.insert(id)
        }
        let hidden = work.preferences.hides
        let request = BGContinuedProcessingTaskRequest(identifier: id, title: hidden ? "Ponpoko" : [run.name, run.ref.map(Ref.short)].compactMap(\.self).joined(separator: " · "), subtitle: Status(run.status).word)
        request.strategy = .fail
        return (try? BGTaskScheduler.shared.submit(request)) != nil
    }

    private func carry(_ task: BGContinuedProcessingTask, _ run: Followed, _ work: Workspace) {
        let units = 1_000_000.0, title = task.title
        task.progress.totalUnitCount = Int64(units)
        var last: GitLabAPI.Flow?
        // the system ends a task that stands still, and a pipeline's long job does: time itself is progress here
        let clock = Task {
            while !Task.isCancelled {
                if let flow = last { task.progress.completedUnitCount = max(task.progress.completedUnitCount, Int64(flow.share(typical: run.typical ?? 900) * units)) }
                try? await Task.sleep(for: .seconds(2))
            }
        }
        let end: @MainActor @Sendable (Bool) -> Void = { success in
            guard !clock.isCancelled else { return }
            clock.cancel()
            task.setTaskCompleted(success: success)
        }
        // on whichever thread the system likes
        task.expirationHandler = { @Sendable [weak self] in
            Task { @MainActor in
                end(false)
                // it stays followed: the next look in the background tells how it ended
                self?.plan(work)
            }
        }
        watch(run, work) { flow in
            last = flow
            guard flow.going else { task.progress.completedUnitCount = Int64(units); task.updateTitle(title, subtitle: Status(flow.pipeline.status).word); end(true); return }
            task.updateTitle(title, subtitle: flow.current.map { T.followStage(all: String(flow.counted.count), done: String(flow.finished), stage: $0.name) } ?? Status(flow.pipeline.status).word)
        }
    }
}
