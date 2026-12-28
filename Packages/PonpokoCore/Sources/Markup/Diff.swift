import Foundation

/// A file's changes as GitLab gives them (a unified diff without its header), read into lines a screen can draw.
public struct Diff: Sendable, Hashable {
    public struct Line: Sendable, Hashable, Identifiable {
        public enum Kind: Sendable, Hashable { case same, added, removed }
        public var id: Int
        public var kind: Kind
        /// The line's number before and after; a removed line has no "after".
        public var old: Int?
        public var new: Int?
        public var text: String
        /// What changed inside the line, in UTF-16 offsets. Empty when the whole line is new.
        public var changed: [Range<Int>] = []
        public var noNewline = false
    }

    public struct Pair: Sendable, Hashable, Identifiable {
        public var left: Line?
        public var right: Line?
        public var id: Int { left?.id ?? right?.id ?? 0 }
    }

    public struct Hunk: Sendable, Hashable, Identifiable {
        public var id: Int
        public var oldStart: Int
        public var newStart: Int
        /// The function or section git names after `@@`.
        public var title: String
        public var lines: [Line]
        /// Before on the left, after on the right: what was removed stands beside what came instead of it.
        public var pairs: [Pair] {
            var out: [Pair] = [], gone: [Line] = [], come: [Line] = []
            func flush() {
                for i in 0..<max(gone.count, come.count) { out.append(Pair(left: i < gone.count ? gone[i] : nil, right: i < come.count ? come[i] : nil)) }
                gone = []; come = []
            }
            for line in lines {
                switch line.kind {
                case .same: flush(); out.append(Pair(left: line, right: line))
                // a removed line after an added one begins another change
                case .removed: if !come.isEmpty { flush() }; gone.append(line)
                case .added: come.append(line)
                }
            }
            flush()
            return out
        }
        public var oldEnd: Int { lines.last { $0.old != nil }?.old ?? oldStart }
        public var newEnd: Int { lines.last { $0.new != nil }?.new ?? newStart }
    }

    public var hunks: [Hunk]
    public var added: Int
    public var removed: Int

    public init(patch: String) {
        hunks = []
        added = 0
        removed = 0
        var old = 0, new = 0, id = 0
        for raw in patch.split(separator: "\n", omittingEmptySubsequences: false) {
            if raw.hasPrefix("@@") {
                let (o, n, title) = Self.header(raw)
                old = o
                new = n
                hunks.append(Hunk(id: hunks.count, oldStart: o, newStart: n, title: title, lines: []))
                continue
            }
            guard !hunks.isEmpty, let sign = raw.first else { continue }
            let last = hunks.count - 1
            if sign == "\\" {
                if !hunks[last].lines.isEmpty { hunks[last].lines[hunks[last].lines.count - 1].noNewline = true }
                continue
            }
            var text = String(raw.dropFirst())
            if text.hasSuffix("\r") { text.removeLast() }
            switch sign {
            case "+":
                hunks[last].lines.append(Line(id: id, kind: .added, old: nil, new: new, text: text))
                new += 1
                added += 1
            case "-":
                hunks[last].lines.append(Line(id: id, kind: .removed, old: old, new: nil, text: text))
                old += 1
                removed += 1
            default:
                hunks[last].lines.append(Line(id: id, kind: .same, old: old, new: new, text: text))
                old += 1
                new += 1
            }
            id += 1
        }
        for i in hunks.indices { Self.mark(&hunks[i].lines) }
    }

    /// Two texts of ours, for what is about to be committed.
    public init(from old: String, to new: String, context: Int = 3) {
        let a = Lines.split(old), b = Lines.split(new)
        let steps = Lines.steps(a, b)
        var all: [Line] = []
        var i = 0, j = 0
        for s in steps {
            switch s {
            case .same: all.append(Line(id: all.count, kind: .same, old: i + 1, new: j + 1, text: a[i])); i += 1; j += 1
            case .remove: all.append(Line(id: all.count, kind: .removed, old: i + 1, new: nil, text: a[i])); i += 1
            case .insert: all.append(Line(id: all.count, kind: .added, old: nil, new: j + 1, text: b[j])); j += 1
            }
        }
        added = all.count { $0.kind == .added }
        removed = all.count { $0.kind == .removed }
        hunks = []
        let touched = all.indices.filter { all[$0].kind != .same }
        var ranges: [ClosedRange<Int>] = []
        for t in touched {
            let r = max(0, t - context)...min(all.count - 1, t + context)
            if let last = ranges.last, r.lowerBound <= last.upperBound + 1 { ranges[ranges.count - 1] = last.lowerBound...r.upperBound } else { ranges.append(r) }
        }
        for r in ranges {
            var lines = Array(all[r])
            Self.mark(&lines)
            hunks.append(Hunk(id: hunks.count, oldStart: lines.first { $0.old != nil }?.old ?? 0, newStart: lines.first { $0.new != nil }?.new ?? 0, title: "", lines: lines))
        }
    }

    /// `@@ -10,7 +12,9 @@ func body()`
    private static func header(_ raw: Substring) -> (Int, Int, String) {
        guard let m = raw.firstMatch(of: /^@@ -(\d+)(?:,\d+)? \+(\d+)(?:,\d+)? @@ ?(.*)$/) else { return (0, 0, "") }
        return (Int(m.1) ?? 0, Int(m.2) ?? 0, String(m.3))
    }

    /// Inside a run of removed lines followed by as many added ones, the n-th goes with the n-th.
    private static func mark(_ lines: inout [Line]) {
        var i = 0
        while i < lines.count {
            guard lines[i].kind == .removed else { i += 1; continue }
            var r = i
            while r < lines.count, lines[r].kind == .removed { r += 1 }
            var a = r
            while a < lines.count, lines[a].kind == .added { a += 1 }
            if r - i == a - r {
                for k in 0..<(r - i) {
                    guard let (x, y) = Words.changes(lines[i + k].text, lines[r + k].text) else { continue }
                    lines[i + k].changed = x
                    lines[r + k].changed = y
                }
            }
            i = max(a, i + 1)
        }
    }
}

public enum Lines {
    public enum Step: Sendable, Hashable { case same, remove, insert }

    public static func split(_ text: String) -> [String] {
        // "\r\n" is one Character in Swift, so the split is made on scalars
        var out = text.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false).map { part in
            String(part.last == "\r" ? part.dropLast() : part)
        }
        if out.last == "" { out.removeLast() }
        return out
    }

    /// The shortest way from `a` to `b`. Ends that are the same are set aside first: an edit usually touches little.
    public static func steps(_ a: [String], _ b: [String]) -> [Step] {
        var head = 0
        while head < a.count, head < b.count, a[head] == b[head] { head += 1 }
        var tail = 0
        while tail < a.count - head, tail < b.count - head, a[a.count - 1 - tail] == b[b.count - 1 - tail] { tail += 1 }
        let x = Array(a[head..<(a.count - tail)]), y = Array(b[head..<(b.count - tail)])
        var middle: [Step] = []
        // two files with nothing in common would take minutes: then it is all removed and all added
        if x.count + y.count > 20_000 {
            middle = Array(repeating: .remove, count: x.count) + Array(repeating: .insert, count: y.count)
        } else {
            let d = y.difference(from: x)
            let gone = Set(d.removals.map { if case let .remove(o, _, _) = $0 { o } else { -1 } })
            let come = Set(d.insertions.map { if case let .insert(o, _, _) = $0 { o } else { -1 } })
            var i = 0, j = 0
            while i < x.count || j < y.count {
                if i < x.count, gone.contains(i) { middle.append(.remove); i += 1 } else if j < y.count, come.contains(j) { middle.append(.insert); j += 1 } else { middle.append(.same); i += 1; j += 1 }
            }
        }
        return Array(repeating: .same, count: head) + middle + Array(repeating: .same, count: tail)
    }
}

/// What changed inside a line, by whole words.
enum Words {
    static func changes(_ old: String, _ new: String) -> ([Range<Int>], [Range<Int>])? {
        guard old.utf16.count < 2000, new.utf16.count < 2000 else { return nil }
        let a = split(old), b = split(new)
        let d = b.map(\.text).difference(from: a.map(\.text))
        var gone: [Range<Int>] = [], come: [Range<Int>] = []
        for c in d {
            switch c {
            case let .remove(o, _, _): gone.append(a[o].range)
            case let .insert(o, _, _): come.append(b[o].range)
            }
        }
        let kept = a.count - d.removals.count
        // nearly nothing in common: two different lines, and marks all over them only get in the way
        guard kept * 3 >= max(a.count, b.count) else { return nil }
        return (joined(gone), joined(come))
    }

    private static func joined(_ list: [Range<Int>]) -> [Range<Int>] {
        var out: [Range<Int>] = []
        for r in list.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = out.last, r.lowerBound <= last.upperBound { out[out.count - 1] = last.lowerBound..<max(last.upperBound, r.upperBound) } else { out.append(r) }
        }
        return out
    }

    private static func split(_ s: String) -> [(text: String, range: Range<Int>)] {
        var out: [(String, Range<Int>)] = []
        var at = 0
        var word = ""
        func flush() { if !word.isEmpty { out.append((word, at..<(at + word.utf16.count))); at += word.utf16.count; word = "" } }
        for c in s {
            if c.isLetter || c.isNumber || c == "_" { word.append(c); continue }
            flush()
            let n = String(c).utf16.count
            out.append((String(c), at..<(at + n)))
            at += n
        }
        flush()
        return out
    }
}
