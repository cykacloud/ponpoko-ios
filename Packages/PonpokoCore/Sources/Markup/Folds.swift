import Foundation

/// What of a text can be folded: a line and the lines that belong to it. Read from the way the text is indented, which is
/// true of any language; a Markdown page folds by its headings and blocks of code.
public nonisolated enum Folds {
    public enum Kind: Sendable { case code, yaml, markdown }

    /// Lines by their indexes: the one that stays and the last that goes under it. An outer one stands before what is in it.
    public static func find(in text: String, _ kind: Kind = .code) -> [ClosedRange<Int>] {
        let lines = read(text)
        return kind == .markdown ? sections(lines) : blocks(lines, listsHang: kind == .yaml)
    }

    private struct Line {
        /// How far the first sign stands, in columns; nil when there is none.
        var depth: Int?
        var first: UInt8 = 0
        /// How many times the first sign is repeated, and what comes after; 0 at the end of the line.
        var run = 0, after: UInt8 = 0
        var isSpaced: Bool { after == 32 || after == 9 || after == 0 }
    }

    private static func read(_ text: String) -> [Line] {
        var all: [Line] = [], line = Line(), column = 0, count = 0
        var text = text
        text.withUTF8 { bytes in
            for b in bytes {
                if b == 10 { all.append(line); line = Line(); column = 0; count = 0; continue }
                if line.depth == nil {
                    switch b {
                    case 32: column += 1
                    case 9: column = (column / 4 + 1) * 4
                    case 13: break
                    default: line.depth = column; line.first = b; line.run = 1; count = 1
                    }
                } else {
                    if line.run == count { if b == line.first { line.run += 1 } else if b != 13 { line.after = b } }
                    count += 1
                }
            }
        }
        all.append(line)
        return all
    }

    /// A line holds those after it that stand further. Empty lines at the end belong to nobody.
    private static func blocks(_ lines: [Line], listsHang: Bool) -> [ClosedRange<Int>] {
        var open: [(row: Int, depth: Int)] = [], found: [ClosedRange<Int>] = [], last = 0
        for (row, line) in lines.enumerated() {
            guard var depth = line.depth else { continue }
            // in YAML a list may stand right under its own name
            if listsHang { depth = depth * 2 + (line.first == UInt8(ascii: "-") && line.run == 1 && line.isSpaced ? 1 : 0) }
            while let top = open.last, top.depth >= depth {
                open.removeLast()
                if last > top.row { found.append(top.row...last) }
            }
            open.append((row, depth))
            last = row
        }
        for top in open where last > top.row { found.append(top.row...last) }
        return found.sorted { ($0.lowerBound, -$0.upperBound) < ($1.lowerBound, -$1.upperBound) }
    }

    /// A heading holds everything up to the next one of its level or above, a fence holds its code and its own end.
    private static func sections(_ lines: [Line]) -> [ClosedRange<Int>] {
        var open: [(row: Int, level: Int)] = [], found: [ClosedRange<Int>] = [], last = 0
        var fence: (row: Int, sign: UInt8, run: Int)?
        for (row, line) in lines.enumerated() {
            guard let depth = line.depth else { continue }
            if let f = fence {
                if line.first == f.sign, line.run >= f.run { fence = nil; if row > f.row { found.append(f.row...row) } }
            } else if depth < 4, line.first == UInt8(ascii: "`") || line.first == UInt8(ascii: "~"), line.run >= 3 {
                fence = (row, line.first, line.run)
            } else if depth < 4, line.first == UInt8(ascii: "#"), line.run <= 6, line.isSpaced {
                while let top = open.last, top.level >= line.run {
                    open.removeLast()
                    if last > top.row { found.append(top.row...last) }
                }
                open.append((row, line.run))
            }
            last = row
        }
        for top in open where last > top.row { found.append(top.row...last) }
        return found.sorted { ($0.lowerBound, -$0.upperBound) < ($1.lowerBound, -$1.upperBound) }
    }
}
