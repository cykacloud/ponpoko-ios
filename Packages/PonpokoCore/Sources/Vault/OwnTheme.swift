import Foundation

/// Colours for code brought from a theme file of VS Code.
public struct OwnTheme: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var name: String
    public var dark: Bool
    public var paper, ink, dim, comment, string, number, word, type, function, tag: UInt32

    public enum Trouble: Error { case notTheme }

    /// Reads `*-color-theme.json`. Such files have comments and commas after the last item, as VS Code allows.
    public init(vscode data: Data, name file: String) throws {
        struct File: Decodable {
            struct Rule: Decodable {
                var scopes: [String], colour: String?
                enum Keys: String, CodingKey { case scope, settings }
                struct Settings: Decodable { var foreground: String? }
                init(from decoder: any Decoder) throws {
                    let c = try decoder.container(keyedBy: Keys.self)
                    let list = (try? c.decode([String].self, forKey: .scope)) ?? (try? c.decode(String.self, forKey: .scope)).map { [$0] } ?? []
                    scopes = list.flatMap { $0.split(separator: ",") }.map { $0.trimmingCharacters(in: .whitespaces) }
                    colour = (try? c.decode(Settings.self, forKey: .settings))?.foreground
                }
            }
            var name: String?, type: String?, colors: [String: String?]?, tokenColors: [Rule]?
        }
        guard let text = String(data: data, encoding: .utf8), let read = try? JSONDecoder().decode(File.self, from: Data(Self.plain(text).utf8)), let rules = read.tokenColors, !rules.isEmpty else { throw Trouble.notTheme }
        func shell(_ key: String) -> String? { read.colors?[key] ?? nil }
        let ground = shell("editor.background").flatMap { Self.colour($0, over: 0) }
        dark = read.type.map { $0 != "light" } ?? ground.map { Self.light($0) < 0.5 } ?? true
        let paper = ground ?? (dark ? 0x1E1E1E : 0xFFFFFF)
        /// The rule that names the most of a scope wins, and of equal ones the last.
        func token(_ scopes: String...) -> UInt32? {
            for scope in scopes {
                var best: (Int, String)?
                for rule in rules { if let colour = rule.colour { for s in rule.scopes where !s.contains(" ") && (scope == s || scope.hasPrefix(s + ".")) && s.count >= best?.0 ?? 0 { best = (s.count, colour) } } }
                if let best, let colour = Self.colour(best.1, over: paper) { return colour }
            }
            return nil
        }
        let ink = shell("editor.foreground").flatMap { Self.colour($0, over: paper) } ?? rules.first { $0.scopes.isEmpty }?.colour.flatMap { Self.colour($0, over: paper) } ?? (dark ? 0xD4D4D4 : 0x1F1F1F)
        let title = read.name ?? file.replacingOccurrences(of: "-color-theme", with: "")
        id = "own " + title
        name = title
        self.paper = paper
        self.ink = ink
        comment = token("comment.line.double-slash", "comment") ?? Self.mix(ink, paper, 0.45)
        dim = shell("editorLineNumber.foreground").flatMap { Self.colour($0, over: paper) } ?? comment
        string = token("string.quoted.double", "string") ?? ink
        number = token("constant.numeric.decimal", "constant.language", "constant") ?? ink
        word = token("keyword.control.flow", "keyword", "storage.type", "storage") ?? ink
        type = token("entity.name.type.class", "support.class", "support.type", "entity.name.class") ?? ink
        function = token("entity.name.function.member", "support.function", "meta.function-call") ?? ink
        tag = token("entity.name.tag.html", "variable.language") ?? word
    }

    /// `#RGB`, `#RRGGBB` or `#RRGGBBAA`: what shines through is mixed with the paper once and for all.
    static func colour(_ text: String, over paper: UInt32) -> UInt32? {
        var hex = text.trimmingCharacters(in: .whitespaces)
        guard hex.hasPrefix("#") else { return nil }
        hex.removeFirst()
        if hex.count == 3 || hex.count == 4 { hex = hex.map { "\($0)\($0)" }.joined() }
        guard let n = UInt32(hex, radix: 16) else { return nil }
        if hex.count == 8 { return mix(paper, n >> 8, Double(n & 0xFF) / 255) }
        return hex.count == 6 ? n : nil
    }
    private static func mix(_ a: UInt32, _ b: UInt32, _ part: Double) -> UInt32 {
        [16, 8, 0].reduce(UInt32(0)) { out, shift in
            let x = Double(a >> UInt32(shift) & 0xFF), y = Double(b >> UInt32(shift) & 0xFF)
            return out | UInt32((x + (y - x) * part).rounded()) << UInt32(shift)
        }
    }
    private static func light(_ c: UInt32) -> Double { (0.299 * Double(c >> 16 & 0xFF) + 0.587 * Double(c >> 8 & 0xFF) + 0.114 * Double(c & 0xFF)) / 255 }

    /// JSON without comments and without the commas that nothing follows.
    static func plain(_ text: String) -> String {
        var out: [Character] = [], inside = false
        let all = Array(text)
        var i = 0
        while i < all.count {
            let c = all[i], next = i + 1 < all.count ? all[i + 1] : " "
            if inside {
                out.append(c)
                if c == "\\" { out.append(next); i += 1 } else if c == "\"" { inside = false }
            } else if c == "\"" { inside = true; out.append(c) } else if c == "/", next == "/" {
                while i < all.count, !all[i].isNewline { i += 1 }
                continue
            } else if c == "/", next == "*" {
                i += 2
                while i + 1 < all.count, !(all[i] == "*" && all[i + 1] == "/") { i += 1 }
                i += 1
            } else if c == "}" || c == "]" {
                var last = out.count - 1
                while last >= 0, out[last].isWhitespace { last -= 1 }
                if last >= 0, out[last] == "," { out.remove(at: last) }
                out.append(c)
            } else { out.append(c) }
            i += 1
        }
        return String(out)
    }
}
