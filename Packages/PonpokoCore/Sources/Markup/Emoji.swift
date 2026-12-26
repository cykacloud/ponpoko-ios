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
        guard s.contains(":") else { return s }
        return s.replacing(/:([a-z0-9_+\-]+):/) { names[String($0.output.1)] ?? String($0.output.0) }
    }
}
