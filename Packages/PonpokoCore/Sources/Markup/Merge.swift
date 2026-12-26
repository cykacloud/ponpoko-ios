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

    public var conflicts: Int { parts.count { if case .conflict = $0 { true } else { false } } }

    public init(base: String, mine: String, theirs: String) {
        let o = Lines.split(base), a = Lines.split(mine), b = Lines.split(theirs)
        endsWithNewline = mine.hasSuffix("\n") != base.hasSuffix("\n") ? mine.hasSuffix("\n") : theirs.hasSuffix("\n")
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
        return out.joined(separator: "\n") + (endsWithNewline && !out.isEmpty ? "\n" : "")
    }

    /// The whole text when there was nothing to choose.
    public var clean: String? { conflicts == 0 ? text([]) : nil }
}
