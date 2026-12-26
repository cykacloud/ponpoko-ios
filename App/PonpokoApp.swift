import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts
import Vault
import Welcome

@main
struct PonpokoApp: App {
    @State private var work: Workspace
    @State private var invitation: Invitation?
    @State private var opened: Place?

    init() {
        Typeface.register()
        Launch.prepare()
        _work = State(initialValue: Workspace())
        #if DEBUG
        _invitation = State(initialValue: Launch.value("-add").flatMap(URL.init).flatMap(Invitation.init))
        #endif
    }

    var body: some Scene {
        WindowGroup {
            Root(opened: $opened)
                .environment(work)
                .preferredColorScheme(work.preferences.look == .system ? nil : work.preferences.look == .dark ? .dark : .light)
                .environment(\.locale, T.locale)
                .tint(Theme.accent)
                .background { WindowTint(color: Theme.accent) }
                .onOpenURL(perform: open)
                .sheet(item: $invitation) { i in
                    NavigationStack { SignInScreen(i) { invitation = nil }.toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } } }.environment(work)
                }
        }
    }

    /// `ponpoko://add?url=…` brings an instance; `ponpoko://open?url=…` a page of GitLab.
    private func open(_ url: URL) {
        if let i = Invitation(url) { invitation = i; return }
        guard url.scheme == "ponpoko", url.host() == "open", let address = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "url" })?.value, let target = URL(string: address) else { return }
        for account in work.book.accounts {
            guard let place = Place(url: target, on: account.instance) else { continue }
            if work.session?.id != account.id { work.open(account) }
            opened = place
            return
        }
    }
}

/// The colour of what the system draws by itself: the confirming tick of a sheet, alerts, the marks of selected text.
private struct WindowTint: UIViewRepresentable {
    var color: Color
    final class Finder: UIView {
        var color = UIColor.systemIndigo { didSet { window?.tintColor = color } }
        override func didMoveToWindow() { window?.tintColor = color }
    }
    func makeUIView(context: Context) -> Finder { let v = Finder(); v.isUserInteractionEnabled = false; return v }
    func updateUIView(_ view: Finder, context: Context) { view.color = UIColor(color) }
}

extension Invitation: @retroactive Identifiable { public var id: String { instance.origin } }

/// Arguments for scripts/shots.sh: a screen to stand on, without a finger.
enum Launch {
    static let arguments = ProcessInfo.processInfo.arguments
    static func value(_ name: String) -> String? { arguments.firstIndex(of: name).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil } }

    static func prepare() {
        #if DEBUG
        if arguments.contains("-fresh") {
            try? FileManager.default.removeItem(at: .applicationSupportDirectory.appending(path: "Ponpoko"))
            Keychain().removeAll()
        }
        #endif
    }
}
