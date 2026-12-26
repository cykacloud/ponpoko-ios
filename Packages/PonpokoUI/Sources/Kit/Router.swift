import Design
import GitLabAPI
import Observation
import SwiftUI
import Texts
import Vault

/// The way through one tab. Features know places, never each other's screens.
@Observable
public final class Router {
    public var path = NavigationPath()
    public init() {}

    public func open(_ place: Place) { path.append(place) }

    /// Places that grow out of the card they were opened from, instead of sliding in.
    @ObservationIgnored fileprivate var zoomed: Set<Place> = []
    public func zoom(to place: Place) { zoomed.insert(place); path.append(place) }
    public func open(_ section: Preferences.Place) { path.append(section) }
    public func open(_ question: Question) { path.append(question) }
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
    public init(place: @escaping (Place) -> AnyView, section: @escaping (Preferences.Place) -> AnyView, question: @escaping (Question) -> AnyView) { self.place = place; self.section = section; self.question = question }
}

public extension EnvironmentValues {
    @Entry var destinations: Destinations?
    @Entry var sections: Sections?
    /// A section opened over another one, with a way back: a large title would stand under the bar, not in it.
    @Entry var pushed = false
    /// Where cards that places grow out of say who they are.
    @Entry var zoom: SwiftUI.Namespace.ID?
}

/// A tab's own way, with links inside texts leading to the app's screens.
public struct Way<Root: View>: View {
    @Environment(Session.self) private var session
    @Environment(\.destinations) private var destinations
    @Bindable var router: Router
    @SwiftUI.Namespace private var zoom
    var root: Root

    public init(_ router: Router, @ViewBuilder root: () -> Root) { self.router = router; self.root = root() }

    public var body: some View {
        NavigationStack(path: $router.path) {
            root
                .navigationDestination(for: Place.self) { place in
                    if router.zoomed.contains(place) { destinations?.place(place).navigationTransition(.zoom(sourceID: place, in: zoom)) } else { destinations?.place(place) }
                }
                .navigationDestination(for: Preferences.Place.self) { destinations?.section($0).environment(\.pushed, true) }
                .navigationDestination(for: Question.self) { destinations?.question($0) }
        }
        .environment(router)
        .environment(\.zoom, zoom)
        .environment(\.openURL, OpenURLAction { url in
            guard let place = Place(url: url, on: session.instance) else { return .systemAction }
            router.open(place)
            return .handled
        })
    }
}

/// A row that leads somewhere, with what everybody wants from a link on a long press.
public struct PlaceLink<Label: View>: View {
    var place: Place
    var web: URL?
    var label: Label
    public init(_ place: Place, web: URL? = nil, @ViewBuilder label: () -> Label) { self.place = place; self.web = web; self.label = label() }

    public var body: some View {
        NavigationLink(value: place) { label }
            .contextMenu { if let web { WebActions(web) } }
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
        let button = Button { router.zoom(to: place) } label: { label }.buttonStyle(Pressed()).contextMenu { if let web { WebActions(web) } }
        if let zoom { button.matchedTransitionSource(id: place, in: zoom) } else { button }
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

    public var body: some View {
        Button { UIPasteboard.general.url = url; Haptics.tap() } label: { Label(T.commonCopyLink, .link) }
        ShareLink(item: url) { Label(T.commonShare, .share) }
        // past the app's own handling of links, or it would open the same screen again
        Button { UIApplication.shared.open(url) } label: { Label(T.commonBrowser, .externalLink) }
    }
}
