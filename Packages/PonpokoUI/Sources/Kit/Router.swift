import Design
import GitLabAPI
import Observation
import Rounds
import SwiftUI
import Texts
import Vault

/// Somewhere a way can lead.
public enum Stop: Hashable { case place(Place), section(Preferences.Place), question(Question), filter(Sieve) }

/// A page of the settings. They are opened by value: a link that holds its own view breaks the way when a page under it
/// opens a person or a project.
public enum SettingsPage: Hashable {
    case account, appearance, home, filters, questions, tabs, swipes, code, behaviour, language, thoughts, notices, outside, storage, news, about, licences, licence(String)
}

/// The way through one tab. Features know places, never each other's screens.
@Observable
public final class Router {
    public var path = NavigationPath()
    /// On a wide screen: what stands beside the list. The path goes on from it.
    public fileprivate(set) var chosen: Stop?
    /// The page a person looks at; nil on the section itself.
    public internal(set) var here: Place?
    /// A list that has its pages beside it: all it opens goes there.
    @ObservationIgnored public let beside: Router?
    fileprivate var isWide = false
    /// Where the path began, as long as it is known.
    @ObservationIgnored fileprivate var first: Stop?
    public init(beside: Router? = nil) { self.beside = beside }

    /// Places that grow out of the card they were opened from, instead of sliding in.
    @ObservationIgnored fileprivate var zoomed: Set<Place> = []
    public func zoom(to place: Place) { if beside == nil, !isWide { zoomed.insert(place) }; open(place) }
    public func open(_ place: Place) { go(.place(place)) }
    public func open(_ section: Preferences.Place) { go(.section(section)) }
    public func open(_ question: Question) { go(.question(question)) }
    public func open(_ sieve: Sieve) { go(.filter(sieve)) }

    private func go(_ stop: Stop) {
        if let beside { beside.path = NavigationPath(); beside.chosen = stop } else if isWide, chosen == nil { chosen = stop } else { if path.isEmpty { first = stop }; push(stop) }
    }
    fileprivate func push(_ stop: Stop) { switch stop { case let .place(p): path.append(p); case let .section(s): path.append(s); case let .question(q): path.append(q); case let .filter(f): path.append(f) } }

    /// One screen back, or away from what was chosen.
    public func back() { if !path.isEmpty { path.removeLast() } else { chosen = nil } }
    /// Back to where the way begins: what stood on it is gone.
    public func home() { path = NavigationPath(); chosen = nil }

    /// Links to the same GitLab lead to the app's own screens.
    fileprivate func links(_ session: Session) -> OpenURLAction {
        OpenURLAction { url in
            guard let place = Place(url: url, on: session.instance) else { return .systemAction(prefersInApp: Workspace.shared.preferences.staysInside) }
            self.open(place)
            return .handled
        }
    }

    /// The window has become wide or narrow: what is open stays open.
    fileprivate func turn(wide: Bool) {
        guard wide != isWide else { return }
        isWide = wide
        if wide, chosen == nil, path.count == 1, let stop = first { path = NavigationPath(); chosen = stop }
        if !wide, let stop = chosen { chosen = nil; if path.isEmpty { first = stop; push(stop) } }
    }
}

/// Moves between the app's sections, wherever they stand: a tab, the sidebar, or a screen over the current one.
public struct Sections {
    var show: (Preferences.Place) -> Void
    public init(_ show: @escaping (Preferences.Place) -> Void) { self.show = show }
    public func callAsFunction(_ place: Preferences.Place) { show(place) }
}

/// Who draws a place: only the app knows every feature.
public struct Destinations {
    var place: (Place) -> AnyView
    var section: (Preferences.Place) -> AnyView
    var question: (Question) -> AnyView
    var filter: (Sieve) -> AnyView
    var settings: (SettingsPage) -> AnyView
    public init(place: @escaping (Place) -> AnyView, section: @escaping (Preferences.Place) -> AnyView, question: @escaping (Question) -> AnyView, filter: @escaping (Sieve) -> AnyView, settings: @escaping (SettingsPage) -> AnyView) { self.place = place; self.section = section; self.question = question; self.filter = filter; self.settings = settings }
}

public extension EnvironmentValues {
    @Entry var destinations: Destinations?
    @Entry var sections: Sections?
    /// A section opened over another one, with a way back: a large title would stand under the bar, not in it.
    @Entry var pushed = false
    /// Where cards that places grow out of say who they are.
    @Entry var zoom: SwiftUI.Namespace.ID?
}

/// A tab's own way, with links inside texts leading to the app's screens. A list may have its pages beside it, where the
/// window is wide enough for both.
public struct Way<Root: View>: View {
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.dynamicTypeSize) private var type
    @Bindable var router: Router
    /// The sign of the list, when it is one whose rows are pages.
    var list: Icon?
    /// How wide the window is, in steps that matter: with very large letters both need more.
    @State private var room = 1000
    private var fits: Bool { room >= (type.isAccessibilitySize ? 1000 : 700) }
    var root: Root

    public init(_ router: Router, list: Icon? = nil, @ViewBuilder root: () -> Root) { self.router = router; self.list = list; self.root = root() }

    public var body: some View {
        // two plain columns: the system's split view puts the list on a card of its own, under an empty strip as tall as the tab bar
        ZStack {
            if let list, width == .regular, fits {
                HStack(spacing: 0) {
                    Column(router) { root }.frame(width: type.isAccessibilitySize ? 460 : 360)
                    Divider().ignoresSafeArea()
                    Steps(router) { Beside(router: router, list: list) }
                }
                .onAppear { router.turn(wide: true) }
            } else { Steps(router) { root }.onAppear { router.turn(wide: false) } }
        }
        .onGeometryChange(for: Int.self) { $0.size.width >= 1000 ? 1000 : $0.size.width >= 700 ? 700 : 0 } action: { room = $0 }
    }
}

/// A list with its pages beside it: nothing ever stands over it.
private struct Column<Root: View>: View {
    @Environment(Session.self) private var session
    @State private var own: Router
    var root: Root
    init(_ router: Router, @ViewBuilder root: () -> Root) { _own = State(initialValue: Router(beside: router)); self.root = root() }

    var body: some View {
        // a plain link of the system's finds its way to the neighbour too
        NavigationStack(path: Binding<[Place]> { [] } set: { if let place = $0.last { own.open(place) } }) { root.navigationDestination(for: Place.self) { _ in Color.clear } }
            .environment(own)
            .environment(\.openURL, own.links(session))
    }
}

/// The screens one after another.
private struct Steps<Root: View>: View {
    @Environment(Session.self) private var session
    @Environment(\.destinations) private var destinations
    @Bindable var router: Router
    @SwiftUI.Namespace private var zoom
    var root: Root
    init(_ router: Router, @ViewBuilder root: () -> Root) { self.router = router; self.root = root() }

    var body: some View {
        NavigationStack(path: $router.path) {
            root.onAppear { if router.chosen == nil { router.here = nil } }
                .navigationDestination(for: Place.self) { place in
                    let page = destinations?.place(place).modifier(Standing(router: router, place: place))
                    if router.zoomed.contains(place) { page.navigationTransition(.zoom(sourceID: place, in: zoom)) } else { page }
                }
                .navigationDestination(for: Preferences.Place.self) { destinations?.section($0).environment(\.pushed, true) }
                .navigationDestination(for: Question.self) { destinations?.question($0) }
                .navigationDestination(for: Sieve.self) { destinations?.filter($0).environment(\.pushed, true) }
                // not by the settings themselves: a way that begins on one of their pages would look for it before they are drawn
                .navigationDestination(for: SettingsPage.self) { destinations?.settings($0) }
        }
        .onChange(of: router.path.isEmpty) { if router.path.isEmpty { router.first = nil } }
        .environment(router)
        .environment(\.zoom, zoom)
        .environment(\.openURL, router.links(session))
    }
}

/// What was chosen in the list, or a word about choosing.
private struct Beside: View {
    @Environment(\.destinations) private var destinations
    var router: Router
    var list: Icon
    var body: some View {
        ZStack {
            switch router.chosen {
            case let .place(p): destinations?.place(p).modifier(Standing(router: router, place: p))
            case let .section(s): destinations?.section(s).environment(\.pushed, true)
            case let .question(q): destinations?.question(q)
            case let .filter(f): destinations?.filter(f).environment(\.pushed, true)
            case nil: Blank(list, T.commonChoose).frame(maxWidth: .infinity, maxHeight: .infinity).background { Backdrop() }
            }
        }
        .id(router.chosen)
    }
}

/// A row that leads somewhere, with what everybody wants from a link on a long press.
public struct PlaceLink<Label: View>: View {
    @Environment(Router.self) private var router
    @Environment(\.picking) private var picking
    var place: Place
    var web: URL?
    var label: Label
    public init(_ place: Place, web: URL? = nil, @ViewBuilder label: () -> Label) { self.place = place; self.web = web; self.label = label() }

    public var body: some View {
        if picking { label.frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) } else if let beside = router.beside {
            let on = beside.chosen == .place(place)
            Button { router.open(place) } label: { label.frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) }
                .buttonStyle(.plain)
                .listRowBackground(on ? AnyView(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.accent.opacity(0.15)).padding(.horizontal, 8)) : nil)
                .accessibilityAddTraits(on ? .isSelected : [])
                .contextMenu { if let web { WebActions(web) } }
                .modifier(Portable(url: web))
        } else {
            NavigationLink(value: place) { label }
                .contextMenu { if let web { WebActions(web) } }
                .modifier(Portable(url: web))
        }
    }
}

/// A card that its place grows out of.
public struct ZoomLink<Label: View>: View {
    @Environment(Router.self) private var router
    @Environment(\.zoom) private var zoom
    var place: Place
    var web: URL?
    var label: Label
    public init(_ place: Place, web: URL? = nil, @ViewBuilder label: () -> Label) { self.place = place; self.web = web; self.label = label() }

    public var body: some View {
        let button = Button { router.zoom(to: place) } label: { label }.buttonStyle(Pressed()).hoverEffect(.lift).contextMenu { if let web { WebActions(web) } }.modifier(Portable(url: web))
        if let zoom { button.matchedTransitionSource(id: place, in: zoom) } else { button }
    }
}

/// On an iPad a link is dragged: into a letter or a note as an address, to the edge of the screen as a window of its own.
private struct Portable: ViewModifier {
    @Environment(\.supportsMultipleWindows) private var windows
    var url: URL?
    func body(content: Content) -> some View {
        if windows, let url, url.scheme?.hasPrefix("http") == true {
            content.onDrag {
                let item = NSItemProvider(object: url as NSURL), page = NSUserActivity(activityType: Door.activity)
                page.webpageURL = url
                // a field that takes only words gets the address as words
                item.registerObject(url.absoluteString as NSString, visibility: .all)
                item.registerObject(page, visibility: .ownProcess)
                return item
            }
        } else { content }
    }
}

/// Gives a little under a finger.
public struct Pressed: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View { configuration.label.scaleEffect(configuration.isPressed ? 0.97 : 1).animation(.snappy(duration: 0.2), value: configuration.isPressed) }
}

/// Copy, share, open in the browser.
public struct WebActions: View {
    @Environment(\.openURL) private var openURL
    var url: URL
    public init(_ url: URL) { self.url = url }
    @Environment(\.supportsMultipleWindows) private var windows
    @Environment(\.openWindow) private var openWindow
    @Environment(Session.self) private var session: Session?

    public var body: some View {
        if windows, let session, Place(url: url, on: session.instance) != nil { Button { openWindow(id: Door.window, value: Door.page(url, account: session.id).url) } label: { Label(T.menuPageWindow, .window) } }
        Button { UIPasteboard.general.url = url; Haptics.tap() } label: { Label(T.commonCopyLink, .link) }
        ShareLink(item: url) { Label(T.commonShare, .share) }
        // past the app's own handling of links, or it would open the same screen again
        Button { UIApplication.shared.open(url) } label: { Label(T.commonBrowser, .externalLink) }
    }
}
