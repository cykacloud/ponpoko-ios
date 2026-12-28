import Design
import Markup
import Observation
@preconcurrency import Runestone
import SwiftUI
import Texts
import UIKit

/// One open text and the view that shows it. The view lives as long as the text does, so the cursor, the undos and the
/// place on the page stay when SwiftUI draws the screen again.
@Observable
public final class Source {
    public let grammar: Grammar
    public private(set) var line = 1
    public private(set) var column = 1
    public private(set) var canUndo = false
    public private(set) var canRedo = false
    public private(set) var isTyping = false
    public private(set) var ready = false
    /// Whether there is anything to fold.
    public private(set) var folds = false
    public var isEditable = false { didSet { guard isEditable != oldValue else { return }; view.isEditable = isEditable; view.lineSelectionDisplayType = isEditable ? .line : .disabled; if !isEditable { view.resignFirstResponder() } } }
    /// Told a moment after the person stops typing.
    @ObservationIgnored public var changed: ((String) -> Void)?
    @ObservationIgnored let view = TextView()
    @ObservationIgnored private let watcher = Watcher()
    @ObservationIgnored private var saying: Task<Void, Never>?

    public init(_ text: String, path: String, editable: Bool = false, line: Int? = nil) {
        grammar = Grammar(path: path)
        view.editorDelegate = watcher
        watcher.source = self
        view.isEditable = false
        view.lineSelectionDisplayType = .disabled
        view.alwaysBounceVertical = true
        view.gutterLeadingPadding = 8
        view.gutterTrailingPadding = 12
        view.textContainerInset = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 16)
        view.lineHeightMultiplier = 1.28
        view.keyboardDismissMode = .interactive
        view.isFindInteractionEnabled = true
        view.autocorrectionType = .no
        view.autocapitalizationType = .none
        view.smartQuotesType = .no
        view.smartDashesType = .no
        view.smartInsertDeleteType = .no
        view.spellCheckingType = grammar.id == "markdown" ? .default : .no
        view.characterPairs = [Pair("(", ")"), Pair("[", "]"), Pair("{", "}"), Pair("\"", "\""), Pair("`", "`")]
        if grammar.id != "markdown", grammar.id != "plain" { view.characterPairs.append(Pair("'", "'")) }
        view.setFoldLabels(fold: { "\(T.editorFold), \($0)" }, unfold: { "\(T.editorUnfold), \($0)" })
        isEditable = editable
        view.isEditable = editable
        view.lineSelectionDisplayType = editable ? .line : .disabled
        dress()
        Task { await fill(text, line) }
    }

    public var text: String { view.text }

    private func fill(_ text: String, _ line: Int?) async {
        let look = Colours(Look.shared)
        let box = await Self.parse(text, grammar, look)
        view.setState(box.state)
        fold(box.folds)
        switch Look.shared.indent {
        case .two: view.indentStrategy = .space(length: 2)
        case .four: view.indentStrategy = .space(length: 4)
        case .eight: view.indentStrategy = .space(length: 8)
        case .tab: view.indentStrategy = .tab(length: 4)
        case .file: asItStands()
        }
        ready = true
        if let line, line > 1 {
            // the view needs its size to know where a line is
            try? await Task.sleep(for: .milliseconds(60))
            _ = view.goToLine(line - 1)
            show(line)
        }
    }

    private func asItStands() {
        switch view.detectIndentStrategy() {
        case .tab: view.indentStrategy = .tab(length: 4)
        case let .space(n): view.indentStrategy = .space(length: n)
        case .unknown: view.indentStrategy = ["yaml", "json", "html", "css", "scss", "javascript", "typescript", "tsx", "svelte", "ruby"].contains(grammar.id) ? .space(length: 2) : .space(length: 4)
        }
    }

    private nonisolated struct Box: @unchecked Sendable { let state: TextViewState, folds: [ClosedRange<Int>] }
    /// A long file is read off the main thread.
    @concurrent private static func parse(_ text: String, _ grammar: Grammar, _ look: Colours) async -> Box {
        // past this the grammar would hold the whole phone up
        if text.utf16.count < 1_500_000, let language = grammar.language { return Box(state: TextViewState(text: text, theme: look, language: language, languageProvider: Inner()), folds: await folds(of: text, grammar)) }
        return Box(state: TextViewState(text: text, theme: look), folds: await folds(of: text, grammar))
    }

    @concurrent private static func folds(of text: String, _ grammar: Grammar) async -> [ClosedRange<Int>] {
        text.utf16.count < 1_500_000 ? Folds.find(in: text, grammar.id == "markdown" ? .markdown : grammar.id == "yaml" ? .yaml : .code) : []
    }
    private func fold(_ found: [ClosedRange<Int>]) {
        view.setFoldRegions(found)
        folds = !found.isEmpty
        makeRoom()
    }
    /// The arrows stand between the numbers and the text, and grow with the letters.
    private func makeRoom() {
        let room: CGFloat = folds ? max(20, (view.theme.lineNumberFont.pointSize * 1.4).rounded()) : 12
        if view.gutterTrailingPadding != room { view.gutterTrailingPadding = room }
    }

    private func show(_ line: Int) {
        guard let start = view.location(at: TextLocation(lineNumber: line - 1, column: 0)) else { return }
        let rest = (view.text as NSString).lineRange(for: NSRange(location: start, length: 0))
        view.highlightedRanges = [HighlightedRange(id: "asked", range: rest, color: UIColor(Theme.accent).withAlphaComponent(0.18), cornerRadius: 4)]
    }

    /// The person's font and colours, again when they change.
    public func dress() {
        let look = Look.shared
        view.theme = Colours(look)
        view.backgroundColor = UIColor(look.code.paper)
        view.isLineWrappingEnabled = look.codeWraps
        view.showLineNumbers = look.numbers
        view.showTabs = look.invisibles
        view.showSpaces = look.invisibles
        view.showNonBreakingSpaces = look.invisibles
        view.showLineBreaks = look.invisibles
        view.insertionPointColor = UIColor(Theme.accent)
        view.selectionBarColor = UIColor(Theme.accent)
        view.selectionHighlightColor = UIColor(Theme.accent).withAlphaComponent(0.25)
        makeRoom()
    }

    // MARK: what keys do

    public func write() { isEditable = true; view.becomeFirstResponder() }
    public func rest() { view.resignFirstResponder() }
    public func insert(_ sign: String) { view.insertText(sign) }
    public func indent() { view.shiftRight(); told() }
    public func outdent() { view.shiftLeft(); told() }
    public func up() { view.moveSelectedLinesUp(); told() }
    public func down() { view.moveSelectedLinesDown(); told() }
    public func undo() { view.undoManager?.undo(); told() }
    public func redo() { view.undoManager?.redo(); told() }
    public func foldHere() { view.foldSelectedLine() }
    public func unfoldHere() { view.unfoldSelectedLine() }
    public func foldAll() { view.foldAll() }
    public func unfoldAll() { view.unfoldAll() }
    public func find(replacing: Bool = false) { view.findInteraction?.presentFindNavigator(showingReplace: replacing) }
    public func go(to line: Int) { _ = view.goToLine(max(0, line - 1)); show(line) }
    public var lines: Int { view.text.unicodeScalars.count { $0 == "\n" } + 1 }

    /// Makes the chosen lines a comment, or no longer one.
    public func comment() {
        guard let (open, close) = grammar.comment else { return }
        let all = view.text as NSString, range = all.lineRange(for: view.selectedRange)
        var lines = all.substring(with: range).components(separatedBy: "\n")
        let last = lines.last == "" ? lines.removeLast() : nil
        let bare = open.trimmingCharacters(in: .whitespaces), full = lines.filter { !$0.allSatisfy(\.isWhitespace) }
        let off = !full.isEmpty && full.allSatisfy { $0.trimmingCharacters(in: .whitespaces).hasPrefix(bare) }
        let depth = full.map { $0.prefix { $0 == " " || $0 == "\t" }.count }.min() ?? 0
        lines = lines.map { line in
            guard !line.allSatisfy(\.isWhitespace) else { return line }
            if off {
                var line = line
                if let r = line.range(of: open) ?? line.range(of: bare) { line.removeSubrange(r) }
                if !close.isEmpty, let r = line.range(of: close, options: .backwards) { line.removeSubrange(r) }
                return line
            }
            return line.prefix(depth) + open + line.dropFirst(depth) + close
        }
        let new = lines.joined(separator: "\n") + (last == nil ? "" : "\n")
        view.replace(range, withText: new)
        view.selectedRange = NSRange(location: range.location, length: max(0, (new as NSString).length - (last == nil ? 0 : 1)))
        told()
    }

    fileprivate func told() {
        canUndo = view.undoManager?.canUndo ?? false
        canRedo = view.undoManager?.canRedo ?? false
        if !view.highlightedRanges.isEmpty { view.highlightedRanges = [] }
        saying?.cancel()
        saying = Task {
            guard (try? await Task.sleep(for: .milliseconds(350))) != nil else { return }
            say()
            let text = view.text
            let found = await Self.folds(of: text, grammar)
            // written on in the meantime: another look comes after it
            if !Task.isCancelled, view.text.utf16.count == text.utf16.count { fold(found) }
        }
    }
    /// Says what is written at once: the screen is closing.
    public func say() { if isEditable, ready { changed?(view.text) } }

    fileprivate func moved() {
        guard let at = view.textLocation(at: view.selectedRange.location) else { return }
        if line != at.lineNumber + 1 { line = at.lineNumber + 1 }
        if column != at.column + 1 { column = at.column + 1 }
    }
    fileprivate func typing(_ on: Bool) { isTyping = on }
}

private struct Pair: CharacterPair {
    let leading, trailing: String
    init(_ a: String, _ b: String) { leading = a; trailing = b }
}

private final class Watcher: TextViewDelegate {
    weak var source: Source?
    func textViewDidChange(_ textView: TextView) { source?.told() }
    func textViewDidChangeSelection(_ textView: TextView) { source?.moved() }
    func textViewDidBeginEditing(_ textView: TextView) { source?.typing(true) }
    func textViewDidEndEditing(_ textView: TextView) { source?.typing(false) }
}

/// The code's colours as Runestone asks for them.
private nonisolated final class Colours: Runestone.Theme, @unchecked Sendable {
    let font: UIFont
    let textColor, gutterBackgroundColor, gutterHairlineColor, lineNumberColor, selectedLineBackgroundColor, selectedLinesLineNumberColor, selectedLinesGutterBackgroundColor: UIColor
    let invisibleCharactersColor, pageGuideHairlineColor, pageGuideBackgroundColor, markedTextBackgroundColor: UIColor
    let lineNumberFont: UIFont
    let gutterHairlineWidth: CGFloat = 0
    private let code: CodeTheme

    @MainActor init(_ look: Look) {
        code = look.code
        font = Mono.code(look.codeSize, face: look.codeFace, ligatures: look.ligatures)
        lineNumberFont = font
        textColor = UIColor(look.code.ink)
        lineNumberColor = UIColor(look.code.dim)
        gutterBackgroundColor = UIColor(look.code.paper)
        gutterHairlineColor = .clear
        selectedLineBackgroundColor = .tertiarySystemFill
        selectedLinesGutterBackgroundColor = .tertiarySystemFill
        selectedLinesLineNumberColor = UIColor(Design.Theme.accent)
        invisibleCharactersColor = .tertiaryLabel
        pageGuideHairlineColor = .clear
        pageGuideBackgroundColor = .clear
        markedTextBackgroundColor = .systemFill
    }

    func textColor(for name: String) -> UIColor? {
        let words = name.split(separator: ".")
        return switch words.first {
        case "comment": code.color(.comment)
        case "string", "character", "escape", "regexp": code.color(.string)
        case "number", "float", "boolean": code.color(.number)
        case "constant": words.contains("builtin") ? code.color(.word) : code.color(.number)
        case "keyword", "conditional", "repeat", "include", "exception", "storageclass": code.color(.word)
        case "variable" where words.contains("builtin"): code.color(.word)
        case "type", "constructor", "namespace", "module": code.color(.type)
        case "function", "method": code.color(.function)
        case "property", "attribute", "label", "field": code.color(.function)
        case "tag": code.color(.tag)
        case "text" where words.contains("title"), "markup" where words.contains("heading"): code.color(.word)
        case "text" where words.contains("uri") || words.contains("reference"): code.color(.function)
        case "text" where words.contains("literal"): code.color(.string)
        default: nil
        }
    }
    func fontTraits(for name: String) -> FontTraits { name.hasSuffix("title") || name.hasSuffix("strong") ? .bold : name.hasSuffix("emphasis") ? .italic : [] }
}

/// The text itself, from edge to edge.
public struct SourceView: View {
    var source: Source
    public init(_ source: Source) { self.source = source }
    // another source is another view: this one has its own
    public var body: some View { Holder(source: source).id(ObjectIdentifier(source)) }

    private struct Holder: UIViewRepresentable {
        var source: Source
        func makeUIView(context: Context) -> UIView { source.view }
        func updateUIView(_ view: UIView, context: Context) {}
    }
}

public extension View {
    /// The column of numbers is a layer of its own, and the blur of a bar passes it by: the numbers would stand sharp among
    /// the clock and the buttons. So the text begins where the bar ends, on ground of the same colour.
    func underBar() -> some View { ignoresSafeArea(.container, edges: [.horizontal, .bottom]).onPaper(Look.shared.code) }
}
