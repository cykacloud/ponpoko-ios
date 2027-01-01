import SwiftUI
import UIKit

/// A finger held on the search tab opens the palette of commands. SwiftUI's tabs know only a tap, so the system's own bar
/// is found under them; without it nothing happens, and the tab still opens.
struct SearchHold: UIViewRepresentable {
    var act: () -> Void

    final class Finder: UIView, UIGestureRecognizerDelegate {
        var act: () -> Void = {}
        private weak var bar: UITabBar?
        private lazy var hold = UILongPressGestureRecognizer(target: self, action: #selector(held))

        override func didMoveToWindow() { super.didMoveToWindow(); look() }
        func look() {
            // the bar comes after what stands on its pages
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(300))
                guard let self, let window, bar?.window == nil, let found = Self.bar(in: window) else { return }
                hold.minimumPressDuration = 0.45
                hold.delegate = self
                found.addGestureRecognizer(hold)
                bar = found
            }
        }
        private static func bar(in view: UIView) -> UITabBar? {
            if let bar = view as? UITabBar { return bar }
            for v in view.subviews { if let bar = bar(in: v) { return bar } }
            return nil
        }

        @objc private func held() {
            guard hold.state == .began else { return }
            // the finger is lifted over the tab, and that must not open it as well
            bar?.isUserInteractionEnabled = false
            Task { [weak bar] in try? await Task.sleep(for: .milliseconds(50)); bar?.isUserInteractionEnabled = true }
            act()
        }
        /// Search stands apart from the others, at the end of the bar.
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let bar else { return false }
            let x = touch.location(in: bar).x, edge = bar.bounds.height + 30
            return bar.effectiveUserInterfaceLayoutDirection == .rightToLeft ? x < edge : x > bar.bounds.width - edge
        }
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }

    func makeUIView(context: Context) -> Finder { let v = Finder(); v.isUserInteractionEnabled = false; return v }
    func updateUIView(_ v: Finder, context: Context) { v.act = act; v.look() }
}
