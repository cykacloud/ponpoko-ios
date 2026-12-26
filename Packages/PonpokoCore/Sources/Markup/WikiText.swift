import Foundation

/// What only a wiki's Markdown has: `[[Page]]`, `[[words|page]]` and the mark for a table of contents.
public enum WikiText {
    /// The same text with ordinary links, outside of code.
    public static func plain(_ text: String) -> String {
        var fence: Substring?
        return text.split(separator: "\n", omittingEmptySubsequences: false).compactMap { line -> String? in
            let bare = line.drop { $0 == " " }
            if let open = fence { if bare.hasPrefix(open) { fence = nil }; return String(line) }
            if bare.hasPrefix("```") || bare.hasPrefix("~~~") { fence = bare.prefix(3); return String(line) }
            if ["[[_TOC_]]", "[TOC]"].contains(bare.trimmingCharacters(in: .whitespaces)) { return nil }
            guard line.contains("[[") else { return String(line) }
            // a pair of backticks keeps what is between them
            return line.split(separator: "`", omittingEmptySubsequences: false).enumerated().map { $0.offset % 2 == 1 ? String($0.element) : links(String($0.element)) }.joined(separator: "`")
        }
        .joined(separator: "\n")
    }

    private static func links(_ text: String) -> String {
        // from the root of the wiki, whatever folder the page itself is in
        text.replacing(/\[\[([^\[\]|]+)(?:\|([^\[\]|]+))?\]\]/) { m in
            let words = m.1.trimmingCharacters(in: .whitespaces), page = (m.2.map(String.init) ?? words).trimmingCharacters(in: .whitespaces)
            return "[\(words)](<\(page.contains("://") ? page : "/" + slug(page))>)"
        }
    }

    /// The way to a page by its title, as GitLab makes it: spaces become dashes, everything else stays.
    public static func slug(_ title: String) -> String { title.replacing(" ", with: "-") }
    /// And back, for a page whose title is only known by its address.
    public static func title(_ slug: String) -> String { (slug.split(separator: "/").last.map(String.init) ?? slug).replacing("-", with: " ") }
}
