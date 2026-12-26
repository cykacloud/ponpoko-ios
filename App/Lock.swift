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

    var body: some View {
        ZStack {
            if work.preferences.locked, !open || phase == .background || phase == .inactive && !asking {
                Backdrop()
                VStack(spacing: 22) {
                    Sign(size: 92)
                    if !open, phase == .active, !asking { Button { Task { await ask() } } label: { Label(T.lockOpen, .fingerprint, size: 20) }.mainButton() }
                }
            }
        }
        .onChange(of: phase, initial: true) {
            guard work.preferences.locked else { open = true; return }
            switch phase {
            case .background: left = left ?? .now
            case .active:
                // a glance at another app doesn't lock
                if let left, left.timeIntervalSinceNow < -60 { open = false }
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
