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
    public init(project: String?, ref: String? = nil, folder: String = "") { self.project = project; self.ref = ref; self.folder = folder }

    func link(_ raw: String, on instance: Instance) -> URL? {
        if let url = URL(string: raw), url.scheme != nil { return url }
        if raw.hasPrefix("#") { return nil }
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
        return URL(string: api + "/repository/files/" + Self.escape(path) + "/raw?ref=" + Self.escape(ref))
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
        case .label, .milestone, .epic: return nil
        }
    }
}

/// GitLab's Markdown, drawn with the app's own views.
public struct ProseView: View {
    var source: String
    var place: Whereabouts
    /// Ticks a task; without it the boxes only show.
    var tick: ((Int, Bool) -> Void)?
    @State private var prose: Prose?

    public init(_ source: String, in place: Whereabouts, tick: ((Int, Bool) -> Void)? = nil) { self.source = source; self.place = place; self.tick = tick }

    public var body: some View {
        // a short text is read at once: a row must not change its height after it is shown
        let ready = prose ?? (source.utf8.count < 6000 ? Prose(source) : nil)
        VStack(alignment: .leading, spacing: 12) {
            if let ready { Blocks(blocks: ready.blocks, place: place, tick: tick) } else { ProgressView().frame(maxWidth: .infinity) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
            Words(inlines, place)
                .font(level == 1 ? Onest.title2.weight(.bold) : level == 2 ? Onest.title3.weight(.bold) : Onest.headline)
                .padding(.top, level < 3 ? 8 : 4)
                .accessibilityAddTraits(.isHeader)
        case let .paragraph(inlines):
            if inlines.contains(where: { $0.picture != nil }) { PictureLine(inlines: inlines, place: place) } else { Words(inlines, place).font(Onest.body) }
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
        case let .picture(source, about, _): RemotePicture(place.picture(source, on: session.instance), about: about)
        case let .formula(text):
            ScrollView(.horizontal) { Text(text).font(Mono.body).padding(12) }.background(Theme.surface2, in: .rect(cornerRadius: 12))
        case .rule: Divider().padding(.vertical, 4)
        }
    }

    @ViewBuilder private func marker(_ item: Prose.Item) -> some View {
        switch item.marker {
        case .dot: Text("•").font(Onest.body.weight(.bold)).foregroundStyle(Theme.accent)
        case let .number(n): Text("\(n).").font(Onest.body.weight(.medium)).monospacedDigit().foregroundStyle(Theme.text2)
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
    var inlines: [Prose.Inline]
    var place: Whereabouts
    init(_ inlines: [Prose.Inline], _ place: Whereabouts) { self.inlines = inlines; self.place = place }

    var body: some View { Text(string).foregroundStyle(.primary).lineSpacing(3).fixedSize(horizontal: false, vertical: true).tint(Theme.accent) }

    private var string: AttributedString {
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
        let base = font ?? Onest.body
        var lean = CGAffineTransform(a: 1, b: 0, c: 0.19, d: 1, tx: 0, ty: 0)
        return Font(CTFontCreateCopyWithAttributes((bold ? base.weight(.bold) : base).resolve(in: context).ctFont, 0, &lean, nil))
    }
}

/// A line with pictures in it, as the badges on top of a readme.
private struct PictureLine: View {
    @Environment(Session.self) private var session
    @Environment(\.openURL) private var openURL
    var inlines: [Prose.Inline]
    var place: Whereabouts

    var body: some View {
        Flow(spacing: 6) {
            ForEach(Array(inlines.enumerated()), id: \.offset) { _, i in
                if let source = i.picture {
                    if let link = i.link.flatMap({ place.link($0, on: session.instance) }) {
                        Button { openURL(link) } label: { Badge(url: place.picture(source, on: session.instance), about: i.text) }.buttonStyle(.plain)
                    } else { Badge(url: place.picture(source, on: session.instance), about: i.text) }
                } else if !i.text.allSatisfy(\.isWhitespace) { Words([i], place).font(Onest.body) }
            }
        }
    }
}

private struct Badge: View {
    @Environment(Session.self) private var session
    var url: URL?
    var about: String
    @State private var image: UIImage?

    var body: some View {
        SwiftUI.Group {
            // most badges are SVG, which the system doesn't draw from data: their words are what matters
            if let image { Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: image.size.width, maxHeight: 320).clipShape(.rect(cornerRadius: 8)) } else if !about.isEmpty { Pill(about) }
        }
        .accessibilityElement().accessibilityLabel(about)
        .task(id: url) { if let url { image = await Pictures.shared.picture(url, side: 500, gitlab: session.gitlab) } }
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
            HStack(spacing: 7) { IconView(icon, size: 18); Text(title ?? name).font(Onest.subheadline.weight(.semibold)) }.foregroundStyle(color)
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
                    Text(title).font(Onest.subheadline.weight(.semibold)).foregroundStyle(Theme.text).multilineTextAlignment(.leading)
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
    var columns: [Prose.Side]
    var head: [[Prose.Inline]]
    var rows: [[[Prose.Inline]]]
    var place: Whereabouts

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Grid(alignment: .topLeading, horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow { ForEach(Array(head.enumerated()), id: \.offset) { i, c in cell(c, i).fontWeight(.semibold) } }.background(Theme.surface2)
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    Divider().gridCellUnsizedAxes(.horizontal)
                    GridRow { ForEach(Array(row.enumerated()), id: \.offset) { i, c in cell(c, i) } }
                }
            }
            .background(Theme.surface.opacity(0.5))
            .clipShape(.rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.border) }
        }
    }

    private func cell(_ inlines: [Prose.Inline], _ i: Int) -> some View {
        Words(inlines, place).font(Onest.subheadline).frame(maxWidth: 260, alignment: columns.indices.contains(i) && columns[i] == .trailing ? .trailing : columns.indices.contains(i) && columns[i] == .center ? .center : .leading)
            .padding(.horizontal, 11).padding(.vertical, 8)
    }
}
