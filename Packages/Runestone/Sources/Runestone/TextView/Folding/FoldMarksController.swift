import UIKit

/// What shows where a text folds: a chevron beside the number of a line, and three dots after a line that hides others.
/// They are buttons above the text, so that a finger, a pointer and VoiceOver all find them.
final class FoldMarksController {
    /// Lies above the gutter and moves with it.
    let gutterView: UIView = PassThroughView()
    /// Lies above the text and below the gutter.
    let textView: UIView = PassThroughView()
    var didTap: ((DocumentLineNode) -> Void)?
    var foldLabel: ((Int) -> String)?
    var unfoldLabel: ((Int) -> String)?

    private let foldService: FoldService
    private let chevronReuseQueue = ViewReuseQueue<DocumentLineNodeID, FoldChevron>()
    private let dotsReuseQueue = ViewReuseQueue<DocumentLineNodeID, FoldDots>()

    init(foldService: FoldService) {
        self.foldService = foldService
    }

    // swiftlint:disable:next function_parameter_count
    func layoutMarks(for line: DocumentLineNode,
                     isFolded: Bool,
                     theme: Theme,
                     gutterRect: CGRect,
                     markWidth: CGFloat,
                     endOfText: CGPoint,
                     maximumX: CGFloat) {
        let row = line.index
        if markWidth > 0 {
            let chevron = chevronReuseQueue.dequeueView(forKey: line.id)
            prepare(chevron, in: gutterView, for: line)
            chevron.frame = gutterRect
            chevron.show(isFolded: isFolded, theme: theme, markWidth: markWidth)
            chevron.accessibilityLabel = isFolded ? unfoldLabel?(row + 1) : foldLabel?(row + 1)
            chevron.accessibilityIdentifier = "\(isFolded ? "unfold" : "fold") \(row + 1)"
        } else {
            chevronReuseQueue.enqueueViews(withKeys: [line.id])
        }
        if isFolded {
            let dots = dotsReuseQueue.dequeueView(forKey: line.id)
            prepare(dots, in: textView, for: line)
            let size = dots.show(theme: theme)
            let spacing: CGFloat = 4
            let x = min(endOfText.x + spacing, maximumX - size.width - spacing)
            dots.frame = CGRect(x: x, y: (endOfText.y - size.height / 2).rounded(), width: size.width, height: size.height)
            dots.accessibilityLabel = unfoldLabel?(row + 1)
            // the chevron says the same
            dots.isAccessibilityElement = markWidth == 0
        } else {
            dotsReuseQueue.enqueueViews(withKeys: [line.id])
        }
    }

    func removeMarks(forLineWithID lineID: DocumentLineNodeID) {
        chevronReuseQueue.enqueueViews(withKeys: [lineID])
        dotsReuseQueue.enqueueViews(withKeys: [lineID])
    }

    func removeMarks(exceptForLinesWithID lineIDs: Set<DocumentLineNodeID>) {
        chevronReuseQueue.enqueueViews(withKeys: Set(chevronReuseQueue.visibleViews.keys).subtracting(lineIDs))
        dotsReuseQueue.enqueueViews(withKeys: Set(dotsReuseQueue.visibleViews.keys).subtracting(lineIDs))
    }

    private func prepare(_ mark: FoldMark, in container: UIView, for line: DocumentLineNode) {
        mark.didTap = { [weak self, weak line] in
            if let line = line {
                self?.didTap?(line)
            }
        }
        if mark.superview !== container {
            container.addSubview(mark)
        }
    }
}

/// Takes only the touches its buttons want.
private final class PassThroughView: UIView {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let view = super.hitTest(point, with: event)
        return view === self ? nil : view
    }

    // the views are as tall as the text, and the text may be wider than what is laid out
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        subviews.contains { $0.point(inside: convert(point, to: $0), with: event) }
    }
}

class FoldMark: UIControl, ReusableView {
    var didTap: (() -> Void)?
    let imageView = UIImageView()

    override init(frame: CGRect = .zero) {
        super.init(frame: frame)
        isAccessibilityElement = true
        accessibilityTraits = .button
        imageView.contentMode = .center
        addSubview(imageView)
        addTarget(self, action: #selector(tap), for: .touchUpInside)
        isPointerInteractionEnabled = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isHighlighted: Bool {
        didSet {
            alpha = isHighlighted ? 0.4 : 1
        }
    }

    func prepareForReuse() {
        didTap = nil
        isHighlighted = false
    }

    @objc private func tap() {
        didTap?()
    }
}

private extension FoldMark {
    var isPointerInteractionEnabled: Bool {
        get {
            interactions.contains { $0 is UIPointerInteraction }
        }
        set {
            if newValue, !isPointerInteractionEnabled {
                addInteraction(UIPointerInteraction())
            }
        }
    }
}

/// As wide as the gutter, for a finger; the chevron itself stands between the number and the text.
final class FoldChevron: FoldMark {
    private var markWidth: CGFloat = 0
    private var shown: (isFolded: Bool, size: CGFloat)?

    func show(isFolded: Bool, theme: Theme, markWidth: CGFloat) {
        let size = (theme.lineNumberFont.pointSize * 0.62).rounded()
        if shown?.isFolded != isFolded || shown?.size != size {
            shown = (isFolded, size)
            imageView.image = UIImage(systemName: isFolded ? "chevron.right" : "chevron.down",
                                      withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: .semibold))
        }
        imageView.tintColor = isFolded ? theme.selectedLinesLineNumberColor : theme.lineNumberColor
        self.markWidth = markWidth
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageView.frame = CGRect(x: bounds.width - markWidth, y: 0, width: markWidth, height: bounds.height)
    }
}

final class FoldDots: FoldMark {
    private var shownSize: CGFloat = 0

    func show(theme: Theme) -> CGSize {
        let size = theme.font.pointSize
        if shownSize != size {
            shownSize = size
            imageView.image = UIImage(systemName: "ellipsis", withConfiguration: UIImage.SymbolConfiguration(pointSize: (size * 0.8).rounded(), weight: .semibold))
        }
        imageView.tintColor = theme.selectedLinesLineNumberColor
        backgroundColor = theme.lineNumberColor.withAlphaComponent(0.2)
        layer.cornerRadius = 4
        return CGSize(width: ((imageView.image?.size.width ?? size) + 8).rounded(), height: size.rounded())
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageView.frame = bounds
    }

    // smaller than a finger, so what is around it counts too
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.insetBy(dx: -8, dy: -4).contains(point)
    }
}
