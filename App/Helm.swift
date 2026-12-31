import Design
import Foundation
import GitLabAPI
import Kit
import Observation
import Rounds
import Settings
import SwiftUI
import Texts
import Vault

/// What one window shows, and everything it can be told: by a finger, by the menus, by the palette, by a link.
@Observable
final class Helm {
    enum Tab: Hashable { case spot(Preferences.Spot), search }
    /// A section in a sheet of its own.
    struct Over: Identifiable {
        let id = UUID()
        let place: Preferences.Place
        let router = Router()
        /// `page` is one of the settings', to stand on at once.
        init(_ place: Preferences.Place, page: SettingsPage? = nil) { self.place = place; if let page { router.path.append(page) } }
    }

    let session: Session
    let work: Workspace
    var tab: Tab
    var over: Over?
    var showsChanges = false
    var writesIssue = false
    /// The palette is open.
    var seeks = false
    var isWide = UIDevice.current.userInterfaceIdiom == .pad
    @ObservationIgnored private var routers: [Tab: Router] = [:]
    /// Where the system has windows.
    @ObservationIgnored var newWindow: (() -> Void)?
    @ObservationIgnored var openWindow: ((Door) -> Void)?

    init(_ session: Session, _ work: Workspace) {
        self.session = session
        self.work = work
        tab = .search
        let first = work.preferences.start
        tab = .spot(tabs.contains(.place(first)) ? .place(first) : tabs[0])
    }

    /// A phone has room for the chosen four; the sidebar of an iPad shows everything.
    var tabs: [Preferences.Spot] {
        // a tab chosen on one server may be of no use on another
        let offers = session.offers.map(Preferences.Spot.place) + session.sieves.map { .filter($0.id) }, chosen = work.preferences.tabs.filter(offers.contains)
        if isWide { return chosen + offers.filter { !chosen.contains($0) } }
        // all that was chosen is of another account: the usual ones
        return chosen.isEmpty ? Preferences().tabs.filter(offers.contains) : chosen
    }
    var places: [Preferences.Place] { tabs.compactMap(\.place) }
    func sieve(_ spot: Preferences.Spot) -> Sieve? { if case let .filter(id) = spot { session.sieves.first { $0.id == id } } else { nil } }
    func title(_ spot: Preferences.Spot) -> String { spot.place?.title ?? sieve(spot)?.name ?? "" }
    func settle() { if case let .spot(spot) = tab, !tabs.contains(spot) { tab = .spot(tabs[0]) } }

    func router(_ tab: Tab) -> Router {
        if let router = routers[tab] { return router }
        let router = Router()
        routers[tab] = router
        return router
    }
    var router: Router { router(tab) }

    func show(_ place: Preferences.Place) {
        // the person and the settings come over whatever is open, as an account does in the App Store
        if places.contains(place) { tab = .spot(.place(place)) } else if place == .settings || place == .profile { over = Over(place) } else { router.open(place) }
    }

    func show(_ sieve: Sieve) { if tabs.contains(.filter(sieve.id)) { tab = .spot(.filter(sieve.id)) } else { router.open(sieve) } }

    /// The open page in the web.
    var page: URL? { router.here?.address(on: session.instance) }
    var canGoBack: Bool { !router.path.isEmpty || router.chosen != nil }

    func refresh() { session.changes += 1; Task { await work.count(); await work.refresh() } }

    /// False when the door is of another account: its screens come in place of these.
    func enter(_ door: Door) -> Bool {
        func mine(_ account: UUID?) -> Bool {
            guard let other = work.book.accounts.first(where: { $0.id == account }), other.id != session.id else { return true }
            work.open(other)
            return false
        }
        switch door {
        case let .page(url, account):
            let owner = account ?? ([session.account] + work.book.accounts).first { Place(url: url, on: $0.instance) != nil }?.id
            guard mine(owner) else { return false }
            // what the app has no screen for opens where it does have one
            if let place = Place(url: url, on: session.instance) { router.open(place) } else if url.scheme?.hasPrefix("http") == true { UIApplication.shared.open(url) }
        case let .section(place, account): guard mine(account) else { return false }; show(place)
        case .search: tab = .search
        case .newIssue: writesIssue = true
        case let .question(id, account): guard mine(account) else { return false }; if let question = session.questions.first(where: { $0.id == id }) { router.open(question) }
        case let .filter(id, account): guard mine(account) else { return false }; if let sieve = session.sieves.first(where: { $0.id == id }) { show(sieve) } else { work.notice = Notice(T.filtersGone, .filter, .plain) }
        }
        over = nil
        return true
    }

    /// Everything that can be done from here, the most likely first.
    var commands: [Command] {
        let router = router, page = page, work = work
        var all: [Command] = []
        if session.canWrite { all.append(Command("new issue create", T.widgetsNew, .edit, .green, keys: "⌘N") { self.writesIssue = true }) }
        if session.desk.count > 0 { all.append(Command("commit changes", T.menuCommit, .gitCommit, .indigo) { self.showsChanges = true }) }
        if let page {
            all.append(Command("copy link address", T.commonCopyLink, .link, .blue, keys: "⇧⌘C") { UIPasteboard.general.url = page; work.notice = Notice(T.commonCopied, .check, .good) })
            all.append(Command("open in browser web safari", T.commonBrowser, .browser, .blue, keys: "⇧⌘O") { UIApplication.shared.open(page) })
            if let openWindow { all.append(Command("open in new window", T.menuPageWindow, .window, .gray, keys: "⌥⌘O") { openWindow(.page(page, account: self.session.id)) }) }
        }
        let tabs = tabs, places = places
        func keys(_ spot: Preferences.Spot) -> String? { tabs.firstIndex(of: spot).flatMap { $0 < 9 ? "⌘\($0 + 1)" : nil } }
        all += (places + session.offers.filter { !places.contains($0) }).map { p in Command("go \(p.rawValue)", p.title, p.icon, p.color, keys: keys(.place(p))) { self.show(p) } }
        all += session.sieves.map { f in Command("filter \(f.id)", f.name, .filter, .blue, keys: keys(.filter(f.id))) { self.show(f) } }
        all.append(Command("digest standup stand-up did", T.digestTitle, .stand, .green) { router.open(.digest) })
        all += session.questions.map { q in Command("question \(q.id)", q.name, .question, .cyan) { router.open(q) } }
        all.append(Command("refresh reload", T.menuRefresh, .refresh, .gray, keys: "⌘R") { self.refresh() })
        if let newWindow { all.append(Command("new window", T.menuWindow, .window, .gray, keys: "⇧⌘N", run: newWindow)) }
        for (look, title) in [(Preferences.Look.light, T.menuLight), (.dark, T.menuDark), (.system, T.menuSystem)] where work.preferences.look != look {
            all.append(Command("theme appearance \(look.rawValue)", title, .contrast, .gray) { work.preferences.look = look })
        }
        all += work.book.accounts.filter { $0.id != session.id }.map { a in Command("switch account \(a.user.username) \(a.instance.name)", T.menuSwitch(name: "@\(a.user.username) · \(a.instance.name)"), .users, .indigo) { work.open(a) } }
        all.append(Command("add account sign in", T.settingsAdd, .personPlus, .indigo) { work.addsAccount = true })
        all += SettingsPage.named.filter { $0 != .account && ($0 != .questions || session.server.has(.glql)) }.map { p in Command("settings \(p.id)", T.menuSettingsPage(page: p.title), p.icon, p.color) { self.over = Over(.settings, page: p) } }
        return all
    }
}

extension FocusedValues { @Entry var helm: Helm? }

/// The window used last. The system names the focused one only while something in it has the focus.
@Observable
final class Front {
    static let shared = Front()
    weak var helm: Helm?
}
