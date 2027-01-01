import Foundation
import Markdown

/// GitLab's Markdown as a tree a screen can draw: what CommonMark has, tables, task lists, alerts, folded parts, footnotes,
/// films, and links to people, issues and merge requests written the short way.
public struct Prose: Sendable, Hashable {
    public indirect enum Block: Sendable, Hashable {
        /// `anchor` is what a link to it says after `#`.
        case heading(Int, [Inline], anchor: String = "")
        case paragraph([Inline])
        case code(language: String, text: String)
        case list([Item])
        case quote([Block])
        case alert(Alert, title: String?, [Block])
        case table(columns: [Side], head: [[Inline]], rows: [[[Inline]]])
        case details(summary: String, [Block])
        case centered([Block])
        case formula(String)
        /// `[[_TOC_]]`: the list of headings stands here.
        case contents
        case rule
    }

    public enum Side: Sendable, Hashable { case leading, center, trailing }
    public enum Alert: String, Sendable, Hashable, CaseIterable { case note, tip, important, caution, warning }

    public struct Item: Sendable, Hashable {
        public enum Marker: Sendable, Hashable { case dot, number(Int), box(Bool) }
        public var marker: Marker
        public var blocks: [Block]
        /// Which task of the whole text this is, counting from one: ticking it changes that `[ ]` in the source.
        public var task: Int?
    }

    public struct Inline: Sendable, Hashable {
        public struct Marks: OptionSet, Sendable, Hashable {
            public let rawValue: Int
            public init(rawValue: Int) { self.rawValue = rawValue }
            public static let bold = Marks(rawValue: 1), italic = Marks(rawValue: 2), struck = Marks(rawValue: 4), code = Marks(rawValue: 8), formula = Marks(rawValue: 16), key = Marks(rawValue: 32)
            /// H₂O and m², and what `{+ … +}` and `{- … -}` say was added and taken away.
            public static let low = Marks(rawValue: 64), high = Marks(rawValue: 128), added = Marks(rawValue: 256), removed = Marks(rawValue: 512)
        }
        public var text: String
        public var marks: Marks = []
        public var link: String?
        public var reference: Reference?
        /// Not text but a picture inside a line; the text is what it shows.
        public var picture: Picture?
        /// A footnote's number: the text is the same number.
        public var note: Int?
        /// `:name:` that is no emoji everybody has: the group may have a picture for it.
        public var emoji: String?
        /// The colour a piece of code names.
        public var shade: Shade? { marks.contains(.code) ? Shade(text) : nil }

        public init(_ text: String, _ marks: Marks = [], link: String? = nil, reference: Reference? = nil, picture: Picture? = nil, note: Int? = nil, emoji: String? = nil) {
            self.text = text
            self.marks = marks
            self.link = link
            self.reference = reference
            self.picture = picture
            self.note = note
            self.emoji = emoji
        }
        /// Only words, and not something that stands among them.
        var isPlain: Bool { reference == nil && picture == nil && note == nil && emoji == nil }
    }

    public struct Picture: Sendable, Hashable {
        public enum Width: Sendable, Hashable { case points(Double), share(Double) }
        /// GitLab writes films and sounds the way it writes pictures, and tells them by the end of the name.
        public enum Medium: Sendable, Hashable {
            case picture, video, audio
            public init(_ source: String) {
                let name = source.prefix { $0 != "?" && $0 != "#" }
                self = switch name.split(separator: "/").last?.split(separator: ".").last?.lowercased() {
                case "mp4", "m4v", "mov", "webm", "ogv": .video
                case "mp3", "oga", "ogg", "spx", "wav", "m4a", "flac": .audio
                default: .picture
                }
            }
        }
        public var medium: Medium
        public var source: String
        /// The same picture for a dark screen, when a `<picture>` has one.
        public var dark: String?
        public var width: Width?
        public var height: Double?
        /// What a film shows before it is started.
        public var poster: String?
        public init(_ source: String, dark: String? = nil, width: Width? = nil, height: Double? = nil, medium: Medium? = nil, poster: String? = nil) { self.source = source; self.dark = dark; self.width = width; self.height = height; self.medium = medium ?? Medium(source); self.poster = poster }
    }

    /// `@mira`, `#12`, `team/app!34`, `~bug`, `%"1.0"`, `&5`
    public struct Reference: Sendable, Hashable {
        public enum Kind: Character, Sendable, Hashable { case person = "@", issue = "#", mergeRequest = "!", label = "~", milestone = "%", epic = "&", snippet = "$" }
        public var kind: Kind
        /// The project written before the sign; nil means this one.
        public var project: String?
        public var name: String
    }

    public struct Heading: Sendable, Hashable { public var level: Int; public var text: String; public var anchor: String }

    public var blocks: [Block]
    public var tasks: Int
    /// What the footnotes say: the first is number one.
    public var notes: [[Block]]
    /// The headings that are in sight, for a table of contents.
    public var headings: [Heading]

    public init(_ source: String) {
        var reader = Reader()
        let (text, notes) = Footnotes.taken(source)
        var anchors = Anchors()
        blocks = anchors.put(reader.read(text))
        tasks = reader.tasks
        headings = anchors.headings
        self.notes = notes.map { reader.read($0) }
    }

    /// What a heading of these words is called in links.
    public static func anchor(_ words: String) -> String { Anchors.anchor(words) }

    /// Languages of code that GitLab can draw with a server of its own beside it: PlantUML and everything Kroki knows.
    public static let drawn: Set = ["plantuml", "puml", "actdiag", "blockdiag", "bpmn", "bytefield", "c4plantuml", "d2", "dbml", "diagramsnet", "ditaa", "dot", "erd", "excalidraw", "graphviz", "nomnoml", "nwdiag", "packetdiag", "pikchr", "rackdiag",
                                    "seqdiag", "structurizr", "svgbob", "symbolator", "tikz", "umlet", "vega", "vegalite", "wavedrom", "wireviz"]

    /// The source with its n-th task ticked or not.
    public static func tick(_ source: String, task: Int, _ on: Bool) -> String {
        var n = 0
        var fence: Substring?
        let lines = source.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            let t = line.drop { $0 == " " || $0 == "\t" || $0 == ">" }
            if t.hasPrefix("```") || t.hasPrefix("~~~") {
                if let f = fence { if t.hasPrefix(f) { fence = nil } } else { fence = t.prefix(3) }
                return String(line)
            }
            guard fence == nil, line.utf8.contains(0x5B), let m = line.firstMatch(of: /^([\s>]*(?:[-*+]|\d+[.)])\s+(?:(?:[-*+]|\d+[.)])\s+)*)\[([ xX])\](?=\s)/) else { return String(line) }
            n += 1
            guard n == task else { return String(line) }
            return m.1 + "[\(on ? "x" : " ")]" + line[m.range.upperBound...]
        }
        return lines.joined(separator: "\n")
    }

    /// Only what a person wrote, line by line: for a translator, which would make a mess of code and of marks around words.
    public static func words(_ source: String) -> String {
        func words(_ i: [Inline]) -> String { i.filter { $0.picture == nil && $0.note == nil }.map(\.text).joined().trimmingCharacters(in: .whitespaces) }
        func lines(_ b: Block) -> [String] {
            switch b {
            case let .heading(_, i, _), let .paragraph(i): [words(i)]
            case let .list(items): items.map { "– " + $0.blocks.flatMap(lines).joined(separator: "\n") }
            case let .quote(b), let .centered(b), let .details(_, b), let .alert(_, _, b): b.flatMap(lines)
            default: []
            }
        }
        return Prose(source).blocks.map { lines($0).filter { !$0.isEmpty }.joined(separator: "\n") }.filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    /// The first words, for a row in a list.
    public static func summary(_ source: String, most: Int = 200) -> String {
        func words(_ i: [Inline]) -> String { i.filter { $0.picture == nil && $0.note == nil }.map(\.text).joined().trimmingCharacters(in: .whitespaces) }
        func flat(_ b: Block) -> String {
            switch b {
            // a title and what follows it, and the lines of a list, don't run into one another
            case let .heading(_, i, _): let title = words(i); return title.isEmpty || title.last?.isPunctuation == true ? title : title + ":"
            case let .paragraph(i): return words(i)
            case let .list(items): return items.map { $0.blocks.map(flat).joined(separator: " ") }.filter { !$0.isEmpty }.joined(separator: "; ")
            case let .quote(b), let .centered(b), let .details(_, b), let .alert(_, _, b): return b.map(flat).joined(separator: " ")
            default: return ""
            }
        }
        let text = Prose(String(source.prefix(most * 6))).blocks.map(flat).filter { !$0.isEmpty }.joined(separator: " ")
        let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return String((line.last == ":" ? line.dropLast() : line[...]).prefix(most))
    }
}

/// Gives headings the anchors GitLab gives them: small letters, no signs, dashes for spaces, and a number when there is
/// another one of the same words.
struct Anchors {
    var headings: [Prose.Heading] = []
    private var seen: [String: Int] = [:]
    private var folded = 0

    static func anchor(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        for c in text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().unicodeScalars {
            if c == " " || c == "-" { if out.last != "-" { out.append("-") } } else if c == "_" || c.properties.isAlphabetic || c.properties.numericType != nil || c.properties.generalCategory == .nonspacingMark { out.append(c) }
        }
        return String(out)
    }

    mutating func put(_ blocks: [Prose.Block]) -> [Prose.Block] { blocks.map { put($0) } }
    private mutating func put(_ b: Prose.Block) -> Prose.Block {
        switch b {
        case let .heading(level, words, _):
            let text = words.filter { $0.picture == nil && $0.note == nil }.map(\.text).joined().trimmingCharacters(in: .whitespacesAndNewlines)
            var anchor = Self.anchor(text)
            let n = seen[anchor, default: 0]
            seen[anchor] = n + 1
            if n > 0 { anchor += "-\(n)" }
            if folded == 0, !text.isEmpty { headings.append(Prose.Heading(level: level, text: text, anchor: anchor)) }
            return .heading(level, words, anchor: anchor)
        case let .centered(inside): return .centered(put(inside))
        case let .quote(inside): return .quote(put(inside))
        case let .alert(kind, title, inside): return .alert(kind, title: title, put(inside))
        case let .list(items): return .list(items.map { var i = $0; i.blocks = put(i.blocks); return i })
        case let .details(summary, inside):
            folded += 1
            defer { folded -= 1 }
            return .details(summary: summary, put(inside))
        default: return b
        }
    }
}

struct Reader {
    var tasks = 0

    mutating func read(_ source: String) -> [Prose.Block] {
        var out: [Prose.Block] = []
        // `<details>` holds Markdown, and CommonMark sees only HTML there: it is cut out first
        for piece in Self.folds(source) {
            switch piece {
            case let .text(t): out += blocks(Document(parsing: Dollars.hidden(t), options: [.disableSmartOpts]).children)
            case let .fold(summary, inside): out.append(.details(summary: summary, read(inside)))
            }
        }
        return out
    }

    enum Piece { case text(String), fold(String, String) }

    static func folds(_ source: String) -> [Piece] {
        guard source.range(of: "<details", options: .caseInsensitive) != nil else { return [.text(source)] }
        var out: [Piece] = []
        var rest = source[...]
        while let start = rest.firstMatch(of: /(?i)<details[^>]*>/) {
            var depth = 1
            var at = start.range.upperBound
            var end: Range<Substring.Index>?
            while depth > 0, let tag = rest[at...].firstMatch(of: /(?i)<(\/?)details[^>]*>/) {
                depth += tag.1.isEmpty ? 1 : -1
                at = tag.range.upperBound
                if depth == 0 { end = tag.range }
            }
            out.append(.text(String(rest[..<start.range.lowerBound])))
            var inside = rest[start.range.upperBound..<(end?.lowerBound ?? rest.endIndex)]
            var summary = ""
            if let m = inside.firstMatch(of: /(?is)<summary[^>]*>(.*?)<\/summary>/) {
                summary = String(m.1).replacing(/<[^>]+>/, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
                inside = inside[m.range.upperBound...]
            }
            out.append(.fold(summary, String(inside)))
            rest = rest[(end?.upperBound ?? rest.endIndex)...]
        }
        out.append(.text(String(rest)))
        return out
    }

    mutating func blocks(_ children: MarkupChildren) -> [Prose.Block] {
        // a `<div align="center">` is opened by one block and closed by another, with Markdown between them
        var page = Page()
        for c in children {
            if let h = c as? HTMLBlock { page.feed(Dollars.back(h.rawHTML)) } else if let b = block(c) { page.add(b) }
        }
        return page.finish()
    }

    mutating func block(_ m: any Markup) -> [Prose.Block]? {
        switch m {
        case let h as Heading: return [.heading(h.level, inlines(h.children))]
        case let p as Paragraph:
            let words = inlines(p.children)
            if words.count < 4, ["[[TOC]]", "[[_TOC_]]", "[TOC]"].contains(words.map(\.text).joined().trimmingCharacters(in: .whitespaces)) { return [.contents] }
            return words.allSatisfy { $0.picture == nil && $0.text.allSatisfy(\.isWhitespace) } ? [] : [.paragraph(words)]
        case let c as CodeBlock:
            let code = Dollars.back(c.code), text = code.hasSuffix("\n") ? String(code.dropLast()) : code
            let language = c.language?.split(whereSeparator: { $0 == " " || $0 == ":" || $0 == "{" }).first.map(String.init) ?? ""
            if c.language?.hasPrefix("json:table") == true, let table = JSONTable.read(text) {
                func cell(_ s: String) -> [Prose.Inline] {
                    guard table.markdown, case let .paragraph(words)? = blocks(Document(parsing: s, options: [.disableSmartOpts]).children).first else { return s.isEmpty ? [] : [.init(s)] }
                    return words
                }
                return [.table(columns: table.titles.map { _ in .leading }, head: table.titles.map { [.init($0)] }, rows: table.rows.map { $0.map(cell) })] + (table.caption.map { [.paragraph([.init($0, .italic)])] } ?? [])
            }
            return [language == "math" ? .formula(text) : .code(language: language, text: text)]
        case let l as UnorderedList: return [.list(l.listItems.map { item($0, .dot) })]
        case let l as OrderedList:
            var n = Int(l.startIndex)
            var items: [Prose.Item] = []
            for i in l.listItems { items.append(item(i, .number(n))); n += 1 }
            return [.list(items)]
        case let q as BlockQuote: return [quote(q)]
        case let t as Table:
            return [.table(columns: t.columnAlignments.map { $0 == .center ? .center : $0 == .right ? .trailing : .leading },
                           head: t.head.cells.map { inlines($0.children) }, rows: t.body.rows.map { $0.cells.map { inlines($0.children) } })]
        case is ThematicBreak: return [.rule]
        default: return nil
        }
    }

    private mutating func item(_ i: ListItem, _ marker: Prose.Item.Marker) -> Prose.Item {
        if let box = i.checkbox {
            tasks += 1
            let n = tasks
            return Prose.Item(marker: .box(box == .checked), blocks: blocks(i.children), task: n)
        }
        // the parser misses a task inside a quote or a list in a list, where GitLab has one
        if let p = i.child(at: 0) as? Paragraph, let t = p.child(at: 0) as? Text, let m = t.string.prefixMatch(of: /\[([ xX])\]\s/) {
            tasks += 1
            let n = tasks
            var inside = blocks(i.children)
            if case var .paragraph(words)? = inside.first, !words.isEmpty {
                words[0].text = String(words[0].text.dropFirst(4))
                inside[0] = .paragraph(words)
            }
            return Prose.Item(marker: .box(m.1 != " "), blocks: inside, task: n)
        }
        return Prose.Item(marker: marker, blocks: blocks(i.children))
    }

    /// `> [!WARNING] title`
    private mutating func quote(_ q: BlockQuote) -> Prose.Block {
        var inside = blocks(q.children)
        // the title ends with its line, and a line's end is only a space in an ordinary paragraph
        guard let words = q.child(at: 0) as? Paragraph else { return .quote(inside) }
        let first = inlines(words.children, soft: "\n")
        guard let start = first.first, start.marks.isEmpty,
              let m = first.map(\.text).joined().firstMatch(of: /^\[!(\w+)\][ \t]*([^\n]*)\n?/), let kind = Prose.Alert(rawValue: m.1.lowercased())
        else { return .quote(inside) }
        var skip = String(m.0).count
        let rest = first.compactMap { i -> Prose.Inline? in
            var copy = i
            copy.text = String(i.text.dropFirst(skip)).replacing("\n", with: " ")
            skip -= min(skip, i.text.count)
            return copy.text.isEmpty ? nil : copy
        }
        if rest.isEmpty { inside.removeFirst() } else { inside[0] = .paragraph(rest) }
        return .alert(kind, title: m.2.isEmpty ? nil : String(m.2), inside)
    }

    // MARK: inside a line

    private func inlines(_ children: MarkupChildren, soft: String = " ") -> [Prose.Inline] {
        var run = Run()
        for c in children { walk(c, [], nil, soft, &run) }
        run.roll()
        return Self.settled(run.out)
    }

    /// Neighbours that look the same become one, and addresses and references in plain words become links.
    static func settled(_ out: [Prose.Inline]) -> [Prose.Inline] {
        var joined: [Prose.Inline] = []
        for i in out {
            if let last = joined.last, last.marks == i.marks, last.link == i.link, last.isPlain, i.isPlain {
                joined[joined.count - 1].text += i.text
            } else if let picture = joined.last?.picture, i.isPlain, let m = i.text.prefixMatch(of: /\{\s*((?:width|height)=[^}\n]*)\}/) {
                // `![shot](a.png){width=600 height=400}`: GitLab writes the size itself when a picture is pasted
                var sized = picture
                for part in m.1.split(separator: " ") {
                    let pair = part.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: ["\"", "'"]) }
                    if pair.first == "width" { sized.width = Run.width(pair.last) } else if pair.first == "height" { sized.height = Run.points(pair.last) }
                }
                joined[joined.count - 1].picture = sized
                var rest = i
                rest.text = String(i.text[m.range.upperBound...])
                if !rest.text.isEmpty { joined.append(rest) }
            } else { joined.append(i) }
        }
        for i in joined.indices where joined[i].marks.isDisjoint(with: [.code, .formula]) && joined[i].picture == nil { joined[i].text = Emoji.shown(joined[i].text) }
        return joined.flatMap { $0.isPlain && $0.link == nil && !$0.marks.contains(.code) && !$0.marks.contains(.formula) ? plain($0.text, $0.marks, nil) : [$0] }
    }

    private func walk(_ m: any Markup, _ marks: Prose.Inline.Marks, _ link: String?, _ soft: String, _ run: inout Run) {
        switch m {
        case let t as Text: run.add(link == nil ? t.string : Dollars.back(t.string), marks, link)
        case let c as InlineCode: run.add(Dollars.back(c.code), marks.union(.code), link)
        case is SoftBreak: run.add(soft, marks, link)
        case is LineBreak: run.add("\n", marks, link)
        case let i as Image: run.add(Dollars.back(i.plainText), marks, link, picture: Prose.Picture(Dollars.back(i.source ?? "")))
        case let h as InlineHTML: for t in HTML.read(Dollars.back(h.rawHTML)) { if case let .tag(tag) = t { run.take(tag) } }
        default:
            var next = marks
            var to = link
            if m is Strong { next.insert(.bold) }
            if m is Emphasis { next.insert(.italic) }
            if m is Strikethrough { next.insert(.struck) }
            if let l = m as? Link { to = l.destination.map(Dollars.back) }
            for c in m.children { walk(c, next, to, soft, &run) }
        }
    }

    /// Plain words: addresses, short references and hidden formulas in them become what they are.
    static func plain(_ s: String, _ marks: Prose.Inline.Marks, _ link: String?) -> [Prose.Inline] {
        // most words have nothing of the kind, and this is asked of every paragraph
        guard s.utf8.contains(where: { $0 == 35 || $0 == 33 || $0 == 38 || $0 == 64 || $0 == 126 || $0 == 37 || $0 == 58 || $0 == 91 || $0 == 123 || $0 == 0xEE }) else { return s.isEmpty ? [] : [.init(s, marks, link: link)] }
        var out: [Prose.Inline] = []
        let c = Array(s.unicodeScalars)
        var from = 0, i = 0
        func text(_ r: Range<Int>) -> String { var v = String.UnicodeScalarView(); v.append(contentsOf: c[r]); return String(v) }
        func put(_ piece: Prose.Inline, _ r: Range<Int>) {
            if from < r.lowerBound { out.append(.init(text(from..<r.lowerBound), marks, link: link)) }
            out.append(piece)
            from = r.upperBound
            i = r.upperBound
        }
        /// The sign must not follow a letter or a slash: an e-mail and a path are not references.
        func stands(_ at: Int) -> Bool { at == 0 || !(Self.isWord(c[at - 1]) || "/@#!&~%$".unicodeScalars.contains(c[at - 1])) }
        while i < c.count {
            switch c[i] {
            case "h":
                guard let end = Self.address(c, i) else { i += 1; continue }
                let whole = Dollars.back(text(i..<end))
                put(Prose.Inline(whole, marks, link: whole), i..<end)
            case "#", "!", "&":
                var end = i + 1
                while end < c.count, Self.isDigit(c[end]) { end += 1 }
                guard end > i + 1, end == c.count || !Self.isWord(c[end]) else { i += 1; continue }
                let start = Self.project(c, before: i, notBefore: from)
                guard stands(start), let kind = Prose.Reference.Kind(rawValue: Character(c[i])) else { i = end; continue }
                put(Prose.Inline(text(start..<end), marks, reference: Prose.Reference(kind: kind, project: start < i ? text(start..<i) : nil, name: text(i + 1..<end))), start..<end)
            case "@":
                guard let end = Self.name(c, i + 1, more: "-./"), stands(i) else { i += 1; continue }
                put(Prose.Inline(text(i..<end), marks, reference: Prose.Reference(kind: .person, project: nil, name: text(i + 1..<end))), i..<end)
            case "~", "%":
                guard stands(i), i + 1 < c.count, let kind = Prose.Reference.Kind(rawValue: Character(c[i])) else { i += 1; continue }
                if c[i + 1] == "\"" {
                    guard let end = c[(i + 2)...].firstIndex(where: { $0 == "\"" || $0 == "\n" }), c[end] == "\"", end > i + 2 else { i += 1; continue }
                    put(Prose.Inline(text(i..<end + 1), marks, reference: Prose.Reference(kind: kind, project: nil, name: text(i + 2..<end))), i..<end + 1)
                } else {
                    guard !Self.isDigit(c[i + 1]), let end = Self.name(c, i + 1, more: "-.:?&", ascii: false) else { i += 1; continue }
                    put(Prose.Inline(text(i..<end), marks, reference: Prose.Reference(kind: kind, project: nil, name: text(i + 1..<end))), i..<end)
                }
            case ":":
                // `:compass:` and not `10:30:45`
                var end = i + 1
                while end < c.count, c[end].value >= 97 && c[end].value <= 122 || Self.isDigit(c[end]) || c[end] == "_" || c[end] == "-" || c[end] == "+" { end += 1 }
                guard end > i + 1, end < c.count, c[end] == ":", i == 0 || !Self.isWord(c[i - 1]) && c[i - 1] != ":", end + 1 == c.count || !Self.isWord(c[end + 1]) else { i = max(i + 1, end); continue }
                put(Prose.Inline(text(i..<end + 1), marks, link: link, emoji: text(i + 1..<end)), i..<end + 1)
            case "{", "[":
                // `{+ added +}`, `[- taken away -]`
                guard i + 1 < c.count, c[i + 1] == "+" || c[i + 1] == "-", let end = c[(i + 2)...].firstIndex(where: { $0 == (c[i] == "{" ? "}" : "]") || $0 == "\n" }), end > i + 3, c[end] != "\n", c[end - 1] == c[i + 1] else { i += 1; continue }
                put(Prose.Inline(text(i + 2..<end - 1).trimmingCharacters(in: .whitespaces), marks.union(c[i + 1] == "+" ? .added : .removed), link: link), i..<end + 1)
            case "\u{E002}":
                guard let end = c[i...].firstIndex(of: "\u{E003}"), let n = Int(text(i + 1..<end)) else { i += 1; continue }
                put(Prose.Inline(String(n), [], note: n), i..<end + 1)
            case "\u{E000}":
                guard let end = c[i...].firstIndex(of: "\u{E001}"), end > i + 1 else { i += 1; continue }
                put(Prose.Inline(Dollars.formula(text(i + 1..<end)[...]), marks.union(.formula)), i..<end + 1)
            default: i += 1
            }
        }
        if from < c.count { out.append(.init(text(from..<c.count), marks, link: link)) }
        return out
    }

    private static func isDigit(_ c: Unicode.Scalar) -> Bool { c.value >= 48 && c.value <= 57 }
    private static func isLatin(_ c: Unicode.Scalar) -> Bool { let v = c.value; return v >= 48 && v <= 57 || v >= 65 && v <= 90 || v >= 97 && v <= 122 || v == 95 }
    private static func isWord(_ c: Unicode.Scalar) -> Bool { c.isASCII ? isLatin(c) : c.properties.isAlphabetic || c.properties.numericType != nil || c.properties.generalCategory == .nonspacingMark }

    /// Where an address that starts here ends. A full stop or a bracket after it belongs to the sentence.
    private static func address(_ c: [Unicode.Scalar], _ i: Int) -> Int? {
        let https = Array("https://".unicodeScalars), http = Array("http://".unicodeScalars)
        guard let head = c[i...].starts(with: https) ? https.count : c[i...].starts(with: http) ? http.count : nil else { return nil }
        var end = i + head
        while end < c.count, !c[end].properties.isWhitespace, !"<>\"'`".unicodeScalars.contains(c[end]) { end += 1 }
        guard end > i + head else { return nil }
        while end > i + head, ".,;:!?)]*_".unicodeScalars.contains(c[end - 1]), !(c[end - 1] == ")" && c[i..<end].contains("(")) { end -= 1 }
        return end
    }

    /// Where a name that starts here ends: it may have `more` in it, and not at its end.
    private static func name(_ c: [Unicode.Scalar], _ i: Int, more: String, ascii: Bool = true) -> Int? {
        guard i < c.count, isLatin(c[i]) else { return nil }
        var end = i, last = i
        let more = more.unicodeScalars
        while end < c.count, isWord(c[end]) || more.contains(c[end]) { if ascii ? isLatin(c[end]) : isWord(c[end]) { last = end }; end += 1 }
        return last + 1
    }

    /// Where the path of a project that a sign ends starts: `hoshi/planetarium` of `hoshi/planetarium#12`. The sign's own place when there is none.
    private static func project(_ c: [Unicode.Scalar], before sign: Int, notBefore: Int) -> Int {
        var start = sign
        while start > notBefore, isWord(c[start - 1]) || c[start - 1] == "." || c[start - 1] == "-" || c[start - 1] == "/" && start < sign && c[start] != "/" { start -= 1 }
        while start < sign, !isLatin(c[start]) { start += 1 }
        return start
    }
}
