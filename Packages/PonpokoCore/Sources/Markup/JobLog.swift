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
        if let m = text.prefixMatch(of: /(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d)(?:\.\d+)?Z [0-9a-f]{2}[OE]([ +]?)/) {
            time = try? Date(String(m.1) + "Z", strategy: .iso8601)
            joins = m.2 == "+"
            text = text[m.range.upperBound...]
        }
        var opened: Int?
        var closed = false
        while let m = text.firstMatch(of: /section_(start|end):(\d+):([A-Za-z0-9_.\-]+)(\[[^\]]*\])?\r?(?:\u{1B}\[0K)?/) {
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
        let s = text.unicodeScalars
        var i = s.startIndex
        while i < s.endIndex {
            guard s[i] == "\u{1B}" else {
                if s[i].value >= 32 || s[i] == "\t" { now.unicodeScalars.append(s[i]) }
                i = s.index(after: i)
                continue
            }
            i = s.index(after: i)
            guard i < s.endIndex, s[i] == "[" else { continue }
            i = s.index(after: i)
            var codes = ""
            while i < s.endIndex, !(0x40...0x7E).contains(s[i].value) { codes.unicodeScalars.append(s[i]); i = s.index(after: i) }
            guard i < s.endIndex else { break }
            if s[i] == "m" {
                flush(style)
                style = Self.apply(codes, to: style)
            }
            i = s.index(after: i)
        }
        flush(style)
        return out
    }

    private static func apply(_ codes: String, to old: Style) -> Style {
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

    private static func isTrouble(_ line: Line) -> Bool {
        let strong = /(?i)(^|[^a-z])(error|fatal|panic|exception|traceback|failed|failure)([^a-z]|$)/
        let weak = /(?i)(0 (errors|failed|failures))|(no errors)|(errors?: 0)|(--fail)/
        let t = line.text
        return line.opens == nil && t.contains(strong) && !t.contains(weak)
    }

    /// Where to look first when a job has failed.
    public var firstError: Int? { lines.first(where: Self.isTrouble)?.id ?? lines.last { $0.text.hasPrefix("ERROR:") }?.id }

    /// What the runner does for itself around the job.
    private var service: Set<Int> { Set(sections.filter { s in ["cleanup", "prepare", "get_sources", "restore_cache", "resolve_secrets"].contains { s.name.hasPrefix($0) } }.map(\.id)) }

    /// A line without what is another every time: moments, lengths, numbers of commits.
    private static func bare(_ line: Line) -> String {
        line.text.replacing(/\b[0-9a-f]{7,64}\b|\d+([.,:]\d+)*/, with: "#").trimmingCharacters(in: .whitespaces)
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
