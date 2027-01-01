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
    private let speech: Speech
    @UIApplicationDelegateAdaptor private var delegate: Delegate
    @Environment(\.scenePhase) private var phase

    init() {
        Typeface.register()
        Launch.prepare()
        Tongues.here.settle()
        // not before the launch is prepared: it reads what is chosen
        speech = .shared
        Here.settle(.shared)
        _work = State(initialValue: .shared)
    }

    var body: some Scene {
        WindowGroup(id: Door.window, for: URL.self) { door in
            Root(door: door.wrappedValue.flatMap(Door.init))
                .environment(work)
                .preferredColorScheme(work.preferences.look == .system ? nil : work.preferences.look == .dark ? .dark : .light)
                .environment(\.locale, speech.locale)
                .tint(Theme.accent)
                .background { WindowTint(color: Theme.accent) }
        }
        .commands { Menus(work: work) }
        .onChange(of: phase) {
            Latch.shared.turned(phase)
            if phase == .active { Task { await Speech.shared.freshen() }; Task { [work] in await work.courier.readPermission(); await Push.shared.settle(work); await work.drawers.settle(work.book.accounts) } }
            if phase == .background { let work = work; work.settleFocus(); Task { await work.leaveBehind() } }
        }
        .backgroundTask(.appRefresh(Courier.look)) { @MainActor in
            let work = Workspace.shared
            // asked for again first: a look that is cut short must not be the last
            work.courier.plan(work)
            await work.courier.round(work)
            await work.drawers.settle(work.book.accounts)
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
    /// They are for the first screen only, and not for every account that is opened later.
    static var used = false
    static func value(_ name: String) -> String? { arguments.firstIndex(of: name).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil } }

    static func prepare() {
        #if DEBUG
        if arguments.contains("-fresh") {
            try? FileManager.default.removeItem(at: .applicationSupportDirectory.appending(path: "Ponpoko"))
            Keychain().removeAll()
            try? Tongues.here.choose(nil)
        }
        #endif
    }
}
