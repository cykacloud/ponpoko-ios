import Foundation
import Markdown

/// GitLab's Markdown as a tree a screen can draw: what CommonMark has, tables, task lists, alerts, folded parts, and
/// links to people, issues and merge requests written the short way.
public struct Prose: Sendable, Hashable {
    public indirect enum Block: Sendable, Hashable {
        case heading(Int, [Inline])
        case paragraph([Inline])
        case code(language: String, text: String)
        case list([Item])
        case quote([Block])
        case alert(Alert, title: String?, [Block])
        case table(columns: [Side], head: [[Inline]], rows: [[[Inline]]])
        case details(summary: String, [Block])
        case centered([Block])
        case formula(String)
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
        }
        public var text: String
        public var marks: Marks = []
        public var link: String?
        public var reference: Reference?
        /// Not text but a picture inside a line; the text is what it shows.
        public var picture: Picture?

        public init(_ text: String, _ marks: Marks = [], link: String? = nil, reference: Reference? = nil, picture: Picture? = nil) {
            self.text = text
            self.marks = marks
            self.link = link
            self.reference = reference
            self.picture = picture
        }
    }

    public struct Picture: Sendable, Hashable {
        public enum Width: Sendable, Hashable { case points(Double), share(Double) }
        public var source: String
        /// The same picture for a dark screen, when a `<picture>` has one.
        public var dark: String?
        public var width: Width?
        public var height: Double?
        public init(_ source: String, dark: String? = nil, width: Width? = nil, height: Double? = nil) { self.source = source; self.dark = dark; self.width = width; self.height = height }
    }

    /// `@mira`, `#12`, `team/app!34`, `~bug`, `%"1.0"`, `&5`
    public struct Reference: Sendable, Hashable {
        public enum Kind: Character, Sendable, Hashable { case person = "@", issue = "#", mergeRequest = "!", label = "~", milestone = "%", epic = "&", snippet = "$" }
        public var kind: Kind
        /// The project written before the sign; nil means this one.
        public var project: String?
        public var name: String
    }

    public var blocks: [Block]
    public var tasks: Int

    public init(_ source: String) {
        var reader = Reader()
        blocks = reader.read(source)
        tasks = reader.tasks
    }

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
            guard fence == nil, let m = line.firstMatch(of: /^([\s>]*(?:[-*+]|\d+[.)])\s+(?:(?:[-*+]|\d+[.)])\s+)*)\[([ xX])\](?=\s)/) else { return String(line) }
            n += 1
            guard n == task else { return String(line) }
            return m.1 + "[\(on ? "x" : " ")]" + line[m.range.upperBound...]
        }
        return lines.joined(separator: "\n")
    }

    /// The first words, for a row in a list.
    public static func summary(_ source: String, most: Int = 200) -> String {
        func words(_ i: [Inline]) -> String { i.filter { $0.picture == nil }.map(\.text).joined().trimmingCharacters(in: .whitespaces) }
        func flat(_ b: Block) -> String {
            switch b {
            // a title and what follows it, and the lines of a list, don't run into one another
            case let .heading(_, i): let title = words(i); return title.isEmpty || title.last?.isPunctuation == true ? title : title + ":"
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
            return words.allSatisfy { $0.picture == nil && $0.text.allSatisfy(\.isWhitespace) } ? [] : [.paragraph(words)]
        case let c as CodeBlock:
            let code = Dollars.back(c.code), text = code.hasSuffix("\n") ? String(code.dropLast()) : code
            let language = c.language?.split(whereSeparator: { $0 == " " || $0 == ":" || $0 == "{" }).first.map(String.init) ?? ""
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
        return Self.settled(run.out)
    }

    /// Neighbours that look the same become one, and addresses and references in plain words become links.
    static func settled(_ out: [Prose.Inline]) -> [Prose.Inline] {
        var joined: [Prose.Inline] = []
        for i in out {
            if let last = joined.last, last.marks == i.marks, last.link == i.link, last.reference == nil, i.reference == nil, last.picture == nil, i.picture == nil {
                joined[joined.count - 1].text += i.text
            } else { joined.append(i) }
        }
        for i in joined.indices where joined[i].marks.isDisjoint(with: [.code, .formula]) && joined[i].picture == nil { joined[i].text = Emoji.shown(joined[i].text) }
        return joined.flatMap { $0.reference == nil && $0.picture == nil && $0.link == nil && !$0.marks.contains(.code) && !$0.marks.contains(.formula) ? plain($0.text, $0.marks, nil) : [$0] }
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

    private static func reference(_ text: Substring, _ marks: Prose.Inline.Marks, _ sign: Substring?, _ name: String, _ project: Substring?) -> Prose.Inline? {
        guard let kind = sign?.first.flatMap(Prose.Reference.Kind.init(rawValue:)) else { return nil }
        return Prose.Inline(String(text), marks, reference: Prose.Reference(kind: kind, project: project.map(String.init), name: name))
    }

    /// Plain words: addresses, short references and hidden formulas in them become what they are.
    static func plain(_ s: String, _ marks: Prose.Inline.Marks, _ link: String?) -> [Prose.Inline] {
        var out: [Prose.Inline] = []
        var from = s.startIndex
        let found = /(?<url>https?:\/\/[^\s<>"'`]+)|(?:(?<project>[A-Za-z0-9_][\w.\-]*(?:\/[\w.\-]+)+|[A-Za-z0-9_][\w.\-]*(?=[#!&]\d))?(?<sign>[#!&])(?<number>\d+)\b|@(?<person>[A-Za-z0-9_](?:[\w.\-\/]*[A-Za-z0-9_])?)|(?<mark>[~%])(?:"(?<quoted>[^"\n]+)"|(?<bare>[A-Za-z_](?:[\w\-.:?&]*[\w])?))|\u{E000}(?<formula>[^\u{E001}]+)\u{E001})/
            .asciiOnlyWordCharacters(false)
        for m in s.matches(of: found) {
            let o = m.output
            var piece: Prose.Inline?
            var end = m.range.upperBound
            // the sign must not follow a letter or a slash: an e-mail and a path are not references
            if o.url == nil, o.formula == nil, m.range.lowerBound > s.startIndex {
                let before = s[s.index(before: m.range.lowerBound)]
                if before.isLetter || before.isNumber || "_/@#!&~%$".contains(before) { continue }
            }
            if let u = o.url {
                // a full stop or a bracket after an address belongs to the sentence
                var address = u
                while let c = address.last, ".,;:!?)]*_".contains(c), !(c == ")" && address.contains("(")) { address = address.dropLast() }
                end = address.endIndex
                let whole = Dollars.back(String(address))
                piece = Prose.Inline(whole, marks, link: whole)
            } else if let n = o.number {
                piece = reference(m.0, marks, o.sign, String(n), o.project)
            } else if let p = o.person {
                piece = reference(m.0, marks, "@", String(p), nil)
            } else if let name = o.quoted ?? o.bare {
                piece = reference(m.0, marks, o.mark, String(name), nil)
            } else if let f = o.formula {
                piece = Prose.Inline(Dollars.formula(f), marks.union(.formula))
            }
            guard let piece else { continue }
            if from < m.range.lowerBound { out.append(.init(String(s[from..<m.range.lowerBound]), marks, link: link)) }
            out.append(piece)
            from = end
        }
        if from < s.endIndex { out.append(.init(String(s[from...]), marks, link: link)) }
        return out
    }
}
