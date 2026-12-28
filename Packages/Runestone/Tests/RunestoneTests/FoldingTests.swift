@testable import Runestone
import XCTest

/// What is folded has to survive any edit, and no edit may reach lines nobody sees.
final class FoldingTests: XCTestCase {
    private let text = "class A {\n  a\n  func b() {\n    one\n    two\n  }\n  c\n}\nend\n"

    private func makeView(_ text: String, _ rows: [ClosedRange<Int>]) -> TextInputView {
        let view = TextInputView(theme: DefaultTheme())
        view.frame = CGRect(x: 0, y: 0, width: 400, height: 800)
        view.scrollViewWidth = 400
        view.string = text as NSString
        view.viewport = CGRect(x: 0, y: 0, width: 400, height: 800)
        view.setFoldRegions(rows)
        view.layoutIfNeeded()
        return view
    }

    /// The numbers of the lines one can see.
    private func shown(_ view: TextInputView) -> [Int] {
        (0 ..< view.lineManager.lineCount).filter { !view.lineManager.line(atRow: $0).data.isHidden }.map { $0 + 1 }
    }

    private func fold(_ view: TextInputView, line: Int) {
        view.toggleFold(under: view.lineManager.line(atRow: line - 1))
    }

    private func start(_ view: TextInputView, line: Int) -> Int {
        view.lineManager.line(atRow: line - 1).location
    }

    private func end(_ view: TextInputView, line: Int) -> Int {
        let node = view.lineManager.line(atRow: line - 1)
        return node.location + node.data.length
    }

    func testHidesLines() {
        let view = makeView(text, [0 ... 6, 2 ... 4])
        let height = view.contentSize.height
        fold(view, line: 3)
        XCTAssertEqual(shown(view), [1, 2, 3, 6, 7, 8, 9, 10])
        XCTAssertLessThan(view.contentSize.height, height)
        fold(view, line: 1)
        XCTAssertEqual(shown(view), [1, 8, 9, 10])
        // what was folded inside stays folded
        fold(view, line: 1)
        XCTAssertEqual(shown(view), [1, 2, 3, 6, 7, 8, 9, 10])
        fold(view, line: 3)
        XCTAssertEqual(view.contentSize.height, height)
    }

    func testFoldAllLeavesOutline() {
        let view = makeView(text, [0 ... 6, 2 ... 4])
        view.foldAll()
        XCTAssertEqual(shown(view), [1, 2, 3, 6, 7, 8, 9, 10])
        view.unfoldAll()
        XCTAssertEqual(shown(view).count, 10)
    }

    func testCaretStepsOver() {
        let view = makeView(text, [2 ... 4])
        fold(view, line: 3)
        func move(_ location: Int, _ direction: UITextLayoutDirection) -> Int? {
            (view.position(from: IndexedPosition(index: location), in: direction, offset: 1) as? IndexedPosition)?.index
        }
        XCTAssertEqual(move(end(view, line: 3), .right), start(view, line: 6))
        XCTAssertEqual(move(start(view, line: 6), .left), end(view, line: 3))
        XCTAssertEqual(move(start(view, line: 3), .down), start(view, line: 6))
        XCTAssertEqual(move(start(view, line: 6), .up), start(view, line: 3))
        XCTAssertEqual(shown(view).count, 8)
    }

    func testCaretLeavesHiddenLines() {
        let view = makeView(text, [2 ... 4])
        view.selectedRange = NSRange(location: start(view, line: 4) + 1, length: 0)
        fold(view, line: 3)
        XCTAssertEqual(view.selectedRange, NSRange(location: end(view, line: 3), length: 0))
        // and a jump into them opens the fold
        view.selectedRange = NSRange(location: start(view, line: 5), length: 0)
        XCTAssertEqual(shown(view).count, 10)
    }

    func testWritingInOwnLineKeepsFold() {
        let view = makeView(text, [2 ... 4])
        fold(view, line: 3)
        view.selectedRange = NSRange(location: end(view, line: 3), length: 0)
        view.insertText(" // x")
        XCTAssertEqual(shown(view), [1, 2, 3, 6, 7, 8, 9, 10])
        view.insertText("\n")
        XCTAssertEqual(shown(view).count, 11)
    }

    func testLinesAboveMoveTheFold() {
        let view = makeView(text, [2 ... 4])
        fold(view, line: 3)
        view.selectedRange = NSRange(location: start(view, line: 3), length: 0)
        view.insertText("  new\n")
        XCTAssertEqual(shown(view), [1, 2, 3, 4, 7, 8, 9, 10, 11])
        view.replace(IndexedRange(NSRange(location: start(view, line: 2), length: start(view, line: 4) - start(view, line: 2))), withText: "")
        XCTAssertEqual(shown(view), [1, 2, 5, 6, 7, 8, 9])
        XCTAssertEqual(view.string, "class A {\n  func b() {\n    one\n    two\n  }\n  c\n}\nend\n")
    }

    func testDeletingIntoFoldOpensIt() {
        let view = makeView(text, [2 ... 4])
        fold(view, line: 3)
        // as the system does before it asks to delete one character back
        let location = start(view, line: 6)
        view.selectedRange = NSRange(location: location - 1, length: 1)
        view.deleteBackward()
        XCTAssertEqual(shown(view).count, 9)
    }

    /// Hundreds of edits and folds in any order: the text is what plain editing gives, a hidden line takes no place, and the
    /// lines without a fold are all seen.
    func testAnythingInAnyOrder() {
        var random = Numbers(state: 7)
        let model = NSMutableString(string: text)
        let view = makeView(text, [])
        let pieces = ["x", "\n", "  y\n", "a\n b\n c", "\n\n", "", "", "{", "\r\n"]
        var stepsWithFolds = 0
        for step in 0 ..< 900 {
            let count = view.lineManager.lineCount
            switch random.next(upTo: 10) {
            case 0 ..< 5:
                let location = random.next(upTo: model.length + 1)
                let length = min(random.next(upTo: random.next(upTo: 4) == 0 ? 30 : 3), model.length - location)
                // the middle of a line break of Windows is no place for an edit
                let range = NSRange(location: location, length: length)
                let isInsideLineBreak = [range.lowerBound, range.upperBound].contains { $0 > 0 && $0 < model.length && model.substring(with: NSRange(location: $0 - 1, length: 2)) == "\r\n" }
                if isInsideLineBreak {
                    continue
                }
                let piece = pieces[random.next(upTo: pieces.count)].replacingOccurrences(of: "\r\n", with: "\n")
                view.replace(IndexedRange(range), withText: piece)
                model.replaceCharacters(in: range, with: piece)
            case 5:
                let first = random.next(upTo: count), last = min(first + 1 + random.next(upTo: 6), count - 1)
                let inner = first + 1 < last ? [first ... last, first + 1 ... last] : first < last ? [first ... last] : []
                view.setFoldRegions(inner)
            case 6, 7:
                view.toggleFold(under: view.lineManager.line(atRow: random.next(upTo: count)))
            case 8:
                view.selectedRange = NSRange(location: random.next(upTo: model.length + 1), length: 0)
            default:
                random.next(upTo: 2) == 0 ? view.foldAll() : view.undoManager?.undo()
                model.setString(view.string as String)
            }
            view.layoutIfNeeded()
            XCTAssertEqual(view.string, model, "step \(step)")
            stepsWithFolds += shown(view).count < view.lineManager.lineCount ? 1 : 0
            check(view, step)
        }
        XCTAssertGreaterThan(stepsWithFolds, 100)
    }

    private func check(_ view: TextInputView, _ step: Int) {
        let lines = (0 ..< view.lineManager.lineCount).map { view.lineManager.line(atRow: $0) }
        XCTAssertFalse(lines[0].data.isHidden, "step \(step)")
        var y: CGFloat = 0
        for line in lines {
            XCTAssertEqual(line.data.lineHeight == 0, line.data.isHidden, "step \(step)")
            XCTAssertEqual(line.yPosition, y, accuracy: 0.01, "step \(step)")
            y += line.data.lineHeight
        }
        // each line that hides others opens them, and then nothing is hidden
        if let selected = view.selectedRange, let line = view.lineManager.line(containingCharacterAt: selected.location) {
            XCTAssertFalse(line.data.isHidden, "the caret is hidden at step \(step)")
        }
        if step % 50 == 0 {
            view.unfoldAll()
            XCTAssertEqual(shown(view).count, lines.count, "step \(step)")
        }
    }
}

/// The same numbers every time.
private struct Numbers {
    var state: UInt64
    mutating func next(upTo end: Int) -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Int((state >> 33) % UInt64(end))
    }
}
