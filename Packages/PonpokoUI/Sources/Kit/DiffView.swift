import Design
import GitLabAPI
import Markup
import SwiftUI
import Texts

/// A file of a change, read and coloured once.
public nonisolated struct PaintedFile: Sendable, Identifiable {
    public var file: DiffFile
    public var diff: Diff
    var lines: [Int: AttributedString]
    var width: Int
    public var id: String { file.id }

    /// Opened by hand: a machine wrote it, or it is too long to be read by the way.
    public var startsFolded: Bool { file.generatedFile == true || file.collapsed == true || diff.added + diff.removed > 800 }

    @concurrent public static func paint(_ files: [DiffFile], theme: CodeTheme) async -> [PaintedFile] {
        await withTaskGroup(of: (Int, PaintedFile).self) { group in
            for (i, file) in files.enumerated() { group.addTask { (i, one(file, theme)) } }
            var out = [PaintedFile?](repeating: nil, count: files.count)
            for await (i, f) in group { out[i] = f }
            return out.compactMap(\.self)
        }
    }

    /// Two texts of ours: what is about to be committed.
    @concurrent public static func paint(old: String?, new: String, from: String, to: String, theme: CodeTheme) async -> PaintedFile {
        one(DiffFile(oldPath: old ?? new, newPath: new, diff: "", newFile: old == nil, renamedFile: old != nil && old != new, deletedFile: old != nil && to.isEmpty && !from.isEmpty), theme, Diff(from: from, to: to))
    }

    private static func one(_ file: DiffFile, _ theme: CodeTheme, _ made: Diff? = nil) -> PaintedFile {
        let diff = made ?? Diff(patch: file.diff)
        var lines: [Int: AttributedString] = [:], width = 0
        let lang = Paint.language(of: file.newPath)
        for hunk in diff.hunks {
            let painted = Paint.lines(hunk.lines.map { Paint.flat($0.text) }, lang: lang, theme: theme)
            for (line, text) in zip(hunk.lines, painted) {
                var text = text
                let tabs = Array(line.text.utf16)
                for r in line.changed {
                    func moved(_ n: Int) -> Int { n + 3 * tabs.prefix(n).count { $0 == 9 } }
                    let whole = text.utf16.startIndex, end = text.utf16.endIndex
                    if let a = text.utf16.index(whole, offsetBy: moved(r.lowerBound), limitedBy: end), let b = text.utf16.index(whole, offsetBy: moved(r.upperBound), limitedBy: end), a < b {
                        text[a..<b].backgroundColor = line.kind == .added ? theme.addedStrong : theme.removedStrong
                    }
                }
                lines[line.id] = text
                width = max(width, Paint.width(Paint.flat(line.text)))
            }
        }
        return PaintedFile(file: file, diff: diff, lines: lines, width: width)
    }
}

/// A line of a diff as GitLab names it: its numbers before and after.
public struct LineKey: Hashable, Sendable {
    public var path: String
    public var old: Int?
    public var new: Int?
    public init(path: String, old: Int?, new: Int?) { self.path = path; self.old = old; self.new = new }
}

public extension EnvironmentValues {
    /// A change stands in two columns.
    @Entry var splitsDiff = false
    @Entry var splitsRoom = false
}

public extension View {
    /// Two columns for the changes inside, when the person wants them and there is room.
    func splitsDiff() -> some View { modifier(Splitting()) }
}

private struct Splitting: ViewModifier {
    @State private var fits = false
    func body(content: Content) -> some View {
        content.environment(\.splitsDiff, Look.shared.splits && fits).environment(\.splitsRoom, fits).onGeometryChange(for: Bool.self) { $0.size.width >= Splits.least } action: { fits = $0 }
    }
}
/// The narrowest two columns are of use at.
public nonisolated enum Splits { public static let least: CGFloat = 680 }

/// Turns the two columns on and off. Not there when there is no room for them.
public struct SplitsButton: View {
    @Environment(Workspace.self) private var work
    @Environment(\.splitsRoom) private var fits
    public init() {}
    public var body: some View {
        if fits {
            Button { withAnimation(.snappy) { work.preferences.splits.toggle() } } label: { Image(icon: .columns) }.softButton(.small)
                .accessibilityLabel(T.diffSplits).accessibilityAddTraits(.isToggle).accessibilityValue(work.preferences.splits ? T.settingsOn : "")
        }
    }
}

/// One file's change: a header that folds it, its lines, and whatever hangs under a line. Made to stand in a `LazyVStack`.
public struct DiffFileView<Under: View, Trailing: View>: View {
    var painted: PaintedFile
    @Binding var folded: Bool
    var hangs: Set<LineKey>
    var tap: ((Diff.Line) -> Void)?
    var trailing: Trailing
    var under: (LineKey) -> Under
    @Environment(\.horizontalSizeClass) private var wide
    @Environment(\.splitsDiff) private var splits
    @Environment(\.versions) private var versions
    @Environment(\.dynamicTypeSize) private var type
    @State private var slide = Slide()

    public init(_ painted: PaintedFile, folded: Binding<Bool>, hangs: Set<LineKey> = [], tap: ((Diff.Line) -> Void)? = nil,
                @ViewBuilder trailing: () -> Trailing = { EmptyView() }, @ViewBuilder under: @escaping (LineKey) -> Under = { _ in EmptyView() }) {
        self.painted = painted
        _folded = folded
        self.hangs = hangs
        self.tap = tap
        self.trailing = trailing()
        self.under = under
    }

    private enum Piece: Identifiable {
        case title(Diff.Hunk), lines([Diff.Line]), pair(Diff.Pair), under(LineKey)
        var id: String {
            switch self {
            case let .title(h): "t\(h.id)"
            case let .lines(l): "l\(l.first?.id ?? 0)"
            case let .pair(p): "p\(p.id)"
            case let .under(k): "u\(k.old ?? 0)-\(k.new ?? 0)"
            }
        }
    }

    private var wraps: Bool { Look.shared.codeWraps }

    /// Lines in runs: where they wrap each is a view of its own, where they scroll sideways the runs of a file move as one.
    /// A run is drawn whole when its first line comes into view, so a long one would be felt under the finger.
    private var pieces: [Piece] {
        var out: [Piece] = []
        for hunk in painted.diff.hunks {
            out.append(.title(hunk))
            if splits {
                for pair in hunk.pairs {
                    out.append(.pair(pair))
                    for line in pair.left?.id == pair.right?.id ? [pair.left] : [pair.left, pair.right] {
                        if let line { let key = LineKey(path: painted.file.newPath, old: line.old, new: line.new); if hangs.contains(key) { out.append(.under(key)) } }
                    }
                }
                continue
            }
            var run: [Diff.Line] = []
            func flush() { if !run.isEmpty { out.append(.lines(run)); run = [] } }
            for line in hunk.lines {
                run.append(line)
                let key = LineKey(path: painted.file.newPath, old: line.old, new: line.new)
                if hangs.contains(key) { flush(); out.append(.under(key)) } else if run.count >= (wraps ? 1 : 25) { flush() }
            }
            flush()
        }
        return out
    }

    public var body: some View {
        let theme = Look.shared.code
        let measure = CodeMeasure()
        Section {
            if !folded {
                let pictured = PictureChange.shows(painted.file) ? versions : nil
                // a picture kept apart with LFS has a text here that says only where it lies
                let drawn = pictured != nil && !painted.file.newPath.lowercased().hasSuffix(".svg")
                if let pictured { PictureChange(file: painted.file, versions: pictured) }
                if drawn { EmptyView() } else if painted.diff.hunks.isEmpty {
                    Text(painted.file.tooLarge == true ? T.diffTooLarge : painted.file.renamedFile ? T.diffOnlyRenamed : T.diffNoText)
                        .font(.subheadline).foregroundStyle(Theme.text2).frame(maxWidth: .infinity).padding(20).background(theme.paper).lit(by: theme)
                }
                ForEach(drawn ? [] : pieces) { piece in
                    switch piece {
                    case let .title(hunk): title(hunk, theme)
                    case let .lines(lines): if wraps { wrapped(lines[0], theme, measure) } else { sideways(lines, theme, measure) }
                    case let .pair(pair): beside(pair, theme, measure)
                    case let .under(key): under(key).frame(maxWidth: .infinity, alignment: .leading).background(Theme.surface2)
                    }
                }
            }
        } header: { header }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button { withAnimation(.snappy) { folded.toggle() } } label: {
                HStack(spacing: 10) {
                    IconView(.chevronRight, size: 17).foregroundStyle(Theme.text3).rotationEffect(.degrees(folded ? 0 : 90))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(painted.file.newPath.split(separator: "/").last.map(String.init) ?? painted.file.newPath)
                            .font(Mono.footnote.weight(.semibold)).foregroundStyle(Theme.text).strikethrough(painted.file.deletedFile)
                        if painted.file.newPath.contains("/") || painted.file.renamedFile {
                            Text(painted.file.renamedFile ? "\(painted.file.oldPath) → \(painted.file.newPath)" : painted.file.newPath)
                                .font(Mono.caption).foregroundStyle(Theme.text2).truncationMode(.head)
                        }
                        if type.isAccessibilitySize { counts }
                    }
                    .lineLimit(type.isAccessibilitySize ? 3 : 1)
                    Spacer(minLength: 4)
                    if !type.isAccessibilitySize { counts }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityValue(folded ? T.commonFolded : T.commonOpened)
            .accessibilityAddTraits(.isHeader)
            trailing
        }
        .padding(.horizontal, 13)
        .frame(minHeight: 50)
        .background(.bar)
        .overlay(alignment: .bottom) { Theme.border.frame(height: 0.5) }
    }

    @ViewBuilder private var counts: some View {
        HStack(spacing: 8) {
            if painted.file.newFile { Pill(T.diffNew, color: Theme.ok) }
            Changes(painted.diff.added, painted.diff.removed)
        }
    }

    private func title(_ hunk: Diff.Hunk, _ theme: CodeTheme) -> some View {
        Text("@@ \(hunk.oldStart) → \(hunk.newStart)  \(hunk.title)")
            .font(Mono.caption).foregroundStyle(theme.dim).lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 13).padding(.vertical, 6)
            .background(Theme.run.opacity(0.08)).background(theme.paper)
            .accessibilityLabel(hunk.title.isEmpty ? T.diffHunk(line: String(hunk.newStart)) : hunk.title).accessibilityAddTraits(.isHeader)
    }

    private func paper(_ line: Diff.Line) -> Color { let theme = Look.shared.code; return line.kind == .added ? theme.added : line.kind == .removed ? theme.removed : .clear }

    private var digits: CGFloat { CGFloat(max(3, String(max(painted.diff.hunks.last?.newEnd ?? 0, painted.diff.hunks.last?.oldEnd ?? 0)).count)) }

    /// Before on the left, after on the right. Long lines go on under themselves: two that move apart can't be compared.
    private func beside(_ pair: Diff.Pair, _ theme: CodeTheme, _ m: CodeMeasure) -> some View {
        HStack(alignment: .top, spacing: 0) {
            half(pair.left, pair.left?.old, spoken: pair.left?.kind != .same, theme, m)
            theme.dim.opacity(0.3).frame(width: 0.5)
            half(pair.right, pair.right?.new, spoken: true, theme, m)
        }
        .fixedSize(horizontal: false, vertical: true)
        .font(Font(m.font))
        .background(theme.paper)
    }
    private func half(_ line: Diff.Line?, _ n: Int?, spoken said: Bool, _ theme: CodeTheme, _ m: CodeMeasure) -> some View {
        HStack(alignment: .top, spacing: 0) {
            if let line {
                HStack(spacing: 4) {
                    Text(n.map(String.init) ?? "").frame(width: digits * m.letter, alignment: .trailing)
                    Text(line.kind == .added ? "+" : line.kind == .removed ? "−" : " ").foregroundStyle(line.kind == .added ? theme.plus : theme.minus)
                }
                .foregroundStyle(theme.dim).padding(.horizontal, 8).accessibilityHidden(true)
                Text(painted.lines[line.id] ?? "").foregroundStyle(theme.ink).frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 8)
            }
        }
        .padding(.vertical, 1.5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { if let line { paper(line) } else { theme.dim.opacity(0.08) } }
        .contentShape(.rect)
        .onTapGesture { if let line { tap?(line) } }
        .modifier(Said(words: line.map(spoken) ?? "", act: line.flatMap { line in tap.map { tap in { tap(line) } } })).accessibilityHidden(line == nil || !said)
    }

    private func number(_ line: Diff.Line, _ theme: CodeTheme, _ m: CodeMeasure) -> some View {
        HStack(spacing: 6) {
            // a phone has room for one number: the line's place in the file it is in
            if wide == .regular { Text(line.old.map(String.init) ?? "").frame(width: digits * m.letter, alignment: .trailing) }
            Text((wide == .regular ? line.new : line.new ?? line.old).map(String.init) ?? "").frame(width: digits * m.letter, alignment: .trailing)
            Text(line.kind == .added ? "+" : line.kind == .removed ? "−" : " ").foregroundStyle(line.kind == .added ? theme.plus : theme.minus)
        }
        .foregroundStyle(theme.dim)
        .padding(.leading, 8).padding(.trailing, 6)
        .accessibilityHidden(true)
    }

    private func spoken(_ line: Diff.Line) -> String {
        let n = (line.new ?? line.old).map(String.init) ?? ""
        return line.kind == .added ? T.diffLineAdded(line: n, text: line.text) : line.kind == .removed ? T.diffLineRemoved(line: n, text: line.text) : T.diffLine(line: n, text: line.text)
    }

    private func wrapped(_ line: Diff.Line, _ theme: CodeTheme, _ m: CodeMeasure) -> some View {
        HStack(alignment: .top, spacing: 0) {
            number(line, theme, m)
            Text(painted.lines[line.id] ?? "").foregroundStyle(theme.ink).frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 8)
        }
        .font(Font(m.font))
        .padding(.vertical, 1.5)
        .background(paper(line)).background(theme.paper)
        .contentShape(.rect)
        .onTapGesture { tap?(line) }
        .modifier(Said(words: spoken(line), act: tap.map { tap in { tap(line) } }))
    }

    private func sideways(_ lines: [Diff.Line], _ theme: CodeTheme, _ m: CodeMeasure) -> some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 0) {
                ForEach(lines) { line in number(line, theme, m).frame(height: m.line).background(paper(line)).contentShape(.rect).onTapGesture { tap?(line) } }
            }
            Sliding(slide, lines[0].id) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(lines) { line in
                        Text(painted.lines[line.id] ?? "").foregroundStyle(theme.ink).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                            .frame(height: m.line)
                            .frame(minWidth: CGFloat(painted.width + 2) * m.letter, maxWidth: .infinity, alignment: .leading)
                            .background(paper(line))
                            .contentShape(.rect)
                            .onTapGesture { tap?(line) }
                            .modifier(Said(words: spoken(line), act: tap.map { tap in { tap(line) } }))
                    }
                }
                .containerRelativeFrame(.horizontal, alignment: .leading) { w, _ in max(w, CGFloat(painted.width + 2) * m.letter) }
            }
        }
        .font(Font(m.font))
        .background(theme.paper)
    }
}

/// How far to the side the lines of a file have gone, and which run leads the others there.
@Observable
private final class Slide {
    var x: CGFloat = 0
    @ObservationIgnored var leader: Int?
}

private struct Sliding<Content: View>: View {
    var slide: Slide
    var id: Int
    var content: Content
    @State private var position = ScrollPosition()
    init(_ slide: Slide, _ id: Int, @ViewBuilder content: () -> Content) { self.slide = slide; self.id = id; self.content = content() }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) { content }
            .scrollPosition($position)
            .onScrollPhaseChange { _, phase in if phase == .interacting { slide.leader = id } }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x } action: { _, x in if slide.leader == id { slide.x = x } }
            .onChange(of: slide.x) { _, x in if slide.leader != id { position.scrollTo(x: x) } }
            .onAppear { if slide.leader != id, slide.x != 0 { position.scrollTo(x: slide.x) } }
    }
}

/// A line as VoiceOver has it. A long one goes far beyond the screen, so it is pressed by name and not by its middle.
private struct Said: ViewModifier {
    var words: String
    var act: (() -> Void)?
    func body(content: Content) -> some View {
        let said = content.accessibilityElement(children: .ignore).accessibilityLabel(words)
        if let act { said.accessibilityAddTraits(.isButton).accessibilityAction(.default, act) } else { said }
    }
}

/// A change where nothing is said about its lines: a commit.
public struct DiffList: View {
    var files: [DiffFile]
    @State private var painted: [PaintedFile]?
    @State private var folded: [String: Bool] = [:]
    public init(_ files: [DiffFile]) { self.files = files }

    private struct Key: Hashable { var files: [String]; var theme: String }

    public var body: some View {
        let theme = Look.shared.code
        SwiftUI.Group {
            if let painted {
                HStack { Spacer(minLength: 0); SplitsButton() }.padding(.horizontal, 16).padding(.bottom, 8)
                ForEach(painted) { file in
                    DiffFileView(file, folded: Binding { folded[file.id] ?? file.startsFolded } set: { folded[file.id] = $0 })
                }
            } else { ProgressView().frame(maxWidth: .infinity).padding(40) }
        }
        .task(id: Key(files: files.map(\.id), theme: theme.key)) { painted = await PaintedFile.paint(files, theme: theme) }
    }
}
