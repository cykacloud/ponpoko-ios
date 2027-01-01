import Design
import Markup
import SwiftUI
import Texts
import UIKit

/// Where the headings of a text stand, so that its contents and its own links lead to them. The text is a part of many
/// screens that scroll in their own ways, so the view around that scrolls is found from the heading itself.
public final class Spots {
    fileprivate final class Mark { weak var view: UIView?; init(_ view: UIView) { self.view = view } }
    fileprivate var marks: [String: Mark] = [:]
    public init() {}

    @discardableResult
    public func go(to anchor: String) -> Bool {
        let bare = Prose.anchor(anchor.removingPercentEncoding ?? anchor)
        guard let view = (marks[anchor] ?? marks[bare] ?? marks[String(bare.trimmingPrefix("user-content-"))])?.view else { return false }
        var up = view.superview
        while let v = up, !(v is UIScrollView && (v as! UIScrollView).contentSize.height > v.bounds.height) { up = v.superview }
        guard let scroll = up as? UIScrollView else { return false }
        let inset = scroll.adjustedContentInset, top = view.convert(view.bounds, to: scroll).minY - inset.top - 10
        let most = scroll.contentSize.height + inset.bottom - scroll.bounds.height
        scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: max(-inset.top, min(top, most))), animated: !UIAccessibility.isReduceMotionEnabled)
        return true
    }
}

/// Lies under a heading and is seen by nobody.
struct Spot: UIViewRepresentable {
    var anchor: String
    var spots: Spots
    func makeUIView(context: Context) -> UIView { let v = UIView(); v.isUserInteractionEnabled = false; v.isAccessibilityElement = false; return v }
    func updateUIView(_ view: UIView, context: Context) { spots.marks[anchor] = Spots.Mark(view) }
}

extension EnvironmentValues {
    @Entry var proseSpots: Spots?
    @Entry var proseHeadings: [Prose.Heading] = []
}

/// The headings of a long page in its bar, whether or not the author has put a list of them into the text.
public struct ContentsMenu: View {
    var headings: [Prose.Heading]
    var spots: Spots
    public init(_ headings: [Prose.Heading], _ spots: Spots) { self.headings = headings; self.spots = spots }
    public var body: some View {
        let least = headings.map(\.level).min() ?? 1
        Menu {
            ForEach(headings, id: \.anchor) { h in Button(String(repeating: "   ", count: min(h.level - least, 4)) + h.text) { spots.go(to: h.anchor) } }
        } label: { Image(icon: .list) }
            .accessibilityLabel(T.proseContents)
    }
}
