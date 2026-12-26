import CoreSpotlight
import Design
import GitLabAPI
import Kit
import Rounds
import SwiftUI
import Texts
import Vault
import Welcome

@main
struct PonpokoApp: App {
    @State private var work: Workspace
    @State private var invitation: Invitation?
    @UIApplicationDelegateAdaptor private var delegate: Delegate
    @Environment(\.scenePhase) private var phase

    init() {
        Typeface.register()
        Launch.prepare()
        Here.settle(.shared)
        _work = State(initialValue: .shared)
        #if DEBUG
        _invitation = State(initialValue: Launch.value("-add").flatMap(URL.init).flatMap(Invitation.init))
        #endif
    }

    var body: some Scene {
        WindowGroup {
            Root()
                .environment(work)
                .preferredColorScheme(work.preferences.look == .system ? nil : work.preferences.look == .dark ? .dark : .light)
                .environment(\.locale, T.locale)
                .tint(Theme.accent)
                .background { WindowTint(color: Theme.accent) }
                .onOpenURL(perform: open)
                .onContinueUserActivity(CSSearchableItemActionType) { if let id = $0.userInfo?[CSSearchableItemActivityIdentifier] as? String, let url = URL(string: id) { open(url) } }
                .sheet(item: $invitation) { i in
                    NavigationStack { SignInScreen(i) { invitation = nil }.toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } } }.environment(work)
                }
        }
        .onChange(of: phase) { if phase == .background { let work = work; Task { await work.leaveBehind() } } }
        .backgroundTask(.appRefresh(Courier.look)) { @MainActor in
            let work = Workspace.shared
            // asked for again first: a look that is cut short must not be the last
            work.courier.plan(work)
            await work.courier.round(work)
        }
    }

    /// `ponpoko://add?url=…` brings an instance; the rest are doors into the app.
    private func open(_ url: URL) {
        if let i = Invitation(url) { invitation = i } else if let door = Door(url) { work.door = door }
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
