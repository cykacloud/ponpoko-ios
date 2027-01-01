import Design
import Kit
import Markup
import PDFKit
import SwiftUI
import Texts

// Files that are more than their text: each is shown as what it is.

/// A picture as in Photos; one that moves does, and can be stopped.
struct PictureFile: View {
    var image: UIImage
    var data: Data
    @State private var film: Film?
    @State private var runs = Film.runsByItself
    var body: some View {
        SwiftUI.Group {
            if let film {
                ZoomView(image, film: film, runs: runs, whole: true)
                    .overlay(alignment: .bottomTrailing) { RunButton(runs: $runs).padding(12) }
            } else { ZoomPicture(image: image).ignoresSafeArea() }
        }
        .background { Backdrop() }
        .task(id: data) { film = Film.of(data) }
    }
}

/// An SVG drawn. It can run nothing and load nothing.
struct DrawingFile: View {
    @Environment(\.colorScheme) private var scheme
    var text: String
    @State private var image: UIImage?
    @State private var failed = false
    var body: some View {
        SwiftUI.Group {
            if let image { ZoomPicture(image: image).ignoresSafeArea() } else if failed { Blank(.photo, T.fileBroken) } else { ProgressView().controlSize(.large).frame(maxWidth: .infinity, maxHeight: .infinity) }
        }
        .background { Backdrop() }
        .task(id: "\(scheme) \(text.hashValue)") { image = await Pictures.drawn(Data(text.utf8), dark: scheme == .dark); failed = image == nil }
    }
}

/// Pages of a PDF, with its own search and selection of words.
struct PaperFile: UIViewRepresentable {
    var data: Data
    func makeUIView(context: Context) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        v.backgroundColor = .clear
        v.document = PDFDocument(data: data)
        v.isFindInteractionEnabled = true
        return v
    }
    func updateUIView(_ v: PDFView, context: Context) {}
}

/// A CSV as a table: its first line stays in sight, and a tap on a title puts the rows in order.
struct SheetFile: View {
    var text: String
    var tabs: Bool
    @State private var sheet: Sheet?
    @State private var rows: [[String]] = []
    @State private var widths: [CGFloat] = []
    @State private var order: (column: Int, up: Bool)?
    @ScaledMetric(relativeTo: .footnote) private var letter: CGFloat = 7.4

    var body: some View {
        SwiftUI.Group {
            if let sheet {
                if sheet.rows.isEmpty { Blank(.layoutGrid, T.fileEmptySheet) } else {
                    ScrollView([.horizontal, .vertical]) {
                        LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                            Section {
                                ForEach(Array(rows.enumerated()), id: \.offset) { n, row in
                                    line(row, n: n).background(n % 2 == 1 ? Theme.text.opacity(0.03) : .clear)
                                }
                                if sheet.whole > sheet.rows.count { Text(T.fileSheetMore(all: String(sheet.whole - 1), n: String(sheet.rows.count - 1))).font(.footnote).foregroundStyle(.secondary).padding(14) }
                            } header: { head(sheet.rows[0]) }
                        }
                        .padding(.bottom, 30)
                    }
                    .defaultScrollAnchor(.topLeading)
                }
            } else { ProgressView().controlSize(.large).frame(maxWidth: .infinity, maxHeight: .infinity) }
        }
        .background(Color(uiColor: .systemBackground))
        .task(id: text) {
            let read = await Self.read(text, tabs)
            widths = (0..<read.width).map { i in CGFloat(min(34, max(5, read.rows.prefix(300).map { i < $0.count ? $0[i].count : 0 }.max() ?? 5))) }
            rows = Array(read.rows.dropFirst())
            sheet = read
        }
    }

    @concurrent private static func read(_ text: String, _ tabs: Bool) async -> Sheet { Sheet(csv: text, tabs: tabs) }

    private func line(_ row: [String], n: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            ForEach(widths.indices, id: \.self) { i in
                let cell = i < row.count ? row[i] : ""
                Text(cell).font(.footnote).monospacedDigit().lineLimit(3).textSelection(.enabled)
                    .frame(width: widths[i] * letter + 20, alignment: Double(cell) != nil ? .trailing : .leading).padding(.horizontal, 8).padding(.vertical, 8)
            }
        }
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityElement(children: .combine)
    }

    private func head(_ titles: [String]) -> some View {
        HStack(spacing: 0) {
            ForEach(widths.indices, id: \.self) { i in
                Button { sort(i) } label: {
                    HStack(spacing: 4) {
                        Text(i < titles.count ? titles[i] : "").font(.footnote.weight(.semibold)).lineLimit(1)
                        if let order, order.column == i { Image(icon: order.up ? .chevronUp : .chevronDown).font(.caption2.weight(.bold)).foregroundStyle(Theme.accent) }
                    }
                    .frame(width: widths[i] * letter + 20, alignment: .leading).padding(.horizontal, 8).frame(minHeight: 38).contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
    }

    /// Up, down, and as it was in the file.
    private func sort(_ i: Int) {
        guard let sheet else { return }
        Haptics.tap()
        order = order?.column != i ? (i, true) : order?.up == true ? (i, false) : nil
        let all = Array(sheet.rows.dropFirst())
        guard let order else { rows = all; return }
        func cell(_ r: [String]) -> String { i < r.count ? r[i] : "" }
        let sorted = all.sorted { a, b in if let x = Double(cell(a)), let y = Double(cell(b)) { x < y } else { cell(a).localizedStandardCompare(cell(b)) == .orderedAscending } }
        rows = order.up ? sorted : sorted.reversed()
    }
}

/// A notebook: its words as a page, its code as code, and under it what came out.
struct NotebookFile: View {
    var text: String
    var place: Whereabouts
    @State private var book: Notebook?
    @State private var broken = false

    var body: some View {
        SwiftUI.Group {
            if let book {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(Array(book.cells.enumerated()), id: \.offset) { _, cell in view(cell, book.language) }
                    }
                    .padding(20).page()
                }
            } else if broken { Blank(.book, T.fileBroken) } else { ProgressView().controlSize(.large).frame(maxWidth: .infinity, maxHeight: .infinity) }
        }
        .background(Color(uiColor: .systemBackground))
        .task(id: text) { book = await Self.read(text); broken = book == nil }
    }

    @concurrent private static func read(_ text: String) async -> Notebook? { Notebook(Data(text.utf8)) }

    @ViewBuilder private func view(_ cell: Notebook.Cell, _ language: String) -> some View {
        switch cell.kind {
        case .markdown: ProseView(cell.text, in: place)
        case .raw: Text(cell.text).font(.footnote.monospaced()).foregroundStyle(.secondary)
        case .code:
            VStack(alignment: .leading, spacing: 8) {
                if !cell.text.isEmpty { CodeBlock(cell.text, language: cell.count.map { "\(language) [\($0)]" } ?? language, paints: language) }
                ForEach(Array(cell.outputs.enumerated()), id: \.offset) { _, output in
                    switch output {
                    case let .text(t): said(t, Theme.text2)
                    case let .trouble(t): said(t, Theme.bad.ink)
                    case let .markdown(t): ProseView(t, in: place)
                    case let .picture(d): if let image = UIImage(data: d) { Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: image.size.width).clipShape(.rect(cornerRadius: 8)).accessibilityLabel(T.commonPicture) }
                    case let .drawing(svg): DrawnOutput(svg: svg)
                    }
                }
            }
        }
    }

    private func said(_ text: String, _ color: Color) -> some View {
        ScrollView(.horizontal, showsIndicators: false) { Text(text.prefix(20_000)).font(.footnote.monospaced()).foregroundStyle(color).textSelection(.enabled).fixedSize() }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .padding(.leading, 12).overlay(alignment: .leading) { Capsule().fill(color.opacity(0.35)).frame(width: 2) }
    }

    private struct DrawnOutput: View {
        @Environment(\.colorScheme) private var scheme
        var svg: String
        @State private var image: UIImage?
        var body: some View {
            SwiftUI.Group { if let image { Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: image.size.width).accessibilityLabel(T.commonPicture) } else { Color.clear.frame(height: 40) } }
                .task(id: scheme) { image = await Pictures.drawn(Data(svg.utf8), dark: scheme == .dark) }
        }
    }
}
