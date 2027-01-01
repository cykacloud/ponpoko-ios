import Foundation

/// The HTML people put into Markdown: a centred header, badges, a table of pictures. Not a browser: tags that mean
/// something to a text are read, the others are dropped, and the words between them stay.
enum HTML {
    struct Tag {
        var name: String
        var closes: Bool
        var attributes: [String: String]
        subscript(_ name: String) -> String? { attributes[name] }
    }
    enum Token { case tag(Tag), text(String) }

    static func read(_ raw: String) -> [Token] {
        // what isn't meant to be read
        var source = raw
        if source.contains("<!--") { source = source.replacing(/(?s)<!--.*?-->/, with: "") }
        if ["<script", "<style", "<svg", "<iframe", "<noscript"].contains(where: { source.range(of: $0, options: .caseInsensitive) != nil }) { source = source.replacing(/(?is)<(script|style|svg|iframe|noscript)\b[^>]*>.*?<\/\1\s*>/, with: "") }
        var out: [Token] = []
        let s = source.utf8
        var from = s.startIndex, at = from
        while let start = s[at...].firstIndex(of: 60) {
            guard let (tag, end) = tag(source, start) else { at = s.index(after: start); continue }
            if start > from { out.append(.text(String(source[from..<start]))) }
            out.append(.tag(tag))
            (from, at) = (end, end)
        }
        if from < s.endIndex { out.append(.text(String(source[from...]))) }
        return out
    }

    private static func isLetter(_ c: UInt8) -> Bool { c >= 65 && c <= 90 || c >= 97 && c <= 122 }
    private static func isDigit(_ c: UInt8) -> Bool { c >= 48 && c <= 57 }
    private static func isSpace(_ c: UInt8) -> Bool { c == 32 || c >= 9 && c <= 13 }

    /// The tag that starts here, and where it ends. Nil when this is only a sign that is less than something.
    private static func tag(_ source: String, _ start: String.Index) -> (Tag, String.Index)? {
        let s = source.utf8
        var i = s.index(after: start)
        func skip(while keep: (UInt8) -> Bool) { while i < s.endIndex, keep(s[i]) { i = s.index(after: i) } }
        let closes = i < s.endIndex && s[i] == 47
        if closes { i = s.index(after: i) }
        guard i < s.endIndex, isLetter(s[i]) else { return nil }
        let named = i
        skip { isLetter($0) || isDigit($0) || $0 == 45 }
        let name = source[named..<i].lowercased()
        var attributes: [String: String] = [:]
        while i < s.endIndex {
            let c = s[i]
            if c == 62 { return (Tag(name: name, closes: closes, attributes: attributes), s.index(after: i)) }
            if c == 60 { return nil }
            if c == 34 || c == 39 {
                // words in quotes that belong to nothing
                guard let end = s[s.index(after: i)...].firstIndex(of: c) else { return nil }
                i = s.index(after: end)
                continue
            }
            guard isLetter(c) || c == 95 || c == 58 else { i = s.index(after: i); continue }
            let first = i
            skip { isLetter($0) || isDigit($0) || $0 == 95 || $0 == 58 || $0 == 46 || $0 == 45 || $0 > 127 }
            let key = source[first..<i].lowercased()
            let after = i
            skip(while: isSpace)
            guard i < s.endIndex, s[i] == 61 else { i = after; continue }
            i = s.index(after: i)
            skip(while: isSpace)
            guard i < s.endIndex else { return nil }
            if s[i] == 34 || s[i] == 39 {
                let value = s.index(after: i)
                guard let end = s[value...].firstIndex(of: s[i]) else { return nil }
                attributes[key] = plain(String(source[value..<end]))
                i = s.index(after: end)
            } else {
                let value = i
                skip { !isSpace($0) && $0 != 34 && $0 != 39 && $0 != 62 && $0 != 60 }
                if value < i { attributes[key] = plain(String(source[value..<i])) }
            }
        }
        return nil
    }

    /// Every stretch of blanks as one space.
    static func tight(_ s: String) -> String {
        var out = String.UnicodeScalarView(), blank = false
        for c in s.unicodeScalars {
            if c == " " || c == "\t" || c == "\r" || c == "\n" { if !blank { out.append(" ") }; blank = true } else { out.append(c); blank = false }
        }
        return String(out)
    }

    private static let names = ["lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{A0}", "amp": "&", "copy": "©", "reg": "®", "trade": "™", "middot": "·", "bull": "•", "hellip": "…", "mdash": "—", "ndash": "–", "laquo": "«", "raquo": "»", "larr": "←", "rarr": "→", "uarr": "↑", "darr": "↓", "times": "×", "check": "✓", "star": "☆", "hearts": "♥", "ensp": "\u{2002}", "emsp": "\u{2003}", "thinsp": "\u{2009}", "zwj": "\u{200D}", "shy": ""]

    /// `&amp;`, `&#128512;` and `&#x1F600;` as what they stand for.
    static func plain(_ s: String) -> String {
        guard s.utf8.contains(38) else { return s }
        return s.replacing(/&(?:#[xX]([0-9A-Fa-f]{1,6})|#(\d{1,7})|([A-Za-z]{2,8}));/) { m in
            let code = m.1.flatMap { UInt32($0, radix: 16) } ?? m.2.flatMap { UInt32($0) }
            if let code { return Unicode.Scalar(code).map { String(Character($0)) } ?? "" }
            return m.3.flatMap { names[String($0)] } ?? String(m.0)
        }
    }
}

/// A line as it is being read: its pieces, and what the open tags do to the next one.
struct Run {
    var out: [Prose.Inline] = []
    private var marks: [(String, Prose.Inline.Marks)] = []
    private var links: [String] = []
    private var dark: String?
    private var light: String?
    /// A film or a sound whose tag is open: where it lies may be said by a tag inside.
    private var film: (tag: HTML.Tag, source: String?, at: Int)?

    private static let looks: [String: Prose.Inline.Marks] = ["b": .bold, "strong": .bold, "th": .bold, "dt": .bold, "i": .italic, "em": .italic, "cite": .italic, "var": .italic, "s": .struck, "del": .struck, "strike": .struck, "code": .code, "tt": .code, "samp": .code, "kbd": .key, "sub": .low, "sup": .high]

    mutating func add(_ text: String, _ own: Prose.Inline.Marks = [], _ link: String? = nil, picture: Prose.Picture? = nil) {
        out.append(Prose.Inline(text, marks.reduce(own) { $0.union($1.1) }, link: link ?? links.last, picture: picture))
    }

    /// True when the tag belongs to a line and is dealt with.
    @discardableResult
    mutating func take(_ t: HTML.Tag) -> Bool {
        switch t.name {
        case "br": add("\n")
        case "a":
            if t.closes { _ = links.popLast() } else if let to = t["href"] { links.append(to) }
        case "picture": (dark, light) = (nil, nil)
        case "source" where film != nil:
            if film?.source == nil { film?.source = t["src"] }
        case "source":
            guard let set = t["srcset"], let first = set.split(whereSeparator: { $0 == "," || $0.isWhitespace }).first.map(String.init) else { break }
            let media = t["media"] ?? ""
            if media.contains("dark") { dark = first } else if media.contains("light") { light = first }
        case "img":
            guard let source = light ?? t["src"] ?? t["data-src"], !source.isEmpty else { break }
            add(t["alt"] ?? "", picture: Prose.Picture(source, dark: dark, width: Self.width(t["width"] ?? t.style("width")), height: Self.points(t["height"] ?? t.style("height"))))
        case "video", "audio":
            roll()
            if !t.closes { film = (t, t["src"], out.count) }
        case "span", "font", "small", "big", "u", "ins", "mark", "abbr", "label", "input", "wbr", "bdi", "q", "time": break
        default:
            guard let look = Self.looks[t.name], t.name != "th", t.name != "dt" else { return false }
            if t.closes { if let i = marks.lastIndex(where: { $0.0 == t.name }) { marks.remove(at: i) } } else { marks.append((t.name, look)) }
        }
        return true
    }

    /// Puts the film that is open where its tag stood. The words inside were for a browser that can't play it.
    mutating func roll() {
        guard let open = film else { return }
        film = nil
        guard let source = open.source, !source.isEmpty else { return }
        out.removeSubrange(min(open.at, out.count)...)
        let name = source.prefix { $0 != "?" && $0 != "#" }.split(separator: "/").last.map { $0.removingPercentEncoding ?? String($0) } ?? ""
        add(open.tag["title"] ?? name, picture: Prose.Picture(source, width: Self.width(open.tag["width"] ?? open.tag.style("width")), height: Self.points(open.tag["height"] ?? open.tag.style("height")), medium: open.tag.name == "audio" ? .audio : .video, poster: open.tag["poster"]))
    }

    static func points(_ s: String?) -> Double? { s.flatMap { $0.hasSuffix("%") ? nil : Double($0.lowercased().replacing("px", with: "").trimmingCharacters(in: .whitespaces)) }.flatMap { $0 > 0 ? $0 : nil } }
    static func width(_ s: String?) -> Prose.Picture.Width? {
        guard let s else { return nil }
        if s.hasSuffix("%") { return Double(s.dropLast()).map { .share(min(1, max(0.02, $0 / 100))) } }
        return points(s).map { .points($0) }
    }
}

extension HTML.Tag {
    func style(_ name: String) -> String? {
        self["style"]?.split(separator: ";").lazy.map { $0.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) } }.first { $0.count == 2 && $0[0].lowercased() == name }?[1]
    }
    var centers: Bool { name == "center" || self["align"]?.lowercased() == "center" || self["align"]?.lowercased() == "middle" || style("text-align")?.lowercased() == "center" }
}

/// Puts blocks together. Every open tag that holds blocks is a frame; closing it hands what it gathered to the one around.
struct Page {
    private enum Kind {
        case plain, quote, heading(Int), list(Bool), item, table, row, cell(head: Bool), code
        var isItem: Bool { if case .item = self { true } else { false } }
        var isCell: Bool { if case .cell = self { true } else { false } }
        var isRow: Bool { if case .row = self { true } else { false } }
        var isList: Bool { if case .list = self { true } else { false } }
        var isTable: Bool { if case .table = self { true } else { false } }
        var isCode: Bool { if case .code = self { true } else { false } }
    }
    private struct Frame {
        var tag: String
        var kind: Kind
        var centered = false
        var blocks: [Prose.Block] = []
        var items: [Prose.Item] = []
        var cells: [[Prose.Inline]] = []
        var head = false
        var rows: [(cells: [[Prose.Inline]], head: Bool)] = []
        var raw = ""
        var language = ""
    }
    private var frames = [Frame(tag: "", kind: .plain)]
    private var run = Run()

    mutating func add(_ blocks: [Prose.Block]) { flush(); frames[frames.count - 1].blocks += blocks }

    mutating func feed(_ raw: String) {
        for token in HTML.read(raw) {
            switch token {
            case let .text(t):
                if frames.last!.kind.isCode { frames[frames.count - 1].raw += HTML.plain(t) } else {
                    // between the rows of a table there is only the way the source is laid out
                    if t.allSatisfy(\.isWhitespace), run.out.isEmpty { continue }
                    let words = HTML.plain(HTML.tight(t))
                    run.add(run.out.isEmpty || run.out.last?.text.hasSuffix("\n") == true ? String(words.drop { $0 == " " }) : words)
                }
            case let .tag(t): take(t)
            }
        }
        // a blank line ends a block of HTML and with it the paragraph
        if !frames.last!.kind.isCode { flush() }
    }

    mutating func finish() -> [Prose.Block] {
        flush()
        while frames.count > 1 { pop() }
        return frames[0].blocks
    }

    private mutating func take(_ t: HTML.Tag) {
        if frames.last!.kind.isCode, !(t.closes && t.name == "pre") {
            if t.name == "code", let c = t["class"]?.split(separator: " ").first(where: { $0.hasPrefix("language-") }) { frames[frames.count - 1].language = String(c.dropFirst(9)) }
            return
        }
        if run.take(t) { return }
        if t.closes {
            guard let i = frames.lastIndex(where: { $0.tag == t.name }), i > 0 else { flush(); return }
            while frames.count > i { pop() }
            return
        }
        switch t.name {
        case "hr": add([.rule])
        case "h1", "h2", "h3", "h4", "h5", "h6": push(t, .heading(Int(t.name.dropFirst())!))
        case "ul", "ol": push(t, .list(t.name == "ol"))
        case "li":
            close(above: \.isList, if: \.isItem)
            push(t, .item)
        case "table": push(t, .table)
        case "tr":
            close(above: \.isTable, if: \.isRow)
            push(t, .row)
        case "td", "th":
            close(above: \.isRow, if: \.isCell)
            push(t, .cell(head: t.name == "th"))
        case "thead", "tbody", "tfoot", "caption", "colgroup", "col": break
        case "pre": push(t, .code)
        case "blockquote": push(t, .quote)
        case "p", "div", "center", "section", "header", "footer", "article", "main", "nav", "aside", "figure", "figcaption", "dl", "dt", "dd", "address", "form": push(t, .plain)
        default: break
        }
    }

    private mutating func push(_ t: HTML.Tag, _ kind: Kind) { flush(); frames.append(Frame(tag: t.name, kind: kind, centered: t.centers)) }

    /// `<li>`, `<tr>` and `<td>` are often left open: the next one closes them.
    private mutating func close(above: (Kind) -> Bool, if open: (Kind) -> Bool) {
        guard let base = frames.lastIndex(where: { above($0.kind) }), let i = frames[base...].firstIndex(where: { open($0.kind) }) else { return }
        while frames.count > i { pop() }
    }

    private mutating func flush() {
        run.roll()
        var words = run.out
        run.out = []
        while let last = words.last, last.picture == nil, last.text.allSatisfy(\.isWhitespace) { words.removeLast() }
        while let first = words.first, first.picture == nil, first.text.allSatisfy(\.isWhitespace) { words.removeFirst() }
        guard !words.isEmpty else { return }
        words = Reader.settled(words)
        if case let .heading(level) = frames.last!.kind { frames[frames.count - 1].blocks.append(.heading(level, words)) } else { frames[frames.count - 1].blocks.append(.paragraph(words)) }
    }

    private mutating func pop() {
        flush()
        let f = frames.removeLast()
        let top = frames.count - 1
        var made: [Prose.Block]
        switch f.kind {
        case .plain, .heading: made = f.blocks
        case .quote: made = f.blocks.isEmpty ? [] : [.quote(f.blocks)]
        case .code:
            let text = f.raw.trimmingCharacters(in: .newlines)
            made = text.isEmpty ? [] : [.code(language: f.language, text: text)]
        case let .list(ordered):
            let items = f.items.enumerated().map { n, i in Prose.Item(marker: ordered ? .number(n + 1) : .dot, blocks: i.blocks, task: nil) }
            made = items.isEmpty ? f.blocks : [.list(items)] + f.blocks
        case .item:
            // an item outside of a list
            guard frames[top].kind.isList else { made = [.list([Prose.Item(marker: .dot, blocks: f.blocks, task: nil)])]; break }
            frames[top].items.append(Prose.Item(marker: .dot, blocks: f.blocks, task: nil))
            return
        case let .cell(head):
            guard frames[top].kind.isRow else { made = f.blocks; break }
            frames[top].cells.append(Self.line(f.blocks))
            frames[top].head = frames[top].head || head
            return
        case .row:
            guard frames[top].kind.isTable else { made = f.cells.filter { !$0.isEmpty }.map { .paragraph($0) }; break }
            if !f.cells.isEmpty { frames[top].rows.append((f.cells, f.head)) }
            return
        case .table:
            let wide = f.rows.map(\.cells.count).max() ?? 0
            let head = f.rows.first?.head == true ? f.rows[0].cells : []
            let rows = f.rows.dropFirst(head.isEmpty ? 0 : 1).map { r in r.cells + Array(repeating: [], count: wide - r.cells.count) }
            // a table with one cell only puts a frame around what is in it
            made = wide == 0 ? f.blocks : wide == 1 ? f.rows.flatMap(\.cells).filter { !$0.isEmpty }.map { .paragraph($0) }
                : [.table(columns: Array(repeating: f.centered ? .center : .leading, count: wide), head: head.isEmpty ? [] : head + Array(repeating: [], count: wide - head.count), rows: Array(rows))]
        }
        if f.centered, !made.isEmpty, !f.kind.isTable { made = [.centered(made)] }
        frames[top].blocks += made
    }

    /// What is in a cell as one line: its paragraphs under each other.
    private static func line(_ blocks: [Prose.Block]) -> [Prose.Inline] {
        var out: [Prose.Inline] = []
        func put(_ words: [Prose.Inline]) { if !out.isEmpty, !words.isEmpty { out.append(Prose.Inline("\n")) }; out += words }
        func walk(_ blocks: [Prose.Block]) {
            for b in blocks {
                switch b {
                case let .paragraph(i): put(i)
                case let .heading(_, i, _): put(i.map { var c = $0; c.marks.insert(.bold); return c })
                case let .centered(b), let .quote(b), let .details(_, b), let .alert(_, _, b): walk(b)
                case let .list(items): for i in items { put([Prose.Inline("• ")]); let n = out.count; walk(i.blocks); if out.count > n, out[n].text == "\n" { out.remove(at: n) } }
                case let .code(_, text): put([Prose.Inline(text, .code)])
                case let .formula(text): put([Prose.Inline(text, .formula)])
                case .table, .contents, .rule: break
                }
            }
        }
        walk(blocks)
        return out
    }
}
