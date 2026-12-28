import GitLabAPI
import Markup
import Observation
import SwiftUI
import UIKit

/// Holds the text view of a `Scribe`: its cursor and what can be undone outlive a look at the result.
///
/// It's UIKit's own view: SwiftUI's loses letters typed quickly while the page around it is redrawn.
@Observable final class Pen: NSObject, UITextViewDelegate {
    private(set) var writes = false
    /// What is being written at the cursor and could be finished by a hint.
    private(set) var begun: Unfinished?
    /// What may stand after a command: the server says it a little later than the page opens.
    @ObservationIgnored var actions: [QuickAction] = [] { didSet { look() } }
    @ObservationIgnored fileprivate var tell: (String) -> Void = { _ in }
    /// The text the page around knows.
    @ObservationIgnored fileprivate var told = ""

    // made when first shown: a view's state is initialised on every redraw of the page
    @ObservationIgnored private(set) lazy var view: PaperView = {
        let view = PaperView()
        view.delegate = self
        view.backgroundColor = .clear
        view.font = .preferredFont(forTextStyle: .body)
        view.adjustsFontForContentSizeCategory = true
        view.textContainerInset = .init(top: 8, left: 16, bottom: 8, right: 16)
        view.textContainer.lineFragmentPadding = 0
        view.alwaysBounceVertical = true
        view.keyboardDismissMode = .interactive
        // a curly quote or a long dash would break the Markdown and the code in it
        view.smartQuotesType = .no
        view.smartDashesType = .no
        view.allowedWritingToolsResultOptions = .plainText
        view.isFindInteractionEnabled = true
        return view
    }()

    fileprivate func take(_ text: String) {
        guard text != told else { return }
        told = text
        if view.text != text { view.text = text }
    }

    func textViewDidBeginEditing(_ textView: UITextView) { writes = true }
    func textViewDidEndEditing(_ textView: UITextView) { writes = false }
    func textViewDidChange(_ textView: UITextView) {
        told = textView.text
        tell(told)
        look()
    }
    func textViewDidChangeSelection(_ textView: UITextView) { look() }

    private func look() {
        let range = view.selectedRange
        // letters of a language that is written through a list of its own aren't there yet
        let new = range.length == 0 && view.markedTextRange == nil ? Unfinished(in: view.text, at: range.location, actions: actions) : nil
        if new != begun { begun = new }
    }

    /// Puts a hint in place of what was begun.
    func finish(_ begun: Unfinished, _ text: String) { put(text, over: begun.range) }

    func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
        guard text == "\n", range.length == 0 else { return true }
        let whole = textView.text as NSString, line = whole.lineRange(for: .init(location: range.location, length: 0))
        let before = NSRange(location: line.location, length: range.location - line.location)
        switch ListLine(after: whole.substring(with: before)) {
        case let .goesOn(sign): put("\n" + sign, over: range)
        case .ends where whole.substring(with: line).trimmingCharacters(in: .newlines).utf16.count == before.length: put("", over: before)
        default: return true
        }
        return false
    }

    /// Changes the text the way typing does, so that it can be undone, and leaves this much selected `at` a place in what was put.
    private func put(_ text: String, over range: NSRange, select inner: NSRange? = nil) {
        guard let from = view.position(from: view.beginningOfDocument, offset: range.location), let to = view.position(from: from, offset: range.length), let place = view.textRange(from: from, to: to) else { return }
        view.replace(place, withText: text)
        let length = (text as NSString).length
        view.selectedRange = inner.map { .init(location: range.location + $0.location, length: $0.length) } ?? .init(location: range.location + length, length: 0)
        view.scrollRangeToVisible(view.selectedRange)
        textViewDidChange(view)
    }

    /// Puts signs around what is selected and leaves the cursor between them.
    func wrap(_ open: String, _ close: String? = nil) {
        let range = view.selectedRange, inside = (view.text as NSString).substring(with: range)
        put(open + inside + (close ?? open), over: range, select: .init(location: (open as NSString).length, length: range.length))
    }

    /// Puts a sign before every line that is selected.
    func prefix(_ sign: String) {
        let whole = view.text as NSString, range = view.selectedRange, lines = whole.lineRange(for: range)
        var text = whole.substring(with: lines)
        let ends = text.hasSuffix("\n")
        if ends { text.removeLast() }
        let new = text.split(separator: "\n", omittingEmptySubsequences: false).map { sign + $0 }.joined(separator: "\n"), added = (new as NSString).length - (text as NSString).length
        let select = range.length == 0 ? NSRange(location: range.location - lines.location + added, length: 0) : NSRange(location: 0, length: (new as NSString).length)
        put(new + (ends ? "\n" : ""), over: lines, select: select)
    }
}

final class PaperView: UITextView {
    /// The keyboard comes up as soon as the view is on the screen.
    var focuses = false
    /// What the arrows, tab and return of a hardware keyboard do while there are hints; false leaves the key to the text.
    var steers: ((UIKeyboardHIDUsage) -> Bool)?
    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if let key = presses.first?.key, key.modifierFlags.isDisjoint(with: [.command, .alternate, .control, .shift]), markedTextRange == nil, steers?(key.keyCode) == true { return }
        super.pressesBegan(presses, with: event)
    }
    private var height: CGFloat = 0
    /// Hints and the keyboard leave the text less room; the line that is being written stays in it.
    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.height != height else { return }
        let shrank = bounds.height < height
        height = bounds.height
        if shrank, isFirstResponder, let end = selectedTextRange?.end { scrollRectToVisible(caretRect(for: end).insetBy(dx: 0, dy: -8), animated: false) }
    }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if focuses, window != nil { becomeFirstResponder() }
    }
}

struct Paper: UIViewRepresentable {
    @Binding var text: String
    var pen: Pen
    var focuses: Bool
    var label: String

    func makeUIView(context: Context) -> PaperView {
        pen.view.focuses = focuses
        pen.view.accessibilityLabel = label
        return pen.view
    }
    func updateUIView(_ view: PaperView, context: Context) {
        pen.tell = { text = $0 }
        pen.take(text)
    }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: PaperView, context: Context) -> CGSize? { proposal.replacingUnspecifiedDimensions() }
}
