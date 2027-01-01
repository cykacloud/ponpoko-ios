/// Formulas between dollars. Markdown would take `_` and `\` in them for its own, so before it reads the text they are
/// put into letters of the private planes, which mean nothing to it, and taken out of them afterwards.
enum Dollars {
    private static let open: Unicode.Scalar = "\u{E000}", close: Unicode.Scalar = "\u{E001}", shift: UInt32 = 0xF0000

    /// The source with its formulas hidden; those on lines of their own become blocks.
    static func hidden(_ source: String) -> String {
        guard source.contains("$") else { return source }
        var out: [String] = [], fence: Substring?
        let lines = source.split(separator: "\n", omittingEmptySubsequences: false)
        var i = 0
        while i < lines.count {
            let line = lines[i], start = line.prefix { $0 == " " || $0 == "\t" || $0 == ">" }, rest = line[start.endIndex...]
            i += 1
            if rest.hasPrefix("```") || rest.hasPrefix("~~~") {
                if let f = fence { if rest.hasPrefix(f) { fence = nil } } else { fence = rest.prefix(3) }
            } else if fence == nil {
                if rest.hasPrefix("$$"), let (formula, next) = block(lines, from: i - 1, start: start) {
                    for text in ["", "```math"] + formula.map(String.init) + ["```"] { out.append(String(start) + text) }
                    i = next
                    continue
                }
                if line.contains("$") { out.append(inline(line)); continue }
            }
            out.append(String(line))
        }
        return out.joined(separator: "\n")
    }

    private static func block(_ lines: [Substring], from: Int, start: Substring) -> ([Substring], Int)? {
        var formula: [Substring] = []
        for k in from..<min(lines.count, from + 200) {
            var line = lines[k].drop { $0 == " " || $0 == "\t" || $0 == ">" }
            if k == from { line = line.dropFirst(2) } else if line.isEmpty { return nil }
            while line.last?.isWhitespace == true { line.removeLast() }
            if line.hasSuffix("$$") {
                line.removeLast(2)
                guard !line.contains("$$") else { return nil }
                if !line.allSatisfy(\.isWhitespace) { formula.append(line) }
                return formula.isEmpty ? nil : (formula, k + 1)
            }
            if line.contains("$$") { return nil }
            if !line.isEmpty { formula.append(line) }
        }
        return nil
    }

    private static func inline(_ line: Substring) -> String {
        let c = Array(line)
        var out = "", i = 0
        func find(_ end: [Character], from: Int) -> Int? {
            var k = from
            while k + end.count <= c.count { if Array(c[k..<k + end.count]) == end { return k }; k += 1 }
            return nil
        }
        while i < c.count {
            if c[i] == "\\", i + 1 < c.count { out += String(c[i...i + 1]); i += 2; continue }
            if c[i] == "`" {
                var n = 0
                while i + n < c.count, c[i + n] == "`" { n += 1 }
                // code is code, with dollars or without
                var end = i + n
                while let k = find(Array(repeating: "`", count: n), from: end), k + n < c.count, c[k + n] == "`" { end = k + n; while end < c.count, c[end] == "`" { end += 1 } }
                let stop = find(Array(repeating: "`", count: n), from: end).map { $0 + n } ?? i + n
                out += String(c[i..<stop])
                i = stop
                continue
            }
            guard c[i] == "$" else { out.append(c[i]); i += 1; continue }
            var stop: Int?
            if i + 1 < c.count, c[i + 1] == "`" { stop = find(["`", "$"], from: i + 2).flatMap { $0 > i + 2 ? $0 + 2 : nil } }
            else if i + 1 < c.count, c[i + 1] == "$" { stop = find(["$", "$"], from: i + 2).flatMap { $0 > i + 2 ? $0 + 2 : nil } }
            else if i + 1 < c.count, !c[i + 1].isWhitespace {
                // `$5 and $6` is money: the last dollar stands close to the formula, and no number follows it
                var k = i + 1
                while k < c.count, c[k] != "$", c[k] != "`" { k += c[k] == "\\" ? 2 : 1 }
                if k < c.count, c[k] == "$", k > i + 1, !c[k - 1].isWhitespace, k + 1 == c.count || !c[k + 1].isNumber, i == 0 || !(c[i - 1].isLetter || c[i - 1].isNumber) { stop = k + 1 }
            }
            guard let stop else { out.append("$"); i += 1; continue }
            out.unicodeScalars.append(open)
            for s in String(c[i..<stop]).unicodeScalars { out.unicodeScalars.append(s.value < 0xFFFE ? Unicode.Scalar(s.value + shift)! : s) }
            out.unicodeScalars.append(close)
            i = stop
        }
        return out
    }

    /// The text as it was written.
    static func back(_ s: String) -> String {
        guard s.unicodeScalars.contains(where: { $0 == open || $0 == "\u{E002}" || $0.value >= shift }) else { return s }
        var out = String.UnicodeScalarView()
        // the mark of a footnote is taken out the same way, where it turned out to be in code
        for c in s.unicodeScalars where c != open && c != close { if c == "\u{E002}" { out.append(contentsOf: "[^".unicodeScalars) } else if c == "\u{E003}" { out.append("]") } else { out.append(c.value >= shift && c.value < shift + 0xFFFE ? Unicode.Scalar(c.value - shift) ?? c : c) } }
        return String(out)
    }

    /// The formula without what it stands between.
    static func formula(_ s: Substring) -> String {
        let text = back(String(s)).drop { $0 == "$" }
        var inside = text
        while inside.last == "$" { inside.removeLast() }
        if inside.hasPrefix("`"), inside.hasSuffix("`") { inside = inside.dropFirst().dropLast() }
        return String(inside)
    }
}
