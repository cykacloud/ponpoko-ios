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
    public func open(_ section: Preferences.Place) { path.append(section) }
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
    public init(place: @escaping (Place) -> AnyView, section: @escaping (Preferences.Place) -> AnyView) { self.place = place; self.section = section }
}

public extension EnvironmentValues {
    @Entry var destinations: Destinations?
    @Entry var sections: Sections?
}

/// A tab's own way, with links inside texts leading to the app's screens.
public struct Way<Root: View>: View {
    @Environment(Session.self) private var session
    @Environment(\.destinations) private var destinations
    @Bindable var router: Router
    var root: Root

    public init(_ router: Router, @ViewBuilder root: () -> Root) { self.router = router; self.root = root() }

    public var body: some View {
        NavigationStack(path: $router.path) {
            root
                .navigationDestination(for: Place.self) { destinations?.place($0) }
                .navigationDestination(for: Preferences.Place.self) { destinations?.section($0) }
        }
        .environment(router)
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

/// Copy, share, open in the browser.
public struct WebActions: View {
    @Environment(\.openURL) private var openURL
    var url: URL
    public init(_ url: URL) { self.url = url }

    public var body: some View {
        Button { UIPasteboard.general.url = url; Haptics.tap() } label: { MenuLabel(T.commonCopyLink, .link) }
        ShareLink(item: url) { MenuLabel(T.commonShare, .share) }
        // past the app's own handling of links, or it would open the same screen again
        Button { UIApplication.shared.open(url) } label: { MenuLabel(T.commonBrowser, .externalLink) }
    }
}
