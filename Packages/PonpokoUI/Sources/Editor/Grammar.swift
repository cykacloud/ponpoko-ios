import Runestone
import TreeSitterBashRunestone
import TreeSitterCPPRunestone
import TreeSitterCRunestone
import TreeSitterCSharpRunestone
import TreeSitterCSSRunestone
import TreeSitterGoRunestone
import TreeSitterHTMLRunestone
import TreeSitterJavaRunestone
import TreeSitterJavaScriptRunestone
import TreeSitterJSONRunestone
import TreeSitterLuaRunestone
import TreeSitterMarkdownInlineRunestone
import TreeSitterMarkdownRunestone
import TreeSitterPHPRunestone
import TreeSitterPythonRunestone
import TreeSitterRubyRunestone
import TreeSitterRustRunestone
import TreeSitterSCSSRunestone
import TreeSitterSQLRunestone
import TreeSitterSvelteRunestone
import TreeSitterSwiftRunestone
import TreeSitterTOMLRunestone
import TreeSitterTSXRunestone
import TreeSitterTypeScriptRunestone
import TreeSitterYAMLRunestone

/// What the editor knows of a file by its name: how to colour it, what a comment is in it, which signs are worth a key.
public nonisolated struct Grammar: Sendable, Hashable {
    public var id: String
    /// Before and after a line that is a comment.
    var comment: (String, String)?
    public var keys: [String]

    public static func == (a: Grammar, b: Grammar) -> Bool { a.id == b.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }

    public init(path: String) {
        let name = path.split(separator: "/").last.map { $0.lowercased() } ?? ""
        let end = name.split(separator: ".").last.map(String.init) ?? ""
        id = switch end {
        case "sh", "bash", "zsh", "env", "envrc", "bashrc", "zshrc": "bash"
        case "c", "h": "c"
        case "cc", "cpp", "cxx", "hpp", "hh", "hxx", "ino": "cpp"
        case "cs", "csx": "csharp"
        case "htm", "html", "xhtml", "vue", "xml", "svg", "plist", "xib", "storyboard": "html"
        case "js", "mjs", "cjs", "jsx": "javascript"
        case "json", "jsonc", "webmanifest", "resolved", "xcstrings": "json"
        case "md", "markdown", "mdown", "mdx": "markdown"
        case "py", "pyi": "python"
        case "rb", "rake", "gemspec", "podspec", "ru": "ruby"
        case "rs": "rust"
        case "scss", "sass": "scss"
        case "ts", "mts", "cts": "typescript"
        case "yml", "yaml": "yaml"
        case "css", "go", "java", "lua", "php", "sql", "svelte", "swift", "toml", "tsx": end
        case "kt", "kts", "gradle", "groovy", "dart", "scala", "zig", "m", "mm", "metal", "glsl", "hlsl", "proto": "slashes"
        case "dockerfile", "makefile", "mk", "conf", "ini", "properties", "gitignore", "dockerignore", "editorconfig", "r", "ex", "exs", "tf", "hcl", "nix", "graphql", "gql": "hashes"
        default: ["gemfile", "rakefile", "podfile", "fastfile", "brewfile"].contains(name) ? "ruby" : name.hasPrefix("dockerfile") || name.hasPrefix("makefile") ? "hashes" : name.hasPrefix(".env") ? "bash" : "plain"
        }
        comment = switch id {
        case "bash", "python", "ruby", "yaml", "toml", "hashes": ("# ", "")
        case "sql", "lua": ("-- ", "")
        case "html", "markdown", "svelte": ("<!-- ", " -->")
        case "css": ("/* ", " */")
        case "json", "plain": nil
        default: ("// ", "")
        }
        keys = switch id {
        case "markdown": ["#", "*", "_", "`", "[", "]", "(", ")", "-", ">", "|", "!", "~", ":"]
        case "yaml", "toml": [":", "-", "\"", "'", "#", "$", "{", "}", "[", "]", "|", ">", "&", "*", "/"]
        case "html", "svelte": ["<", ">", "/", "=", "\"", "'", "{", "}", "(", ")", ";", ":", "-", "&", "!"]
        case "bash": ["$", "\"", "'", "|", "&", ";", "(", ")", "{", "}", "[", "]", "=", "/", "\\", ">", "<", "-", "`"]
        case "python": [":", "(", ")", "[", "]", "{", "}", "\"", "'", "_", "=", ".", "#", "@", "+", "-", "*", "/", "<", ">"]
        case "json": ["\"", ":", ",", "{", "}", "[", "]", "-"]
        case "plain": ["/", "-", "_", ":", "=", "\"", "'", "(", ")", "#", "*", "."]
        default: ["{", "}", "(", ")", "[", "]", "\"", "'", ";", ":", "=", ".", "_", "<", ">", "/", "|", "&", "!", "?", "+", "-", "*", "$", "@", "\\"]
        }
    }

    /// Whether the editor itself can colour it.
    public var colours: Bool { language != nil }
    var language: TreeSitterLanguage? { Self.language(id) }

    static func language(_ name: String) -> TreeSitterLanguage? {
        switch name.lowercased() {
        case "bash", "sh", "shell", "zsh": .bash
        case "c": .c
        case "cpp", "c++": .cpp
        case "csharp", "cs": .cSharp
        case "css": .css
        case "go": .go
        case "html", "xml": .html
        case "java": .java
        case "javascript", "js", "jsx": .javaScript
        case "json": .json
        case "lua": .lua
        case "markdown", "md": .markdown
        case "markdown_inline": .markdownInline
        case "php": .php
        case "python", "py": .python
        case "ruby", "rb": .ruby
        case "rust", "rs": .rust
        case "scss": .scss
        case "sql": .sql
        case "svelte": .svelte
        case "swift": .swift
        case "toml": .toml
        case "tsx": .tsx
        case "typescript", "ts": .typeScript
        case "yaml", "yml": .yaml
        default: nil
        }
    }
}

/// A language inside another one: a script in a page, code in a README.
nonisolated final class Inner: TreeSitterLanguageProvider {
    func treeSitterLanguage(named name: String) -> TreeSitterLanguage? { Grammar.language(name) }
}
