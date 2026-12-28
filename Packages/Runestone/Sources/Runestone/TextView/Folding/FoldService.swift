import Foundation

/// Lines that can be hidden under the one above them, and those that are.
///
/// A fold holds the lines it hides, not the line it hides them under: an edit may give that line another node of the tree,
/// while the lines below it keep theirs.
final class FoldService {
    struct Fold {
        let first: DocumentLineNode
        let last: DocumentLineNode
    }

    var lineManager: LineManager {
        didSet {
            if lineManager !== oldValue {
                forget()
            }
        }
    }
    var isEmpty: Bool {
        folds.isEmpty
    }
    var hasRegions: Bool {
        !regions.isEmpty
    }
    /// The last line one can see.
    var lastVisibleLine: DocumentLineNode {
        visibleLine(atOrBefore: lineManager.lastLine)
    }

    private var regions: [DocumentLineNodeID: Fold] = [:]
    private var folds: [DocumentLineNodeID: Fold] = [:]

    init(lineManager: LineManager) {
        self.lineManager = lineManager
    }

    /// The lines are others now.
    func forget() {
        regions = [:]
        folds = [:]
    }

    /// - Parameter rows: The line that stays and the last one that goes under it.
    func setRegions(_ rows: [ClosedRange<Int>]) {
        regions = [:]
        let count = lineManager.lineCount
        for row in rows where row.lowerBound >= 0 && row.upperBound < count && !row.isEmpty && row.count > 1 {
            let first = lineManager.line(atRow: row.lowerBound + 1)
            regions[first.id] = Fold(first: first, last: lineManager.line(atRow: row.upperBound))
        }
    }

    func forget(removedLines: Set<DocumentLineNode>) {
        guard !regions.isEmpty, !removedLines.isEmpty else {
            return
        }
        let removedIDs = Set(removedLines.map(\.id))
        regions = regions.filter { !removedIDs.contains($0.key) && !removedIDs.contains($0.value.last.id) }
    }
}

// MARK: - Folding
extension FoldService {
    func isFolded(under line: DocumentLineNode) -> Bool {
        lineBelow(line).map { folds[$0.id] != nil } ?? false
    }

    func canFold(under line: DocumentLineNode) -> Bool {
        lineBelow(line).map { regions[$0.id] != nil } ?? false
    }

    @discardableResult
    func fold(under line: DocumentLineNode) -> Bool {
        guard let first = lineBelow(line), folds[first.id] == nil, let region = regions[first.id], region.last.index >= first.index else {
            return false
        }
        folds[first.id] = region
        for row in first.index ... region.last.index {
            lineManager.hide(lineManager.line(atRow: row))
        }
        return true
    }

    @discardableResult
    func unfold(under line: DocumentLineNode) -> Bool {
        lineBelow(line).map { unfold(startingAt: $0.id) } ?? false
    }

    /// Folds whatever can be folded. A block that holds all the others stays open: a file with one class would otherwise
    /// become one line.
    func foldAll() {
        for first in regions.values.map(\.first) where folds[first.id] == nil && first.index > 0 {
            fold(under: lineManager.line(atRow: first.index - 1))
        }
        while true {
            let outer = folds.values.filter { $0.first.index > 0 && !lineManager.line(atRow: $0.first.index - 1).data.isHidden }
            guard outer.count == 1, let only = outer.first, folds.count > 1 else {
                return
            }
            let rows = only.first.index ... only.last.index
            guard folds.values.contains(where: { $0.first !== only.first && rows.contains($0.first.index) }) else {
                return
            }
            unfold(startingAt: only.first.id)
        }
    }

    func unfoldAll() {
        for id in Array(folds.keys) {
            unfold(startingAt: id)
        }
    }

    /// The line to fold for somebody who stands at this one: the line itself or the nearest it is a part of.
    func lineToFold(from line: DocumentLineNode) -> DocumentLineNode? {
        if canFold(under: line) && !isFolded(under: line) {
            return line
        }
        let row = line.index
        let around = regions.values.filter { folds[$0.first.id] == nil && $0.first.index <= row && $0.last.index >= row }
        guard let nearest = around.max(by: { $0.first.index < $1.first.index }), nearest.first.index > 0 else {
            return nil
        }
        return lineManager.line(atRow: nearest.first.index - 1)
    }

    /// Opens every fold the line is hidden in.
    @discardableResult
    func reveal(_ line: DocumentLineNode) -> Bool {
        guard line.data.isHidden else {
            return false
        }
        let row = line.index
        for fold in folds.values where fold.first.index <= row && fold.last.index >= row {
            unfold(startingAt: fold.first.id)
        }
        return true
    }

    /// Opens the folds an edit would tear: those it reaches into, and those whose own line it cuts or joins to another.
    @discardableResult
    func prepareForReplacingText(in range: NSRange, with text: NSString) -> Bool {
        guard !folds.isEmpty,
              let firstLine = lineManager.line(containingCharacterAt: range.lowerBound),
              let lastLine = lineManager.line(containingCharacterAt: range.upperBound) else {
            return false
        }
        let firstRow = firstLine.index
        let lastRow = lastLine.index
        let addsLines = NewLineFinder.rangeOfNextNewLine(in: text, startingAt: 0) != nil
        let isInsideOneLine = firstRow == lastRow && !addsLines
        let endsWithLineBreak = text.length > 0 && NewLineFinder.rangeOfNextNewLine(in: text, startingAt: text.length - 1) != nil
        // whole lines come and go above the last one, which stays what it was
        let isAboveLastLine = range.upperBound == lastLine.location && (endsWithLineBreak || (text.length == 0 && range.lowerBound == firstLine.location))
        var didUnfold = false
        for fold in Array(folds.values) {
            let foldRow = fold.first.index - 1
            let reachesInto = firstRow <= fold.last.index && lastRow > foldRow
            let cutsOwnLine = (firstRow ... lastRow).contains(foldRow) && !isInsideOneLine && !(foldRow == lastRow && isAboveLastLine)
            if reachesInto || cutsOwnLine {
                unfold(startingAt: fold.first.id)
                didUnfold = true
            }
        }
        return didUnfold
    }

    @discardableResult
    private func unfold(startingAt id: DocumentLineNodeID) -> Bool {
        guard let fold = folds.removeValue(forKey: id) else {
            return false
        }
        for row in fold.first.index ... fold.last.index {
            lineManager.show(lineManager.line(atRow: row))
        }
        return true
    }
}

// MARK: - Moving among the lines one can see
extension FoldService {
    func visibleLine(after line: DocumentLineNode) -> DocumentLineNode? {
        let count = lineManager.lineCount
        var row = line.index + 1
        while row < count {
            let next = lineManager.line(atRow: row)
            if !next.data.isHidden {
                return next
            }
            // a hidden line that follows a visible one is the first of its fold
            row = (folds[next.id]?.last.index ?? row) + 1
        }
        return nil
    }

    func visibleLine(before line: DocumentLineNode) -> DocumentLineNode? {
        let row = line.index
        return row > 0 ? visibleLine(atOrBefore: lineManager.line(atRow: row - 1)) : nil
    }

    func visibleLine(atOrBefore line: DocumentLineNode) -> DocumentLineNode {
        guard line.data.isHidden else {
            return line
        }
        let row = line.index
        let outermost = folds.values.filter { $0.first.index <= row && $0.last.index >= row }.map(\.first.index).min() ?? row
        return outermost > 0 ? visibleLine(atOrBefore: lineManager.line(atRow: outermost - 1)) : lineManager.firstLine
    }

    private func lineBelow(_ line: DocumentLineNode) -> DocumentLineNode? {
        guard hasRegions || !isEmpty else {
            return nil
        }
        let next = line.next
        // the last line answers with one that stands before it
        return next.index == line.index + 1 ? next : nil
    }
}
