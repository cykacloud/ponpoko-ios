/// `[^1]` and what it stands for. CommonMark takes a note for the address of a link, so the notes are cut out before it
/// reads the text, and the marks in the text become a number between two private letters.
enum Footnotes {
    private static let open: Unicode.Scalar = "\u{E002}", close: Unicode.Scalar = "\u{E003}"

    /// The text without its notes, and the notes in the order they are pointed at. A note nobody points at is not shown.
    static func taken(_ source: String) -> (text: String, notes: [String]) {
        guard source.contains("[^") else { return (source, []) }
        var text: [String] = [], known: [String: String] = [:], fence: Substring?
        let lines = source.split(separator: "\n", omittingEmptySubsequences: false)
        var i = 0
        while i < lines.count {
            let line = lines[i]
            i += 1
            if fences(line, &fence) { text.append(String(line)); continue }
            guard fence == nil, let m = line.prefixMatch(of: /\ {0,3}\[\^([^\]\s]+)\]:[ \t]*/) else { text.append(String(line)); continue }
            var note = [String(line[m.range.upperBound...])]
            while i < lines.count {
                let next = lines[i], empty = next.allSatisfy(\.isWhitespace), deep = next.hasPrefix("    ") || next.hasPrefix("\t")
                if empty {
                    // a note goes on after an empty line only when what follows is moved in
                    guard i + 1 < lines.count, lines[i + 1].hasPrefix("    ") || lines[i + 1].hasPrefix("\t"), !lines[i + 1].allSatisfy(\.isWhitespace) else { break }
                    note.append("")
                } else if deep { note.append(String(next.hasPrefix("\t") ? next.dropFirst() : next.dropFirst(4))) }
                else if note.last?.isEmpty == false, !next.hasPrefix("#"), next.prefixMatch(of: /\ {0,3}(?:\[\^[^\]\s]+\]:|```|~~~|[-*+]\s|\d+[.)]\s|>)/) == nil { note.append(String(next)) }
                else { break }
                i += 1
            }
            let label = m.1.lowercased()
            if known[label] == nil { known[label] = note.joined(separator: "\n") }
        }
        guard !known.isEmpty else { return (source, []) }

        var order: [String] = []
        func pointed(_ part: Substring) -> String {
            String(part.replacing(/\[\^([^\]\s]+)\]/) { m -> String in
                let label = m.1.lowercased()
                guard known[label] != nil else { return String(m.0) }
                if !order.contains(label) { order.append(label) }
                return String(Character(open)) + String(order.firstIndex(of: label)! + 1) + String(Character(close))
            })
        }
        func marked(_ lines: [String]) -> String {
            var fence: Substring?, out: [String] = []
            for line in lines {
                if fences(line[...], &fence) || fence != nil || !line.contains("[^") { out.append(line); continue }
                // a pair of backticks keeps what is between them
                var parts = line.split(separator: "`", omittingEmptySubsequences: false).map(String.init)
                for n in parts.indices where n % 2 == 0 { parts[n] = pointed(parts[n][...]) }
                out.append(parts.joined(separator: "`"))
            }
            return out.joined(separator: "\n")
        }
        let whole = marked(text)
        // a note may point at another one
        var notes: [String] = [], n = 0
        while n < order.count { notes.append(marked(known[order[n]]!.split(separator: "\n", omittingEmptySubsequences: false).map(String.init))); n += 1 }
        return (whole, notes)
    }

    /// True for a line that opens or closes a block of code.
    private static func fences(_ line: Substring, _ fence: inout Substring?) -> Bool {
        let t = line.drop { $0 == " " || $0 == "\t" || $0 == ">" }
        guard t.hasPrefix("```") || t.hasPrefix("~~~") else { return false }
        if let f = fence { if t.hasPrefix(f) { fence = nil } } else { fence = t.prefix(3) }
        return true
    }
}
