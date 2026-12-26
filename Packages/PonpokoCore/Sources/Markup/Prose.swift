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
        case picture(source: String, about: String, link: String?)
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
        /// Not text but a picture inside a line.
        public var picture: String?

        public init(_ text: String, _ marks: Marks = [], link: String? = nil, reference: Reference? = nil, picture: String? = nil) {
            self.text = text
            self.marks = marks
            self.link = link
            self.reference = reference
            self.picture = picture
        }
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
        func flat(_ b: Block) -> String {
            switch b {
            case let .heading(_, i), let .paragraph(i): i.map(\.text).joined()
            case let .list(items): items.flatMap(\.blocks).map(flat).joined(separator: " ")
            case let .quote(b), let .details(_, b), let .alert(_, _, b): b.map(flat).joined(separator: " ")
            default: ""
            }
        }
        let text = Prose(String(source.prefix(most * 6))).blocks.map(flat).filter { !$0.isEmpty }.joined(separator: " ")
        return String(text.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(most))
    }
}

private struct Reader {
    var tasks = 0

    mutating func read(_ source: String) -> [Prose.Block] {
        var out: [Prose.Block] = []
        // `<details>` holds Markdown, and CommonMark sees only HTML there: it is cut out first
        for piece in Self.folds(source) {
            switch piece {
            case let .text(t): out += blocks(Document(parsing: t, options: [.disableSmartOpts]).children)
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
        var out: [Prose.Block] = []
        for c in children { if let b = block(c) { out += b } }
        return out
    }

    mutating func block(_ m: any Markup) -> [Prose.Block]? {
        switch m {
        case let h as Heading: return [.heading(h.level, inlines(h.children))]
        case let p as Paragraph: return paragraph(p)
        case let c as CodeBlock:
            let text = c.code.hasSuffix("\n") ? String(c.code.dropLast()) : c.code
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
        case let h as HTMLBlock: return html(h.rawHTML)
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

    /// A paragraph that is only pictures shows them whole; the rest stays a line of text.
    private mutating func paragraph(_ p: Paragraph) -> [Prose.Block] {
        let all = inlines(p.children)
        let solid = all.filter { $0.picture != nil || !$0.text.allSatisfy(\.isWhitespace) }
        if !solid.isEmpty, solid.allSatisfy({ $0.picture != nil }) { return solid.map { .picture(source: $0.picture!, about: $0.text, link: $0.link) } }
        return [.paragraph(all)]
    }

    /// Of raw HTML only what READMEs are full of is read: pictures, line breaks, headings, links. Tags are dropped, the words stay.
    private mutating func html(_ raw: String) -> [Prose.Block] {
        var out: [Prose.Block] = []
        let text = raw.replacing(/(?s)<!--.*?-->/, with: "").replacing(/(?is)<(script|style)[^>]*>.*?<\/\1>/, with: "")
        for m in text.matches(of: /(?i)<img\s[^>]*?src\s*=\s*["']([^"']+)["'][^>]*>/) {
            let about = m.0.firstMatch(of: /(?i)alt\s*=\s*["']([^"']*)["']/).map { String($0.1) } ?? ""
            out.append(.picture(source: String(m.1), about: about, link: nil))
        }
        let words = text.replacing(/(?i)<br\s*\/?>/, with: "\n").replacing(/<[^>]+>/, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !words.isEmpty { out.append(.paragraph(Self.plain(Self.unescaped(words), [], nil))) }
        return out
    }

    private static func unescaped(_ s: String) -> String {
        s.replacing("&lt;", with: "<").replacing("&gt;", with: ">").replacing("&quot;", with: "\"").replacing("&nbsp;", with: "\u{A0}").replacing("&amp;", with: "&")
    }

    // MARK: inside a line

    private func inlines(_ children: MarkupChildren, soft: String = " ") -> [Prose.Inline] {
        var out: [Prose.Inline] = []
        var tags: Prose.Inline.Marks = []
        for c in children { walk(c, [], nil, soft, &tags, &out) }
        // neighbours that look the same become one
        var joined: [Prose.Inline] = []
        for i in out {
            if let last = joined.last, last.marks == i.marks, last.link == i.link, last.reference == nil, i.reference == nil, last.picture == nil, i.picture == nil {
                joined[joined.count - 1].text += i.text
            } else { joined.append(i) }
        }
        for i in joined.indices where joined[i].marks.isDisjoint(with: [.code, .formula]) && joined[i].picture == nil { joined[i].text = Emoji.shown(joined[i].text) }
        return joined.flatMap { $0.reference == nil && $0.picture == nil && $0.link == nil && !$0.marks.contains(.code) && !$0.marks.contains(.formula) ? Self.plain($0.text, $0.marks, nil) : [$0] }
    }

    private func walk(_ m: any Markup, _ marks: Prose.Inline.Marks, _ link: String?, _ soft: String, _ tags: inout Prose.Inline.Marks, _ out: inout [Prose.Inline]) {
        switch m {
        case let t as Text: out.append(.init(t.string, marks.union(tags), link: link))
        case let c as InlineCode: out.append(.init(c.code, marks.union(.code), link: link))
        case is SoftBreak: out.append(.init(soft, marks.union(tags), link: link))
        case is LineBreak: out.append(.init("\n", marks.union(tags), link: link))
        case let i as Image: out.append(.init(i.plainText, marks, link: link, picture: i.source ?? ""))
        case let h as InlineHTML:
            switch h.rawHTML.lowercased().filter({ !$0.isWhitespace }) {
            case "<br>", "<br/>": out.append(.init("\n", marks, link: link))
            case "<kbd>": tags.insert(.key)
            case "</kbd>": tags.remove(.key)
            case "<b>", "<strong>": tags.insert(.bold)
            case "</b>", "</strong>": tags.remove(.bold)
            case "<i>", "<em>": tags.insert(.italic)
            case "</i>", "</em>": tags.remove(.italic)
            case "<code>": tags.insert(.code)
            case "</code>": tags.remove(.code)
            default: break
            }
        default:
            var next = marks
            var to = link
            if m is Strong { next.insert(.bold) }
            if m is Emphasis { next.insert(.italic) }
            if m is Strikethrough { next.insert(.struck) }
            if let l = m as? Link { to = l.destination }
            for c in m.children { walk(c, next, to, soft, &tags, &out) }
        }
    }

    private static func reference(_ text: Substring, _ marks: Prose.Inline.Marks, _ sign: Substring?, _ name: String, _ project: Substring?) -> Prose.Inline? {
        guard let kind = sign?.first.flatMap(Prose.Reference.Kind.init(rawValue:)) else { return nil }
        return Prose.Inline(String(text), marks, reference: Prose.Reference(kind: kind, project: project.map(String.init), name: name))
    }

    /// Plain words: addresses, short references and `$formula$` in them become what they are.
    static func plain(_ s: String, _ marks: Prose.Inline.Marks, _ link: String?) -> [Prose.Inline] {
        var out: [Prose.Inline] = []
        var from = s.startIndex
        let found = /(?<url>https?:\/\/[^\s<>"'`]+)|(?:(?<project>[A-Za-z0-9_][\w.\-]*(?:\/[\w.\-]+)+|[A-Za-z0-9_][\w.\-]*(?=[#!&]\d))?(?<sign>[#!&])(?<number>\d+)\b|@(?<person>[A-Za-z0-9_](?:[\w.\-\/]*[A-Za-z0-9_])?)|(?<mark>[~%])(?:"(?<quoted>[^"\n]+)"|(?<bare>[A-Za-z_](?:[\w\-.:?&]*[\w])?))|\$`(?<formula>[^`\n]+)`\$|\$(?<short>[^\s$](?:[^$\n]*[^\s$\\])?)\$(?!\d))/
            .asciiOnlyWordCharacters(false)
        for m in s.matches(of: found) {
            let o = m.output
            var piece: Prose.Inline?
            var end = m.range.upperBound
            // the sign must not follow a letter or a slash: an e-mail and a path are not references
            if o.url == nil, m.range.lowerBound > s.startIndex {
                let before = s[s.index(before: m.range.lowerBound)]
                if before.isLetter || before.isNumber || "_/@#!&~%$".contains(before) { continue }
            }
            if let u = o.url {
                // a full stop or a bracket after an address belongs to the sentence
                var address = u
                while let c = address.last, ".,;:!?)]*_".contains(c), !(c == ")" && address.contains("(")) { address = address.dropLast() }
                end = address.endIndex
                piece = Prose.Inline(String(address), marks, link: String(address))
            } else if let n = o.number {
                piece = reference(m.0, marks, o.sign, String(n), o.project)
            } else if let p = o.person {
                piece = reference(m.0, marks, "@", String(p), nil)
            } else if let name = o.quoted ?? o.bare {
                piece = reference(m.0, marks, o.mark, String(name), nil)
            } else if let f = o.formula ?? o.short {
                piece = Prose.Inline(String(f), marks.union(.formula))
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
