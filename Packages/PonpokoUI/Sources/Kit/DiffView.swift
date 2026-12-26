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
                        text[a..<b].backgroundColor = line.kind == .added ? CodeTheme.addedStrong : CodeTheme.removedStrong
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

/// One file's change: a header that folds it, its lines, and whatever hangs under a line. Made to stand in a `LazyVStack`.
public struct DiffFileView<Under: View, Trailing: View>: View {
    var painted: PaintedFile
    @Binding var folded: Bool
    var hangs: Set<LineKey>
    var tap: ((Diff.Line) -> Void)?
    var trailing: Trailing
    var under: (LineKey) -> Under
    @Environment(\.horizontalSizeClass) private var wide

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
        case title(Diff.Hunk), lines([Diff.Line]), under(LineKey)
        var id: String {
            switch self {
            case let .title(h): "t\(h.id)"
            case let .lines(l): "l\(l.first?.id ?? 0)"
            case let .under(k): "u\(k.old ?? 0)-\(k.new ?? 0)"
            }
        }
    }

    private var wraps: Bool { Look.shared.codeWraps }

    /// Lines in runs: where they wrap each is a view of its own, where they scroll sideways a run moves as one.
    private var pieces: [Piece] {
        var out: [Piece] = []
        for hunk in painted.diff.hunks {
            out.append(.title(hunk))
            var run: [Diff.Line] = []
            func flush() { if !run.isEmpty { out.append(.lines(run)); run = [] } }
            for line in hunk.lines {
                run.append(line)
                let key = LineKey(path: painted.file.newPath, old: line.old, new: line.new)
                if hangs.contains(key) { flush(); out.append(.under(key)) } else if run.count >= (wraps ? 1 : 200) { flush() }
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
                if painted.diff.hunks.isEmpty {
                    Text(painted.file.tooLarge == true ? T.diffTooLarge : painted.file.renamedFile ? T.diffOnlyRenamed : T.diffNoText)
                        .font(.subheadline).foregroundStyle(Theme.text2).frame(maxWidth: .infinity).padding(20).background(theme.paper)
                }
                ForEach(pieces) { piece in
                    switch piece {
                    case let .title(hunk): title(hunk, theme)
                    case let .lines(lines): if wraps { wrapped(lines[0], theme, measure) } else { sideways(lines, theme, measure) }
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
                                .font(Mono.caption).foregroundStyle(Theme.text3).truncationMode(.head)
                        }
                    }
                    .lineLimit(1)
                    Spacer(minLength: 4)
                    if painted.file.newFile { Pill(T.diffNew, color: Theme.ok) }
                    Changes(painted.diff.added, painted.diff.removed)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityValue(folded ? T.commonFolded : T.commonOpened)
            trailing
        }
        .padding(.horizontal, 13)
        .frame(minHeight: 50)
        .background(.bar)
        .overlay(alignment: .bottom) { Theme.border.frame(height: 0.5) }
    }

    private func title(_ hunk: Diff.Hunk, _ theme: CodeTheme) -> some View {
        Text("@@ \(hunk.oldStart) → \(hunk.newStart)  \(hunk.title)")
            .font(Mono.caption).foregroundStyle(theme.dim).lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 13).padding(.vertical, 6)
            .background(Theme.run.opacity(0.08)).background(theme.paper)
    }

    private func paper(_ line: Diff.Line) -> Color { line.kind == .added ? CodeTheme.added : line.kind == .removed ? CodeTheme.removed : .clear }

    private func number(_ line: Diff.Line, _ theme: CodeTheme, _ m: CodeMeasure) -> some View {
        let digits = CGFloat(max(3, String(max(painted.diff.hunks.last?.newEnd ?? 0, painted.diff.hunks.last?.oldEnd ?? 0)).count))
        return HStack(spacing: 6) {
            // a phone has room for one number: the line's place in the file it is in
            if wide == .regular { Text(line.old.map(String.init) ?? "").frame(width: digits * m.letter, alignment: .trailing) }
            Text((wide == .regular ? line.new : line.new ?? line.old).map(String.init) ?? "").frame(width: digits * m.letter, alignment: .trailing)
            Text(line.kind == .added ? "+" : line.kind == .removed ? "−" : " ").foregroundStyle(line.kind == .added ? Theme.ok : Theme.bad)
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
        .accessibilityElement(children: .ignore).accessibilityLabel(spoken(line)).accessibilityAddTraits(tap == nil ? [] : .isButton)
    }

    private func sideways(_ lines: [Diff.Line], _ theme: CodeTheme, _ m: CodeMeasure) -> some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 0) {
                ForEach(lines) { line in number(line, theme, m).frame(height: m.line).background(paper(line)).contentShape(.rect).onTapGesture { tap?(line) } }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(lines) { line in
                        Text(painted.lines[line.id] ?? "").foregroundStyle(theme.ink).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                            .frame(height: m.line)
                            .frame(minWidth: CGFloat(painted.width + 2) * m.letter, alignment: .leading)
                            .background(paper(line))
                            .contentShape(.rect)
                            .onTapGesture { tap?(line) }
                            .accessibilityElement(children: .ignore).accessibilityLabel(spoken(line)).accessibilityAddTraits(tap == nil ? [] : .isButton)
                    }
                }
                .containerRelativeFrame(.horizontal, alignment: .leading) { w, _ in max(w, CGFloat(painted.width + 2) * m.letter) }
            }
        }
        .font(Font(m.font))
        .background(theme.paper)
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
                ForEach(painted) { file in
                    DiffFileView(file, folded: Binding { folded[file.id] ?? file.startsFolded } set: { folded[file.id] = $0 })
                }
            } else { ProgressView().frame(maxWidth: .infinity).padding(40) }
        }
        .task(id: Key(files: files.map(\.id), theme: theme.id)) { painted = await PaintedFile.paint(files, theme: theme) }
    }
}
