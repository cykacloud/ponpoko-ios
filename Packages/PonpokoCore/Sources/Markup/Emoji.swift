import Foundation

/// Emoji by the names GitLab gives them.
public enum Emoji {
    static let names: [String: String] = Bundle.module.url(forResource: "emoji", withExtension: "json")
        .flatMap { try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: $0)) } ?? [:]

    public static func named(_ name: String) -> String? { names[name] }

    /// `:tada:` in a text becomes the picture; a name nobody knows stays as it is written.
    static func shown(_ s: String) -> String {
        guard s.contains(":") else { return s }
        return s.replacing(/:([a-z0-9_+\-]+):/) { names[String($0.output.1)] ?? String($0.output.0) }
    }
}
