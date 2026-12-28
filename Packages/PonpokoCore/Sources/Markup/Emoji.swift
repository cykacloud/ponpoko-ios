import Foundation

/// Emoji by the names GitLab gives them.
public enum Emoji {
    static let names: [String: String] = Bundle.module.url(forResource: "emoji", withExtension: "json")
        .flatMap { try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: $0)) } ?? [:]

    public static func named(_ name: String) -> String? { names[name] }

    /// Names with this in them; those that start with it first.
    public static func all(matching word: String, most: Int) -> [String] {
        let found = names.keys.filter { $0.contains(word) }.sorted { ($0.hasPrefix(word) ? 0 : 1, $0.count, $0) < ($1.hasPrefix(word) ? 0 : 1, $1.count, $1) }
        // one picture has several names
        var seen: Set<String> = []
        return Array(found.lazy.filter { seen.insert(names[$0]!).inserted }.prefix(most))
    }

    /// `:tada:` in a text becomes the picture; a name nobody knows stays as it is written.
    static func shown(_ s: String) -> String {
        guard s.utf8.contains(58) else { return s }
        var out = "", from = s.startIndex, at = from
        while let start = s.utf8[at...].firstIndex(of: 58) {
            let next = s.utf8.index(after: start)
            guard let end = s.utf8[next...].firstIndex(where: { !($0 >= 97 && $0 <= 122 || $0 >= 48 && $0 <= 57 || $0 == 95 || $0 == 43 || $0 == 45) }) else { break }
            if s.utf8[end] == 58, end > next, let picture = names[String(s[next..<end])] {
                out += s[from..<start] + picture
                from = s.utf8.index(after: end)
                at = from
            } else { at = end > next || s.utf8[end] != 58 ? end : next }
        }
        return from == s.startIndex ? s : out + s[from...]
    }
}
