import Markup
import Rounds
import Texts
import UserNotifications
import Vault

/// A push of GitLab brings two numbers. Here they become a sentence: the to-do is asked of the server with the person's own
/// token, and said in the app's words. It has half a minute; what isn't known by then is shown without the details.
// the system calls it from one thread after another, never from two at once
@objc(NotifyService)
nonisolated final class NotifyService: UNNotificationServiceExtension, @unchecked Sendable {
    private var done: ((UNNotificationContent) -> Void)?
    private var content: UNMutableNotificationContent?
    private var work: Task<Void, Never>?

    override func didReceive(_ request: UNNotificationRequest, withContentHandler done: @escaping (UNNotificationContent) -> Void) {
        guard let content = request.content.mutableCopy() as? UNMutableNotificationContent, let pushed = Pushed(content.userInfo) else { return done(request.content) }
        Tongues.here.settle()
        (self.done, self.content) = (done, content)
        content.body = T.newsHidden
        work = Task { await self.read(pushed); self.finish() }
    }

    override func serviceExtensionTimeWillExpire() { work?.cancel(); finish() }

    private func read(_ pushed: Pushed) async {
        guard let content, let post = Outpost() else { return }
        // the number on the icon counts every server, and this one knows only of itself
        if post.book.accounts.count > 1 || !post.preferences.badge { content.badge = nil }
        guard let (account, todo) = await pushed.find(in: post.book.accounts, { post.gitlab($0) }), !Task.isCancelled else { return }
        News(todo, of: account.id, hidden: post.preferences.hides) { Prose.summary($0, most: 300) }.fill(content, todo)
        // the system lets nobody hold a push back: what the person didn't want to hear of comes without a sound
        if !post.preferences.news.contains(todo.kind) || post.preferences.quiet.hushes(todo.pass) { content.hush() }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [News.id(todo: todo.id, of: account.id)])
        Pushed.tell(todo.id, account.id, post.common)
    }

    private func finish() {
        guard let done, let content else { return }
        self.done = nil
        done(content)
    }
}
