import Foundation

/// A Jupyter notebook: its cells with what came out of them.
public struct Notebook: Sendable, Hashable {
    public enum Output: Sendable, Hashable { case text(String), picture(Data), drawing(String), markdown(String), trouble(String) }
    public struct Cell: Sendable, Hashable {
        public enum Kind: Sendable, Hashable { case code, markdown, raw }
        public var kind: Kind
        public var text: String
        /// Which run of the notebook it was, as in `In [3]`.
        public var count: Int?
        public var outputs: [Output]
    }
    public var language: String
    public var cells: [Cell]

    public init?(_ data: Data) {
        guard let all = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        // the third version kept its cells in sheets
        let found = all["cells"] as? [[String: Any]] ?? (all["worksheets"] as? [[String: Any]])?.flatMap { $0["cells"] as? [[String: Any]] ?? [] }
        guard let found else { return nil }
        let about = all["metadata"] as? [String: Any]
        language = ((about?["language_info"] as? [String: Any])?["name"] ?? (about?["kernelspec"] as? [String: Any])?["language"]) as? String ?? "python"
        cells = found.map { c in
            let kind: Cell.Kind = switch c["cell_type"] as? String { case "markdown": .markdown; case "code": .code; default: .raw }
            return Cell(kind: kind, text: Self.words(c["source"] ?? c["input"]), count: c["execution_count"] as? Int ?? c["prompt_number"] as? Int, outputs: (c["outputs"] as? [[String: Any]] ?? []).compactMap(Self.output))
        }
        .filter { !$0.text.isEmpty || !$0.outputs.isEmpty }
    }

    /// A text is one string or a list of its lines.
    private static func words(_ value: Any?) -> String { (value as? String) ?? (value as? [String])?.joined() ?? "" }

    private static func output(_ o: [String: Any]) -> Output? {
        func text(_ s: String) -> Output? { let clean = plain(s).trimmingCharacters(in: .newlines); return clean.isEmpty ? nil : .text(clean) }
        switch o["output_type"] as? String {
        case "stream": return text(words(o["text"]))
        case "error", "pyerr":
            let trace = (o["traceback"] as? [String])?.joined(separator: "\n") ?? ""
            return .trouble(plain(trace.isEmpty ? "\(o["ename"] as? String ?? ""): \(o["evalue"] as? String ?? "")" : trace))
        default:
            let data = o["data"] as? [String: Any] ?? o
            // the best there is: a picture, then words
            for name in ["image/png", "image/jpeg", "image/gif", "png", "jpeg"] { if let d = Data(base64Encoded: words(data[name]), options: .ignoreUnknownCharacters), !d.isEmpty { return .picture(d) } }
            if data["image/svg+xml"] != nil { return .drawing(words(data["image/svg+xml"])) }
            for name in ["text/markdown", "text/latex"] where data[name] != nil { return .markdown(words(data[name])) }
            // a table of numbers comes as HTML, and the reader of readmes reads it
            let html = words(data["text/html"])
            if html.contains("<table") { return .markdown(html.replacing(/(?m)^\s+/, with: "").replacing(/\n{2,}/, with: "\n")) }
            return text(words(data["text/plain"] ?? data["text"]))
        }
    }

    /// Without the colours of a terminal.
    private static func plain(_ s: String) -> String { s.contains("\u{1B}") ? s.replacing(/\x1B\[[0-9;]*[A-Za-z]/, with: "") : s }
}
