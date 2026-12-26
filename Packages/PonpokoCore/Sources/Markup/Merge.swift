import Foundation

/// Three texts into one: what both started from, mine, and what somebody has committed since. Nothing of mine is ever
/// dropped: where both changed the same place, both are kept side by side until a person chooses.
public struct Merge: Sendable, Hashable {
    public enum Part: Sendable, Hashable {
        case settled([String])
        case conflict(mine: [String], theirs: [String], base: [String])
    }

    public var parts: [Part]
    /// The file ends with a new line in the version that decides: mine if I changed it, theirs otherwise.
    public var endsWithNewline: Bool
    /// `\r\n` stays `\r\n`: a merge must not touch every line of a file from Windows.
    var newline = "\n"

    public var conflicts: Int { parts.count { if case .conflict = $0 { true } else { false } } }

    public init(base: String, mine: String, theirs: String) {
        let o = Lines.split(base), a = Lines.split(mine), b = Lines.split(theirs)
        // "\r\n" is one Character, and not the one "\n" is
        func ends(_ s: String) -> Bool { s.unicodeScalars.last == "\n" }
        endsWithNewline = ends(mine) != ends(base) ? ends(mine) : ends(theirs)
        if (mine.isEmpty ? theirs : mine).contains("\r\n") { newline = "\r\n" }
        let x = Self.matches(o, a), y = Self.matches(o, b)
        parts = []
        var i = 0, p = 0, q = 0
        while i < o.count || p < a.count || q < b.count {
            // a stretch all three share
            if i < o.count, x[i] == p, y[i] == q {
                var run: [String] = []
                while i < o.count, x[i] == p, y[i] == q { run.append(o[i]); i += 1; p += 1; q += 1 }
                add(run)
                continue
            }
            // up to the next line that is in all three
            var j = i
            while j < o.count, !(x[j].map { $0 >= p } == true && y[j].map { $0 >= q } == true) { j += 1 }
            let toA = j < o.count ? x[j]! : a.count, toB = j < o.count ? y[j]! : b.count
            let was = Array(o[i..<j]), my = Array(a[p..<toA]), their = Array(b[q..<toB])
            if my == their || their == was { add(my) } else if my == was { add(their) } else { parts.append(.conflict(mine: my, theirs: their, base: was)) }
            i = j
            p = toA
            q = toB
        }
    }

    /// A text with git's own marks in it: `<<<<<<<` mine, `=======` theirs, `>>>>>>>`.
    public init(marked text: String) {
        parts = []
        endsWithNewline = text.unicodeScalars.last == "\n"
        if text.contains("\r\n") { newline = "\r\n" }
        var mine: [String] = [], theirs: [String] = [], side = 0
        for line in Lines.split(text) {
            switch side {
            case 0: if line.hasPrefix("<<<<<<<") { side = 1; mine = []; theirs = [] } else { add([line]) }
            // what both started from, when git was asked to write it
            case 1 where line.hasPrefix("|||||||"): side = 3
            case 1 where line == "=======", 3 where line == "=======": side = 2
            case 1: mine.append(line)
            case 2 where line.hasPrefix(">>>>>>>"): parts.append(.conflict(mine: mine, theirs: theirs, base: [])); side = 0
            case 2: theirs.append(line)
            default: break
            }
        }
    }

    public static func isMarked(_ text: String) -> Bool { Lines.split(text).contains { $0.hasPrefix("<<<<<<< ") || $0.hasPrefix(">>>>>>> ") } }

    /// The same marks for one who settles it by hand.
    public func marked(mine: String, theirs: String) -> String {
        parts.flatMap { part in
            switch part {
            case let .settled(lines): lines
            case let .conflict(a, b, _): ["<<<<<<< " + mine] + a + ["======="] + b + [">>>>>>> " + theirs]
            }
        }.joined(separator: newline) + (endsWithNewline ? newline : "")
    }

    private mutating func add(_ lines: [String]) {
        guard !lines.isEmpty else { return }
        if case let .settled(before) = parts.last { parts[parts.count - 1] = .settled(before + lines) } else { parts.append(.settled(lines)) }
    }

    /// For each line of `o`, where it is in `a`.
    private static func matches(_ o: [String], _ a: [String]) -> [Int?] {
        var out = [Int?](repeating: nil, count: o.count)
        var i = 0, j = 0
        for s in Lines.steps(o, a) {
            switch s {
            case .same: out[i] = j; i += 1; j += 1
            case .remove: i += 1
            case .insert: j += 1
            }
        }
        return out
    }

    public enum Choice: Sendable, Hashable { case mine, theirs, both }

    /// The whole text, when every conflict has a choice; nil while one hasn't.
    public func text(_ choices: [Choice?]) -> String? {
        var out: [String] = []
        var n = 0
        for part in parts {
            switch part {
            case let .settled(lines): out += lines
            case let .conflict(mine, theirs, _):
                guard n < choices.count, let choice = choices[n] else { return nil }
                n += 1
                switch choice {
                case .mine: out += mine
                case .theirs: out += theirs
                case .both: out += mine + theirs
                }
            }
        }
        return out.joined(separator: newline) + (endsWithNewline && !out.isEmpty ? newline : "")
    }

    /// The whole text when there was nothing to choose.
    public var clean: String? { conflicts == 0 ? text([]) : nil }
}
