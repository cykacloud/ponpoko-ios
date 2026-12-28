import Design
import Kit
import LocalAuthentication
import SwiftUI
import Texts

/// Face ID over everything, and a curtain while the app is in the switcher.
struct Lock: View {
    @Environment(Workspace.self) private var work
    @Environment(\.scenePhase) private var phase
    private let latch = Latch.shared

    private var shut: Bool { work.preferences.locked && (!latch.open || phase == .background || phase == .inactive && !latch.asking) }

    var body: some View {
        // in a window of its own: a sheet left open would stay over anything drawn here
        Above(UIWindow.Level.alert.rawValue + 1, shown: shut, touches: true) {
            ZStack {
                Color(uiColor: .systemBackground).ignoresSafeArea()
                VStack(spacing: 24) {
                    Sign(size: 96)
                    if !latch.open, phase == .active, !latch.asking { Button { Task { await ask() } } label: { Label(T.lockOpen, .faceid) }.buttonStyle(.glassProminent).controlSize(.large).tint(Theme.accent) }
                }
            }
        }
        .onChange(of: phase, initial: true) {
            guard work.preferences.locked else { latch.open = true; return }
            guard phase == .active else { return }
            latch.back()
            if !latch.open, !latch.asking { Task { await ask() } }
        }
        .onChange(of: work.preferences.locked) { latch.open = true }
    }

    private func ask() async {
        latch.asking = true
        defer { latch.asking = false }
        if (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: T.lockReason)) == true { latch.open = true }
    }
}

/// One for all the windows: a face shown to one of them opens the rest.
@Observable final class Latch {
    static let shared = Latch()
    var open = false
    var asking = false
    @ObservationIgnored private var left: Date?

    /// The whole app has come or gone, with every window it has.
    func turned(_ phase: ScenePhase) { if phase == .background { left = left ?? .now } else if phase == .active { back() } }

    /// A glance at another app doesn't lock.
    func back() {
        if let left, left.timeIntervalSinceNow < -60 { open = false; UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
        left = nil
    }
}
