import Design
import GitLabAPI
import Markup
import SwiftUI
import Texts

/// Where a text lives: what `#12` and `docs/setup.md` in it mean.
public struct Whereabouts: Hashable, Sendable {
    public var project: String?
    public var ref: String?
    /// The folder of the file the text is in.
    public var folder: String
    /// A page of a wiki: other pages stand around it instead of files.
    public var wiki: Space?
    /// The group of a text that is in no project.
    public var group: String?
    public init(project: String?, ref: String? = nil, folder: String = "", wiki: Space? = nil, group: String? = nil) { self.project = project; self.ref = ref; self.folder = folder; self.wiki = wiki; self.group = group }

    func link(_ raw: String, on instance: Instance) -> URL? {
        if let url = URL(string: raw), url.scheme != nil { return url }
        if raw.hasPrefix("#") { return nil }
        if let wiki, !raw.hasPrefix("/uploads/") {
            var slug = resolve(String(raw.split(separator: "#").first ?? "")).removingPercentEncoding ?? raw
            if slug.hasSuffix(".md") { slug.removeLast(3) }
            return instance.page(wiki, "-/wikis/\(slug)")
        }
        guard let project else { return URL(string: raw, relativeTo: instance.url)?.absoluteURL }
        if raw.hasPrefix("/uploads/") { return URL(string: instance.page(ProjectID(path: project)).absoluteString + raw) }
        guard let ref else { return URL(string: raw, relativeTo: instance.url)?.absoluteURL }
        let parts = raw.split(separator: "#", maxSplits: 1).map(String.init)
        let path = resolve(parts.first ?? raw)
        guard var url = URLComponents(url: instance.page(ProjectID(path: project), "-/blob/\(ref)/\(path)"), resolvingAgainstBaseURL: false) else { return nil }
        if parts.count > 1 { url.fragment = parts[1] }
        return url.url
    }

    /// A picture is asked of the API, which takes the token; the site itself would want a browser's session.
    func picture(_ raw: String, on instance: Instance) -> URL? {
        if let url = URL(string: raw), url.scheme != nil { return url }
        guard let project else { return URL(string: raw, relativeTo: instance.url)?.absoluteURL }
        let api = instance.url.absoluteString + "/api/v4/projects/" + Self.escape(project)
        if raw.hasPrefix("/uploads/") { return URL(string: api + "/uploads/" + raw.split(separator: "/").dropFirst().map { Self.escape(String($0).removingPercentEncoding ?? String($0)) }.joined(separator: "/")) }
        guard let ref else { return nil }
        let path = resolve(raw.split(separator: "?").first.map(String.init) ?? raw).removingPercentEncoding ?? raw
        return URL(string: api + "/repository/files/" + Self.escape(path) + "/raw?ref=" + Self.escape(ref) + "&lfs=true")
    }

    private func resolve(_ raw: String) -> String {
        var out = raw.hasPrefix("/") ? [] : folder.split(separator: "/").map(String.init)
        for part in raw.split(separator: "/") {
            if part == ".." { _ = out.popLast() } else if part != "." { out.append(String(part)) }
        }
        return out.joined(separator: "/")
    }

    private static func escape(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(.init(charactersIn: "-._~"))) ?? s }

    func address(of r: Prose.Reference, on instance: Instance) -> URL? {
        let place = r.project ?? project
        switch r.kind {
        case .person: return instance.url.appending(path: r.name)
        case .issue: return place.map { instance.page(ProjectID(path: $0), "-/issues/\(r.name)") }
        case .mergeRequest: return place.map { instance.page(ProjectID(path: $0), "-/merge_requests/\(r.name)") }
        case .snippet: return place.map { instance.page(ProjectID(path: $0), "-/snippets/\(r.name)") }
        // an epic is a group's, and the project's own group is meant when none is named
        case .epic: return (r.project ?? group ?? project.map { $0.split(separator: "/").dropLast().joined(separator: "/") }).flatMap { $0.isEmpty ? nil : instance.page(.group($0), "-/epics/\(r.name)") }
        case .label, .milestone: return nil
        }
    }
}

extension EnvironmentValues {
    /// How wide the text around is: a picture may ask for a part of it.
    @Entry var proseWidth: CGFloat = 360
    @Entry var proseCentered = false
}

/// GitLab's Markdown, drawn with the app's own views.
public struct ProseView: View {
    var source: String
    var place: Whereabouts
    /// Ticks a task; without it the boxes only show.
    var tick: ((Int, Bool) -> Void)?
    @State private var prose: Prose?
    @State private var width: CGFloat = 360

    public init(_ source: String, in place: Whereabouts, tick: ((Int, Bool) -> Void)? = nil) { self.source = source; self.place = place; self.tick = tick }

    public var body: some View {
        // a short text is read at once: a row must not change its height after it is shown
        let ready = prose ?? (source.utf8.count < 6000 ? Prose(source) : nil)
        VStack(alignment: .leading, spacing: 12) {
            if let ready { Blocks(blocks: ready.blocks, place: place, tick: tick) } else { ProgressView().frame(maxWidth: .infinity) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .environment(\.proseWidth, width)
        .task(id: source) { prose = await Self.read(source) }
    }

    @concurrent private static func read(_ source: String) async -> Prose { Prose(source) }
}

private struct Blocks: View {
    @Environment(Session.self) private var session
    var blocks: [Prose.Block]
    var place: Whereabouts
    var tick: ((Int, Bool) -> Void)?

    var body: some View {
        ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in view(block) }
    }

    @ViewBuilder private func view(_ block: Prose.Block) -> some View {
        switch block {
        case let .heading(level, inlines):
            Passage(inlines: inlines, place: place)
                .font(level == 1 ? Font.title2.weight(.bold) : level == 2 ? Font.title3.weight(.bold) : Font.headline)
                .padding(.top, level < 3 ? 8 : 4)
                .accessibilityAddTraits(.isHeader)
        case let .paragraph(inlines):
            Passage(inlines: inlines, place: place).font(.body)
        case let .centered(inside):
            VStack(spacing: 12) { Blocks(blocks: inside, place: place, tick: tick) }.frame(maxWidth: .infinity).environment(\.proseCentered, true)
        case let .code("glql", text): QuestionBlock(text: text, place: place)
        case let .code("mermaid", text): DiagramBlock(text: text)
        case let .code(language, text): CodeBlock(text, language: language)
        case let .list(items):
            VStack(alignment: .leading, spacing: 7) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        marker(item)
                        VStack(alignment: .leading, spacing: 7) { Blocks(blocks: item.blocks, place: place, tick: tick) }
                    }
                }
            }
        case let .quote(inside):
            VStack(alignment: .leading, spacing: 8) { Blocks(blocks: inside, place: place, tick: tick) }
                .foregroundStyle(Theme.text2)
                .padding(.leading, 13)
                .overlay(alignment: .leading) { Capsule().fill(Theme.accent.opacity(0.45)).frame(width: 3) }
        case let .alert(kind, title, inside): AlertBox(kind: kind, title: title) { Blocks(blocks: inside, place: place, tick: tick) }
        case let .table(columns, head, rows): TableView(columns: columns, head: head, rows: rows, place: place)
        case let .details(summary, inside):
            Unfold(title: summary) { VStack(alignment: .leading, spacing: 12) { Blocks(blocks: inside, place: place, tick: tick) } }
        case let .formula(text): FormulaBlock(text: text)
        case .rule: Divider().padding(.vertical, 4)
        }
    }

    @ViewBuilder private func marker(_ item: Prose.Item) -> some View {
        switch item.marker {
        case .dot: Text("•").font(.body.weight(.bold)).foregroundStyle(Theme.accent)
        case let .number(n): Text("\(n).").font(.body.weight(.medium)).monospacedDigit().foregroundStyle(Theme.text2)
        case let .box(on):
            let mark = IconView(on ? .squareCheckFilled : .square, size: 21).foregroundStyle(on ? Theme.accent : Theme.text3).alignmentGuide(.firstTextBaseline) { $0.height * 0.77 }
            if let tick, let task = item.task {
                Button { Haptics.tap(); tick(task, !on) } label: { mark.frame(minWidth: 30, minHeight: 30).contentShape(.rect) }
                    .buttonStyle(.plain).padding(.leading, -5).accessibilityLabel(T.commonTask).accessibilityValue(on ? T.commonDone : "").accessibilityAddTraits(.isToggle)
            } else {
                mark.accessibilityHidden(false).accessibilityLabel(T.commonTask).accessibilityValue(on ? T.commonDone : "")
            }
        }
    }
}

/// Words with their marks and links, as one text that wraps as one.
struct Words: View {
    @Environment(Session.self) private var session
    @Environment(\.font) private var font
    @Environment(\.fontResolutionContext) private var context
    @Environment(\.proseCentered) private var centered
    @Environment(\.multilineTextAlignment) private var side
    var inlines: [Prose.Inline]
    var place: Whereabouts
    /// Pictures that stand between the words, by their number, as large as they are to be.
    var pictures: [Int: UIImage] = [:]
    @State private var formulas: [String: Press.Print] = [:]
    init(_ inlines: [Prose.Inline], _ place: Whereabouts, pictures: [Int: UIImage] = [:]) { self.inlines = inlines; self.place = place; self.pictures = pictures }

    var body: some View {
        let all = text.foregroundStyle(.primary).lineSpacing(3).multilineTextAlignment(centered ? .center : side).fixedSize(horizontal: false, vertical: true).tint(Theme.accent)
        let asked = inlines.filter { $0.marks.contains(.formula) }.map(\.text)
        if asked.isEmpty { all } else {
            let size = (font ?? .body).resolve(in: context).pointSize
            all.task(id: "\(size) \(asked)") { for tex in asked { if let done = try? await Press.shared.formula(tex, display: false, size: size) { formulas[tex] = done } } }
        }
    }

    private var text: Text {
        guard inlines.contains(where: { $0.picture != nil || formulas[$0.text] != nil && $0.marks.contains(.formula) }) else { return Text(string(inlines[...])) }
        var out = Text(verbatim: "")
        var from = 0
        for (i, piece) in inlines.enumerated() {
            let formula = piece.marks.contains(.formula) ? formulas[piece.text] : nil
            guard piece.picture != nil || formula != nil else { continue }
            let before = Text(string(inlines[from..<i]))
            if let formula, let cg = formula.image.cgImage {
                out = Text("\(out)\(before)\(Text(Image(cg, scale: formula.image.scale, label: Text(piece.text)).renderingMode(.template)).baselineOffset(-formula.depth))")
            } else if let image = pictures[i] {
                // on the middle of the letters while it is small
                let drop = image.size.height < 60 ? (12 - image.size.height) / 2 : 0
                out = Text("\(out)\(before)\(Text(Image(uiImage: image)).baselineOffset(drop))")
            } else { out = Text("\(out)\(before)\(Text(piece.text).foregroundStyle(.secondary))") }
            from = i + 1
        }
        return Text("\(out)\(Text(string(inlines[from...])))")
    }

    private func string(_ inlines: ArraySlice<Prose.Inline>) -> AttributedString {
        inlines.reduce(into: AttributedString()) { out, i in
            var s = AttributedString(i.text)
            if i.marks.contains(.italic) { s.font = slanted(bold: i.marks.contains(.bold)) } else if i.marks.contains(.bold) { s.inlinePresentationIntent = .stronglyEmphasized }
            if i.marks.contains(.struck) { s.strikethroughStyle = .single }
            if i.marks.contains(.code) || i.marks.contains(.formula) || i.marks.contains(.key) {
                s.font = Mono.body
                s.backgroundColor = Theme.text.opacity(0.075)
            }
            if let link = i.link { s.link = place.link(link, on: session.instance) } else if let r = i.reference {
                s.link = place.address(of: r, on: session.instance)
                s.foregroundColor = Theme.accent
                if r.kind == .person, r.name == session.me.username { s.backgroundColor = Theme.accent.opacity(0.16) }
            }
            out += s
        }
    }

    /// Onest has no italics: its letters are leaned.
    private func slanted(bold: Bool) -> Font {
        let base = font ?? Font.body
        var lean = CGAffineTransform(a: 1, b: 0, c: 0.19, d: 1, tx: 0, ty: 0)
        return Font(CTFontCreateCopyWithAttributes((bold ? base.weight(.bold) : base).resolve(in: context).ctFont, 0, &lean, nil))
    }
}

/// A paragraph: words, rows of pictures as the badges on top of a readme, or words with small pictures among them.
private struct Passage: View {
    private enum Piece { case words([Prose.Inline]), pictures([Prose.Inline]) }
    @Environment(\.proseCentered) private var centered
    var inlines: [Prose.Inline]
    var place: Whereabouts

    var body: some View {
        if inlines.contains(where: { $0.picture != nil }) {
            VStack(alignment: centered ? .center : .leading, spacing: 8) {
                ForEach(Array(Self.pieces(inlines).enumerated()), id: \.offset) { _, piece in
                    switch piece {
                    case let .words(w): if w.contains(where: { $0.picture != nil }) { Mixed(inlines: w, place: place) } else { Words(w, place) }
                    case let .pictures(p): Flow(spacing: 6, centered: centered) { ForEach(Array(p.enumerated()), id: \.offset) { _, i in Shown(inline: i, place: place) } }
                    }
                }
            }
        } else { Words(inlines, place) }
    }

    /// Line by line: a line of pictures only is a row of them, lines with words stay one text.
    private static func pieces(_ inlines: [Prose.Inline]) -> [Piece] {
        var lines: [[Prose.Inline]] = [[]]
        for i in inlines {
            guard i.picture == nil, i.text.contains("\n") else { lines[lines.count - 1].append(i); continue }
            for (n, part) in i.text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                if n > 0 { lines.append([]) }
                var piece = i
                piece.text = String(part)
                if !part.isEmpty { lines[lines.count - 1].append(piece) }
            }
        }
        var out: [Piece] = []
        for line in lines {
            let solid = line.filter { $0.picture != nil || !$0.text.allSatisfy(\.isWhitespace) }
            if solid.isEmpty { continue }
            if solid.allSatisfy({ $0.picture != nil }) { out.append(.pictures(solid)) } else if case let .words(before) = out.last { out[out.count - 1] = .words(before + [Prose.Inline("\n")] + line) } else { out.append(.words(line)) }
        }
        return out
    }
}

private extension Prose.Picture {
    /// How wide it is to be on a screen where the text is `room` wide.
    func width(of image: UIImage, in room: CGFloat) -> CGFloat {
        let own = image.size
        let wanted: CGFloat = switch width {
        case let .points(w): w
        case let .share(s): room * s
        case nil: height.map { $0 * own.width / max(own.height, 1) } ?? own.width
        }
        return max(1, min(wanted, room))
    }
}

/// Words with pictures among them.
private struct Mixed: View {
    @Environment(Session.self) private var session
    @Environment(\.colorScheme) private var scheme
    @Environment(\.proseWidth) private var room
    var inlines: [Prose.Inline]
    var place: Whereabouts
    @State private var images: [Int: UIImage] = [:]

    var body: some View {
        Words(inlines, place, pictures: images)
            .task(id: "\(scheme) \(Int(room))") {
                for (i, inline) in inlines.enumerated() {
                    guard let p = inline.picture, let url = place.picture(scheme == .dark ? p.dark ?? p.source : p.source, on: session.instance),
                          let image = await Pictures.shared.picture(url, side: 700, dark: scheme == .dark, gitlab: session.gitlab), let cg = image.cgImage else { continue }
                    images[i] = UIImage(cgImage: cg, scale: CGFloat(cg.width) / p.width(of: image, in: room), orientation: image.imageOrientation)
                }
            }
    }
}

/// A picture on its own or in a row of them. A tap follows its link, or shows it whole.
private struct Shown: View {
    @Environment(Session.self) private var session
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var scheme
    @Environment(\.proseWidth) private var room
    var inline: Prose.Inline
    var place: Whereabouts
    @State private var image: UIImage?
    @State private var failed = false
    @State private var whole = false

    private var picture: Prose.Picture { inline.picture ?? Prose.Picture("") }
    private var url: URL? { place.picture(scheme == .dark ? picture.dark ?? picture.source : picture.source, on: session.instance) }

    var body: some View {
        SwiftUI.Group {
            if let image {
                let width = picture.width(of: image, in: room), large = width > 140
                let drawn = Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: width, maxHeight: large ? 560 : nil).clipShape(.rect(cornerRadius: large ? 8 : 0))
                if let link = inline.link.flatMap({ place.link($0, on: session.instance) }) {
                    Button { openURL(link) } label: { drawn }.buttonStyle(.plain)
                } else if large {
                    Button { whole = true } label: { drawn }.buttonStyle(.plain).fullScreenCover(isPresented: $whole) { WholePicture(image: image, about: inline.text) }
                } else { drawn }
            } else if failed, Pictures.shared.isOff, let url {
                Button { failed = false; Task { image = await Pictures.shared.picture(url, side: 700, dark: scheme == .dark, asked: true, gitlab: session.gitlab); failed = image == nil } } label: { Pill(inline.text.isEmpty ? T.behaviourShowPicture : inline.text, .download) }.buttonStyle(.plain)
            } else if failed {
                if !inline.text.isEmpty {
                    let pill = Pill(inline.text, .photo)
                    if let link = inline.link.flatMap({ place.link($0, on: session.instance) }) { Button { openURL(link) } label: { pill }.buttonStyle(.plain) } else { pill }
                }
            } else {
                // a place for it while it is on the way
                let wide: CGFloat = switch picture.width { case let .points(w): min(w, room); case let .share(s): room * s; case nil: 72 }
                RoundedRectangle(cornerRadius: 6).fill(Theme.surface2).frame(width: wide, height: picture.height.map { min($0, 320) } ?? (wide > 140 ? wide * 0.4 : 20))
            }
        }
        .accessibilityElement().accessibilityLabel(inline.text.isEmpty ? T.commonPicture : inline.text)
        .task(id: url) {
            guard let url else { failed = true; return }
            image = await Pictures.shared.picture(url, side: 700, dark: scheme == .dark, gitlab: session.gitlab)
            failed = image == nil
        }
    }
}

private struct AlertBox<Content: View>: View {
    var kind: Prose.Alert
    var title: String?
    @ViewBuilder var content: Content

    private var look: (Icon, Color, String) {
        switch kind {
        case .note: (.infoCircle, Theme.run, T.alertNote)
        case .tip: (.bulb, Theme.ok, T.alertTip)
        case .important: (.messageCircle, Theme.merged, T.alertImportant)
        case .caution: (.alertCircle, Theme.bad, T.alertCaution)
        case .warning: (.alertTriangle, Theme.warn, T.alertWarning)
        }
    }

    var body: some View {
        let (icon, color, name) = look
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) { IconView(icon, size: 18); Text(title ?? name).font(.subheadline.weight(.semibold)) }.foregroundStyle(color)
            content
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.1), in: .rect(cornerRadius: 14))
    }
}

/// Something folded under a line of text.
public struct Unfold<Content: View>: View {
    var title: String
    var content: Content
    @State private var open = false
    public init(title: String, @ViewBuilder content: () -> Content) { self.title = title; self.content = content() }
    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { withAnimation(.snappy) { open.toggle() } } label: {
                HStack(spacing: 7) {
                    IconView(.chevronRight, size: 16).foregroundStyle(Theme.accent).rotationEffect(.degrees(open ? 90 : 0))
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 32).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityValue(open ? T.commonOpened : T.commonFolded)
            if open { content }
        }
    }
}

private struct TableView: View {
    @Environment(\.proseWidth) private var room
    var columns: [Prose.Side]
    var head: [[Prose.Inline]]
    var rows: [[[Prose.Inline]]]
    var place: Whereabouts
    /// Markdown can't have a table without a head, so people leave it empty.
    private var titled: Bool { head.contains { $0.contains { $0.picture != nil || !$0.text.allSatisfy(\.isWhitespace) } } }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Columns(count: columns.count, room: room) {
                if titled { ForEach(0..<columns.count, id: \.self) { i in cell(head.indices.contains(i) ? head[i] : [], i).fontWeight(.semibold).background(Theme.surface2) } }
                ForEach(Array(rows.enumerated()), id: \.offset) { n, row in
                    ForEach(0..<columns.count, id: \.self) { i in
                        cell(row.indices.contains(i) ? row[i] : [], i).overlay(alignment: .top) { if n > 0 || titled { Divider() } }
                    }
                }
            }
            .background(Theme.surface.opacity(0.5))
            .clipShape(.rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.border) }
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .environment(\.proseWidth, min(room, 300))
        .environment(\.proseCentered, false)
    }

    private func cell(_ inlines: [Prose.Inline], _ i: Int) -> some View {
        let side = columns[i]
        return Passage(inlines: inlines, place: place).font(.subheadline)
            .multilineTextAlignment(side == .center ? .center : side == .trailing ? .trailing : .leading)
            .padding(.horizontal, 11).padding(.vertical, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: side == .center ? .top : side == .trailing ? .topTrailing : .topLeading)
    }
}

/// Rows of cells where a column is as wide as its longest cell, or narrower when the screen has no room for all of them.
/// Only a table whose columns can't be made narrow enough goes past the edge.
private struct Columns: Layout {
    var count: Int
    var room: CGFloat
    private static let least: CGFloat = 104, most: CGFloat = 340

    struct Sizes { var widths: [CGFloat] = []; var heights: [CGFloat] = [] }
    func makeCache(subviews: Subviews) -> Sizes { sizes(subviews) }
    func updateCache(_ cache: inout Sizes, subviews: Subviews) { cache = sizes(subviews) }

    private func sizes(_ cells: Subviews) -> Sizes {
        guard count > 0 else { return Sizes() }
        var wanted = Array(repeating: CGFloat(24), count: count)
        for (i, cell) in cells.enumerated() { wanted[i % count] = max(wanted[i % count], cell.sizeThatFits(.unspecified).width.rounded(.up)) }
        var widths = wanted.map { min($0, Self.most) }
        if widths.reduce(0, +) > room {
            // short columns stay as they are, the long ones share what is left
            var open = Set(widths.indices), left = room
            while let i = open.filter({ widths[$0] <= left / CGFloat(open.count) }).min(by: { widths[$0] < widths[$1] }) { left -= widths[i]; open.remove(i) }
            let share = open.isEmpty ? 0 : left / CGFloat(open.count)
            // too many columns for the screen: they keep a width that can be read, and the table moves sideways
            for i in open { widths[i] = share < Self.least ? min(widths[i], 180) : share }
        } else if let long = wanted.indices.filter({ wanted[$0] > widths[$0] }).first ?? wanted.indices.last {
            widths[long] += room - widths.reduce(0, +)
        }
        var heights: [CGFloat] = []
        for (i, cell) in cells.enumerated() {
            let h = cell.sizeThatFits(ProposedViewSize(width: widths[i % count], height: nil)).height
            if i % count == 0 { heights.append(h) } else { heights[heights.count - 1] = max(heights[heights.count - 1], h) }
        }
        return Sizes(widths: widths, heights: heights)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Sizes) -> CGSize { CGSize(width: cache.widths.reduce(0, +), height: cache.heights.reduce(0, +)) }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Sizes) {
        var y = bounds.minY
        for (r, height) in cache.heights.enumerated() {
            var x = bounds.minX
            for c in 0..<count where r * count + c < subviews.count {
                subviews[r * count + c].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: cache.widths[c], height: height))
                x += cache.widths[c]
            }
            y += height
        }
    }
}
