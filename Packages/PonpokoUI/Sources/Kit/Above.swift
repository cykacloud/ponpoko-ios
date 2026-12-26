import SwiftUI
import UIKit

/// Something over everything in the scene, sheets and alerts too: an overlay of the root stays under them.
public struct Above<Content: View>: UIViewRepresentable {
    private var level: CGFloat
    private var shown: Bool
    private var touches: Bool
    private var content: Content

    /// `touches` is for what a person has to answer; without it fingers go through to the app.
    public init(_ level: CGFloat, shown: Bool = true, touches: Bool = false, @ViewBuilder content: () -> Content) {
        self.level = level
        self.shown = shown
        self.touches = touches
        self.content = content()
    }

    public func makeUIView(context: Context) -> Anchor {
        let view = Anchor()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        return view
    }

    public func updateUIView(_ view: Anchor, context: Context) {
        view.host.rootView = AnyView(content.environment(\.self, context.environment))
        view.style = context.environment.colorScheme == .dark ? .dark : .light
        view.level = UIWindow.Level(level)
        view.touches = touches
        view.shown = shown
        view.arrange()
    }

    public static func dismantleUIView(_ view: Anchor, coordinator: ()) { view.shown = false; view.arrange() }

    /// Stands in the app's own window to learn which scene that is.
    public final class Anchor: UIView {
        let host = UIHostingController(rootView: AnyView(EmptyView()))
        var style = UIUserInterfaceStyle.unspecified
        var level = UIWindow.Level.normal
        var shown = false
        var touches = false
        private var over: UIWindow?

        public override func didMoveToWindow() { super.didMoveToWindow(); arrange() }

        func arrange() {
            guard shown, let scene = window?.windowScene else { over?.isHidden = true; return }
            if over?.windowScene !== scene {
                over?.isHidden = true
                host.view.backgroundColor = .clear
                let made = UIWindow(windowScene: scene)
                made.rootViewController = host
                over = made
            }
            over?.windowLevel = level
            over?.overrideUserInterfaceStyle = style
            over?.isUserInteractionEnabled = touches
            over?.accessibilityViewIsModal = touches
            over?.isHidden = false
        }
    }
}
