import Design
import Markup
import SwiftUI
import Texts
import UIKit

/// Code as coloured lines. The work is done off the main thread.
public nonisolated enum Paint {
    /// A tab is four spaces wide: a text view would put it on stops of its own.
    public static func flat(_ s: String) -> String { s.contains("\t") ? s.replacing("\t", with: "    ") : s }

    public static func lines(_ texts: [String], lang: String, theme: CodeTheme) -> [AttributedString] {
        let whole = texts.joined(separator: "\n")
        // past this a file is data, not something to read by colours
        let spans = whole.utf16.count < 400_000 ? Highlight.spans(whole, lang: lang).sorted { $0.range.location < $1.range.location } : []
        var out: [AttributedString] = []
        out.reserveCapacity(texts.count)
        var start = 0, next = 0
        for text in texts {
            let ns = text as NSString, end = start + ns.length
            var line = AttributedString()
            var at = start
            while next < spans.count, NSMaxRange(spans[next].range) <= start { next += 1 }
            var k = next
            while k < spans.count, spans[k].range.location < end {
                let from = max(spans[k].range.location, at), to = min(NSMaxRange(spans[k].range), end)
                if to > from {
                    if from > at { line += AttributedString(ns.substring(with: NSRange(location: at - start, length: from - at))) }
                    var piece = AttributedString(ns.substring(with: NSRange(location: from - start, length: to - from)))
                    piece.foregroundColor = Color(uiColor: theme.color(spans[k].mark))
                    line += piece
                    at = to
                }
                k += 1
            }
            if at < end { line += AttributedString(ns.substring(from: at - start)) }
            out.append(line)
            start = end + 1
        }
        return out
    }

    /// How many letters wide, with the wide ones counted twice.
    public static func width(_ s: String) -> Int { s.unicodeScalars.reduce(0) { $0 + ($1.value > 0x1100 ? 2 : 1) } }

    public static func language(of path: String) -> String {
        let name = (path.split(separator: "/").last.map(String.init) ?? path).lowercased()
        if name.hasPrefix("dockerfile") || name == "makefile" { return "bash" }
        return name.split(separator: ".").last.map(String.init) ?? ""
    }
}

/// The measure of code: one letter's width and one line's height at the chosen size.
public struct CodeMeasure {
    public let font: UIFont
    public let letter: CGFloat
    public let line: CGFloat
    public init() {
        font = Mono.code(Look.shared.codeSize, face: Look.shared.codeFace, ligatures: Look.shared.ligatures)
        letter = ("0" as NSString).size(withAttributes: [.font: font]).width
        line = (font.lineHeight * 1.28).rounded()
    }
}

/// A fenced block inside a text.
public struct CodeBlock: View {
    var text: String
    var language: String
    /// The grammar, when what stands over the code says more than that.
    var paints: String?
    public init(_ text: String, language: String, paints: String? = nil) { self.text = text; self.language = language; self.paints = paints }

    public var body: some View {
        let theme = Look.shared.code
        let lines = text.trimmingCharacters(in: .newlines).split(separator: "\n", omittingEmptySubsequences: false).map { Paint.flat(String($0)) }
        let painted = Paint.lines(Array(lines.prefix(400)), lang: paints ?? language, theme: theme)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.isEmpty ? T.commonCode : language).font(.caption.weight(.medium)).foregroundStyle(theme.dim)
                Spacer()
                CopyButton(text)
            }
            .padding(.leading, 13).padding(.trailing, 5)
            ScrollView(.horizontal, showsIndicators: false) {
                Text(painted.reduce(into: AttributedString()) { $0 += ($0.characters.isEmpty ? $1 : AttributedString("\n") + $1) })
                    .font(Font(CodeMeasure().font)).foregroundStyle(theme.ink).lineSpacing(3).fixedSize()
                    .padding(.horizontal, 13).padding(.bottom, 13)
            }
        }
        .background(theme.paper, in: .rect(cornerRadius: 12, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.border, lineWidth: 0.5) }
        .lit(by: theme)
    }
}

/// Code by itself, from edge to edge: what the settings show.
public struct CodeSample: View {
    var text: String
    var language: String
    public init(_ text: String, language: String) { self.text = text; self.language = language }
    public var body: some View {
        let theme = Look.shared.code, m = CodeMeasure()
        let painted = Paint.lines(text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init), lang: language, theme: theme)
        ScrollView(.horizontal, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(painted.indices, id: \.self) { i in
                    HStack(spacing: 14) { Text(String(i + 1)).foregroundStyle(theme.dim).frame(width: 2 * m.letter, alignment: .trailing); Text(painted[i]).foregroundStyle(theme.ink) }.frame(height: m.line)
                }
            }
            .font(Font(m.font)).fixedSize().padding(16)
        }
        .background(theme.paper)
        .accessibilityElement(children: .ignore).accessibilityLabel(text)
    }
}

/// A whole file. Lines are drawn as they come into view, some at a time.
public struct CodeFileView: View {
    var text: String
    var path: String
    var line: Int?
    var wraps: Bool
    @State private var painted: Painted?

    struct Painted: Sendable { var chunks: [Chunk]; var count: Int; var width: Int }
    struct Chunk: Sendable, Identifiable { var id: Int; var lines: [AttributedString] }
    private struct Key: Hashable { var text: Int; var theme: String }

    public init(_ text: String, path: String, line: Int? = nil, wraps: Bool = Look.shared.codeWraps) { self.text = text; self.path = path; self.line = line; self.wraps = wraps }

    public var body: some View {
        let theme = Look.shared.code
        GeometryReader { g in
            ScrollViewReader { proxy in
                ScrollView(wraps ? .vertical : [.vertical, .horizontal]) {
                    if let painted { lines(painted, theme, wide: g.size.width, tall: g.size.height) }
                }
                // left to itself a view that scrolls both ways opens on the middle of the text
                .defaultScrollAnchor(.topLeading)
                .onChange(of: painted?.count) { if let line, painted != nil { proxy.scrollTo((line - 1) / Self.size, anchor: .top) } }
            }
            .overlay { if painted == nil { ProgressView().controlSize(.large) } }
        }
        .onPaper(theme)
        .task(id: Key(text: text.hashValue, theme: theme.key)) { painted = await Self.paint(text, path: path, theme: theme) }
    }

    private static nonisolated let size = 25

    private func lines(_ painted: Painted, _ theme: CodeTheme, wide: CGFloat, tall: CGFloat) -> some View {
        let m = CodeMeasure()
        let gutter = CGFloat(max(2, String(painted.count).count)) * m.letter + 22
        let width = wraps ? wide : max(wide, gutter + CGFloat(painted.width + 2) * m.letter)
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(painted.chunks) { chunk in
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(chunk.lines.indices, id: \.self) { i in
                        let n = chunk.id * Self.size + i + 1
                        HStack(alignment: .top, spacing: 0) {
                            Text(String(n)).foregroundStyle(n == line ? Theme.accent : theme.dim).frame(width: gutter - 12, alignment: .trailing).padding(.trailing, 12)
                                .accessibilityHidden(true)
                            Text(chunk.lines[i]).foregroundStyle(theme.ink).frame(maxWidth: .infinity, alignment: .leading)
                                .lineLimit(wraps ? nil : 1).textSelection(.enabled)
                        }
                        .frame(minHeight: m.line)
                        .background(n == line ? Theme.accent.opacity(0.14) : .clear)
                    }
                }
                .id(chunk.id)
            }
        }
        .font(Font(m.font))
        .padding(.vertical, 8)
        .frame(width: width, alignment: .leading)
        .frame(minHeight: tall, alignment: .top)
    }

    @concurrent private static func paint(_ text: String, path: String, theme: CodeTheme) async -> Painted {
        let lines = Lines.split(text).map(Paint.flat)
        let colored = Paint.lines(lines, lang: Paint.language(of: path), theme: theme)
        let chunks = stride(from: 0, to: colored.count, by: size).map { Chunk(id: $0 / size, lines: Array(colored[$0..<min($0 + size, colored.count)])) }
        return Painted(chunks: chunks, count: lines.count, width: lines.map(Paint.width).max() ?? 0)
    }
}

/// A few lines of a file from somewhere in its middle, with their numbers.
public struct CodeLines: View {
    var lines: [String]
    var path: String
    var first: Int
    public init(_ lines: [String], path: String, first: Int) { self.lines = lines; self.path = path; self.first = first }
    public var body: some View {
        let theme = Look.shared.code, m = CodeMeasure()
        let painted = Paint.lines(lines.map(Paint.flat), lang: Paint.language(of: path), theme: theme)
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .trailing, spacing: 0) { ForEach(painted.indices, id: \.self) { Text(String(first + $0)).foregroundStyle(theme.dim).frame(height: m.line) } }.frame(minWidth: 3 * m.letter, alignment: .trailing).accessibilityHidden(true)
            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) { ForEach(painted.indices, id: \.self) { Text(painted[$0]).foregroundStyle(theme.ink).lineLimit(1).fixedSize().frame(height: m.line) } }
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
        .font(Font(m.font))
        .padding(.leading, 12)
    }
}
