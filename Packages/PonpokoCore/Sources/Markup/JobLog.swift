import Foundation

/// A job's log: colours, folding sections and the runner's timestamps. It is fed as it grows and only reads what is new.
public struct JobLog: Sendable {
    public struct Style: Sendable, Hashable {
        /// 0–15 are the terminal's own colours, 16–255 the wide palette, and above that `0x1000000 | rgb`.
        public var ink: Int?
        public var paper: Int?
        public var bold = false, dim = false, italic = false, underline = false
        public init() {}
    }

    public struct Span: Sendable, Hashable { public var text: String; public var style: Style }

    public struct Line: Sendable, Hashable, Identifiable {
        public var id: Int
        public var spans: [Span]
        public var time: Date?
        /// The sections this line is in, outermost first.
        public var inside: [Int]
        /// The section this line opens.
        public var opens: Int?
        public var text: String { spans.map(\.text).joined() }
    }

    public struct Section: Sendable, Hashable, Identifiable {
        public var id: Int
        public var name: String
        public var collapsed: Bool
        public var started: Date?
        public var ended: Date?
        public var duration: TimeInterval? { started.flatMap { s in ended.map { $0.timeIntervalSince(s) } } }
    }

    public private(set) var lines: [Line] = []
    public private(set) var sections: [Section] = []
    private var open: [Int] = []
    private var style = Style()
    private var rest = ""
    /// The lines as they were before the unfinished one was shown: how many, and the last of them, which it may continue.
    private var before: (count: Int, last: Line?)?
    /// Read so far, in bytes: where the next request continues from.
    public private(set) var bytes = 0

    public init() {}

    public mutating func feed(_ more: String) {
        bytes += more.utf8.count
        if let before {
            lines.removeSubrange(before.count...)
            if let last = before.last { lines[before.count - 1] = last }
            self.before = nil
        }
        // on scalars: "\r\n" is one Character
        var parts = (rest + more).unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        rest = parts.removeLast()
        for p in parts { read(p) }
        // the last line is still being written: shown as it is, read again with the next piece
        if !rest.isEmpty {
            let was = (open, sections, style)
            before = (lines.count, lines.last)
            read(rest)
            (open, sections, style) = was
        }
    }

    private mutating func read(_ raw: String) {
        var text = Substring(raw)
        if text.unicodeScalars.last == "\r" { text = text.dropLast() }
        var time: Date?
        var joins = false
        // `2026-12-26T10:00:00.000000Z 01O text`; a plus after the letter continues the line before
        if let stamp = Self.stamp(text) { (time, joins, text) = (stamp.time, stamp.joins, text[stamp.end...]) }
        var opened: Int?
        var closed = false
        // a regular expression costs more than all the rest of a line, and few lines have a section
        while Self.has(text, Self.section), let m = text.firstMatch(of: /section_(start|end):(\d+):([A-Za-z0-9_.\-]+)(\[[^\]]*\])?\r?(?:\u{1B}\[0K)?/) {
            let at = TimeInterval(m.2).map { Date(timeIntervalSince1970: $0) }
            let name = String(m.3)
            if m.1 == "start" {
                sections.append(Section(id: sections.count, name: name, collapsed: m.4?.contains("collapsed=true") == true, started: at))
                opened = sections.count - 1
            } else if let i = open.lastIndex(where: { sections[$0].name == name }) {
                sections[open[i]].ended = at
                open.removeSubrange(i...)
                closed = true
            }
            text.removeSubrange(m.range)
        }
        // a progress bar rewrites its line: the last writing is what is seen
        if let back = text.unicodeScalars.lastIndex(of: "\r") {
            let after = text.unicodeScalars[text.unicodeScalars.index(after: back)...]
            if !after.isEmpty { text = Substring(after) }
        }
        let spans = paint(text)
        if spans.isEmpty, closed, opened == nil { return }
        if joins, !lines.isEmpty, opened == nil { lines[lines.count - 1].spans += spans; return }
        lines.append(Line(id: lines.count, spans: spans, time: time, inside: open, opens: opened))
        if let opened { open.append(opened) }
    }

    private mutating func paint(_ text: Substring) -> [Span] {
        var out: [Span] = []
        var now = ""
        func flush(_ style: Style) { if !now.isEmpty { out.append(Span(text: now, style: style)); now = "" } }
        let s = text.utf8
        var i = s.startIndex, from = i
        while i < s.endIndex {
            guard s[i] < 32, s[i] != 9 else { i = s.index(after: i); continue }
            now += text[from..<i]
            let escape = s[i] == 0x1B
            i = s.index(after: i)
            from = i
            guard escape, i < s.endIndex, s[i] == 0x5B else { continue }
            let start = s.index(after: i)
            guard let end = s[start...].firstIndex(where: { $0 >= 0x40 && $0 <= 0x7E }) else { i = s.endIndex; from = i; break }
            if s[end] == 0x6D {
                flush(style)
                style = Self.apply(text[start..<end], to: style)
            }
            i = s.index(after: end)
            from = i
        }
        now += text[from...]
        flush(style)
        return out
    }

    private static let section = Array("section_".utf8)
    private static func has(_ text: Substring, _ word: [UInt8]) -> Bool {
        var at = text.utf8.startIndex
        while let start = text.utf8[at...].firstIndex(of: word[0]) {
            if text.utf8[start...].starts(with: word) { return true }
            at = text.utf8.index(after: start)
        }
        return false
    }

    /// The moment a runner puts before a line, `2026-12-26T10:00:00.123456Z 01O `, and where the line itself starts.
    private static func stamp(_ text: Substring) -> (time: Date, joins: Bool, end: Substring.Index)? {
        let head = Array(text.utf8.prefix(40))
        func digit(_ i: Int) -> Int? { head[i] >= 48 && head[i] <= 57 ? Int(head[i] - 48) : nil }
        func number(_ i: Int, _ n: Int) -> Int? { var v = 0; for k in i..<i + n { guard let d = digit(k) else { return nil }; v = v * 10 + d }; return v }
        guard head.count >= 24, head[4] == 45, head[7] == 45, head[10] == 84, head[13] == 58, head[16] == 58,
              let y = number(0, 4), let mo = number(5, 2), let d = number(8, 2), let h = number(11, 2), let mi = number(14, 2), let s = number(17, 2) else { return nil }
        var i = 19
        if head[i] == 46 { i += 1; while i < head.count, digit(i) != nil { i += 1 } }
        guard i + 4 < head.count, head[i] == 90, head[i + 1] == 32, head[i + 4] == 79 || head[i + 4] == 69, [head[i + 2], head[i + 3]].allSatisfy({ $0 >= 48 && $0 <= 57 || $0 >= 97 && $0 <= 102 }) else { return nil }
        i += 5
        let mark = i < head.count ? head[i] : 0
        if mark == 32 || mark == 43 { i += 1 }
        // days since 1970 by the calendar everybody has
        let year = mo <= 2 ? y - 1 : y, era = year / 400, yoe = year - era * 400, doy = (153 * (mo + (mo > 2 ? -3 : 9)) + 2) / 5 + d - 1, doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        let days = era * 146097 + doe - 719468
        return (Date(timeIntervalSince1970: Double(days * 86400 + h * 3600 + mi * 60 + s)), mark == 43, text.utf8.index(text.startIndex, offsetBy: i))
    }

    private static func apply(_ codes: Substring, to old: Style) -> Style {
        var s = old
        let n = codes.split(whereSeparator: { $0 == ";" || $0 == ":" }).compactMap { Int($0) }
        if n.isEmpty { return Style() }
        var i = 0
        func colour() -> Int? {
            if i + 2 < n.count, n[i + 1] == 5 { defer { i += 2 }; return n[i + 2] }
            if i + 4 < n.count, n[i + 1] == 2 { defer { i += 4 }; return 0x1000000 | (n[i + 2] & 255) << 16 | (n[i + 3] & 255) << 8 | (n[i + 4] & 255) }
            return nil
        }
        while i < n.count {
            switch n[i] {
            case 0: s = Style()
            case 1: s.bold = true
            case 2: s.dim = true
            case 3: s.italic = true
            case 4: s.underline = true
            case 22: s.bold = false; s.dim = false
            case 23: s.italic = false
            case 24: s.underline = false
            case 30...37: s.ink = n[i] - 30
            case 38: s.ink = colour()
            case 39: s.ink = nil
            case 40...47: s.paper = n[i] - 40
            case 48: s.paper = colour()
            case 49: s.paper = nil
            case 90...97: s.ink = n[i] - 82
            case 100...107: s.paper = n[i] - 92
            default: break
            }
            i += 1
        }
        return s
    }

    private static let bad: Set<[UInt8]> = Set(["error", "fatal", "panic", "exception", "traceback", "failed", "failure"].map { Array($0.utf8) })
    private static func isTrouble(_ line: Line) -> Bool {
        guard line.opens == nil else { return false }
        let text = line.text
        // whole words only
        var word: [UInt8] = [], strong = false
        for var c in text.utf8 {
            if c >= 65, c <= 90 { c += 32 }
            if c >= 97, c <= 122 { word.append(c); continue }
            if word.count > 4, bad.contains(word) { strong = true; break }
            word.removeAll(keepingCapacity: true)
        }
        return (strong || bad.contains(word)) && !text.contains(/(?i)(0 (errors|failed|failures))|(no errors)|(errors?: 0)|(--fail)/)
    }

    /// Where to look first when a job has failed.
    public var firstError: Int? { lines.first(where: Self.isTrouble)?.id ?? lines.last { $0.text.hasPrefix("ERROR:") }?.id }
    /// The first lines that speak of an error.
    public func troubles(_ most: Int = 200) -> [Line] { Array(lines.lazy.filter(Self.isTrouble).prefix(most)) }

    /// What the runner does for itself around the job.
    private var service: Set<Int> { Set(sections.filter { s in ["cleanup", "prepare", "get_sources", "restore_cache", "resolve_secrets"].contains { s.name.hasPrefix($0) } }.map(\.id)) }

    /// A line without what is another every time: moments, lengths, numbers of commits.
    private static func bare(_ line: Line) -> String {
        let c = Array(line.text.utf8)
        var out: [UInt8] = [], i = 0
        func digit(_ k: Int) -> Bool { k < c.count && c[k] >= 48 && c[k] <= 57 }
        func word(_ c: UInt8) -> Bool { c >= 48 && c <= 57 || c >= 97 && c <= 122 || c >= 65 && c <= 90 || c == 95 || c > 127 }
        while i < c.count {
            if i == 0 || !word(c[i - 1]) {
                // a commit, a digest
                var end = i
                while end < c.count, c[end] >= 48 && c[end] <= 57 || c[end] >= 97 && c[end] <= 102 { end += 1 }
                if (7...64).contains(end - i), end == c.count || !word(c[end]) { out.append(35); i = end; continue }
            }
            guard digit(i) else { out.append(c[i]); i += 1; continue }
            while digit(i) { i += 1; if i < c.count, c[i] == 46 || c[i] == 44 || c[i] == 58, digit(i + 1) { i += 1 } }
            out.append(35)
        }
        return String(decoding: out, as: UTF8.self).trimmingCharacters(in: .whitespaces)
    }

    /// The lines another log of the same job doesn't have.
    public func news(since other: JobLog) -> [Line] {
        let known = Set(other.lines.map(Self.bare)), service = service
        return lines.filter { l in
            guard l.opens == nil, !l.inside.contains(where: service.contains) else { return false }
            let bare = Self.bare(l)
            return bare.contains(where: \.isLetter) && !known.contains(bare)
        }
    }

    /// Where a job ran, as its runner says at the top.
    public struct Setting: Sendable, Hashable { public var version: String?; public var runner: String?; public var image: String? }
    public var setting: Setting {
        var out = Setting()
        for line in lines.prefix(60) {
            let text = line.text
            if let m = text.firstMatch(of: /gitlab-runner ([\d.]+)/) { out.version = String(m.1) }
            else if out.version != nil, out.runner == nil, let m = text.firstMatch(of: /^\s+on (\S+)/) { out.runner = String(m.1) }
            else if let m = text.firstMatch(of: /Using (?:Docker|docker) image \S+ for (\S+) with digest \S+@sha256:([0-9a-f]{8})/) { out.image = "\(m.1) (\(m.2))" }
        }
        return out
    }

    /// The part of the log that tells why it ended as it did, in about `most` characters: the first error with what stands
    /// around it, how it ended, and as many of the other errors as fit. For a reader with little room, as the phone's own model is.
    public func excerpt(_ most: Int = 6000) -> String {
        let service = service
        let useful = lines.filter { l in !l.inside.contains(where: service.contains) && !(l.opens.map(service.contains) ?? false) && !l.text.trimmingCharacters(in: .whitespaces).isEmpty }
        let troubles = useful.indices.filter { Self.isTrouble(useful[$0]) }
        var taken: Set<Int> = [], room = most
        func take(_ range: Range<Int>) {
            for i in range where useful.indices.contains(i) && !taken.contains(i) {
                let size = min(useful[i].text.count, 240) + 1
                guard size <= room else { return }
                taken.insert(i)
                room -= size
            }
        }
        if let first = troubles.first { take(first - 6..<first + 14) }
        take(useful.count - 16..<useful.count)
        for i in troubles.dropFirst() { take(i - 1..<i + 4) }
        if troubles.isEmpty { for end in stride(from: useful.count - 16, to: 0, by: -10) where room > 200 { take(end - 10..<end) } }
        var out = "", last: Int?
        for i in taken.sorted() {
            if let last, i > last + 1 { out += "…\n" }
            out += useful[i].text.prefix(240) + "\n"
            last = i
        }
        return out
    }
}
