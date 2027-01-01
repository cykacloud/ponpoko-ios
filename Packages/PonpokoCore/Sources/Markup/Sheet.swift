import Foundation

/// Rows of cells: a CSV file, or the JSON GitLab draws as a table.
public struct Sheet: Sendable, Hashable {
    public var rows: [[String]]
    public var width: Int { rows.lazy.map(\.count).max() ?? 0 }
    /// How many rows there are in the file, when not all of them were read.
    public var whole: Int

    /// Commas, semicolons or tabs: what the first line has most of. Quotes may hold any of them, and lines too.
    public init(csv: String, tabs: Bool = false, most: Int = 2000) {
        let bytes = Array((csv.hasPrefix("\u{FEFF}") ? csv.dropFirst() : csv[...]).utf8)
        var counts: [UInt8: Int] = [:], quoted = false
        for c in bytes { if c == 34 { quoted.toggle() } else if !quoted { if c == 10 { break }; if c == 44 || c == 59 || c == 9 { counts[c, default: 0] += 1 } } }
        let cut: UInt8 = tabs ? 9 : counts.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key ?? 44
        var out: [[String]] = [], row: [String] = [], cell: [UInt8] = [], n = 0, i = 0
        quoted = false
        func text() -> String { String(decoding: cell, as: UTF8.self) }
        func end() {
            if cell.last == 13 { cell.removeLast() }
            if row.isEmpty, cell.isEmpty { return }
            n += 1
            if out.count < most { out.append(row + [text()]) }
            row = []
            cell = []
        }
        while i < bytes.count {
            let c = bytes[i]
            if quoted {
                if c == 34 { if i + 1 < bytes.count, bytes[i + 1] == 34 { cell.append(34); i += 1 } else { quoted = false } } else { cell.append(c) }
            } else if c == 34, cell.isEmpty { quoted = true }
            else if c == cut { row.append(text()); cell = [] }
            else if c == 10 { end() }
            else { cell.append(c) }
            i += 1
        }
        end()
        rows = out
        whole = n
    }
}

/// A block of code called `json:table`: GitLab draws a table of what is in it.
struct JSONTable: Decodable {
    struct Field: Decodable {
        var key: String, label: String?
        init(from decoder: any Decoder) throws {
            if let plain = try? decoder.singleValueContainer().decode(String.self) { key = plain; return }
            let c = try decoder.container(keyedBy: CodingKeys.self)
            key = try c.decode(String.self, forKey: .key)
            label = try? c.decode(String.self, forKey: .label)
        }
        enum CodingKeys: CodingKey { case key, label }
    }
    struct Value: Decodable {
        var text: String
        init(from decoder: any Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let s = try? c.decode(String.self) { text = s } else if let b = try? c.decode(Bool.self) { text = String(b) }
            else if let n = try? c.decode(Int.self) { text = String(n) } else if let d = try? c.decode(Double.self) { text = String(d) } else { text = "" }
        }
    }
    var fields: [Field]?
    var items: [[String: Value]]
    var caption: String?
    var markdown: Bool?

    static func read(_ source: String) -> (titles: [String], rows: [[String]], caption: String?, markdown: Bool)? {
        guard let table = try? JSONDecoder().decode(JSONTable.self, from: Data(source.utf8)) else { return nil }
        // without a list of fields they stand as the first item has them
        func place(_ key: String) -> String.Index { source.range(of: "\"\(key)\"")?.lowerBound ?? source.endIndex }
        let fields = table.fields.map { $0.map { ($0.key, $0.label ?? title($0.key)) } } ?? (table.items.first.map { $0.keys.sorted { place($0) < place($1) } } ?? []).map { ($0, title($0)) }
        guard !fields.isEmpty else { return nil }
        return (fields.map(\.1), table.items.map { item in fields.map { item[$0.0]?.text ?? "" } }, table.caption, table.markdown == true)
    }
    private static func title(_ key: String) -> String { key.replacing("_", with: " ").prefix(1).uppercased() + key.replacing("_", with: " ").dropFirst() }
}
