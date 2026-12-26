import Design
import Kit
import LocalAuthentication
import SwiftUI
import Texts

/// Face ID over everything, and a curtain while the app is in the switcher.
struct Lock: View {
    @Environment(Workspace.self) private var work
    @Environment(\.scenePhase) private var phase
    @State private var open = false
    @State private var left: Date?
    @State private var asking = false

    private var shut: Bool { work.preferences.locked && (!open || phase == .background || phase == .inactive && !asking) }

    var body: some View {
        // in a window of its own: a sheet left open would stay over anything drawn here
        Above(UIWindow.Level.alert.rawValue + 1, shown: shut, touches: true) {
            ZStack {
                Color(uiColor: .systemBackground).ignoresSafeArea()
                VStack(spacing: 24) {
                    Sign(size: 96)
                    if !open, phase == .active, !asking { Button { Task { await ask() } } label: { Label(T.lockOpen, .faceid) }.buttonStyle(.glassProminent).controlSize(.large).tint(Theme.accent) }
                }
            }
        }
        .onChange(of: phase, initial: true) {
            guard work.preferences.locked else { open = true; return }
            switch phase {
            case .background: left = left ?? .now
            case .active:
                // a glance at another app doesn't lock
                if let left, left.timeIntervalSinceNow < -60 { open = false; UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
                left = nil
                if !open, !asking { Task { await ask() } }
            default: break
            }
        }
        .onChange(of: work.preferences.locked) { open = true }
    }

    private func ask() async {
        asking = true
        defer { asking = false }
        if (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: T.lockReason)) == true { open = true }
    }
}
