import Foundation

/// Colours for code where it is only read: diffs, snippets, blocks in a text. One small reader for all languages: fast,
/// and content with a piece of a file. What it doesn't know stays plain. The editor has Tree-sitter for whole files.
public enum Highlight {
    public enum Mark: Sendable, Hashable, CaseIterable { case comment, string, number, word, type, function, tag, added, removed }

    public struct Span: Sendable, Hashable {
        public var mark: Mark
        public var range: NSRange
    }

    private static let most = 200_000

    private static let words: [String: Set<String>] = {
        func w(_ s: String) -> Set<String> { Set(s.split(separator: " ").map(String.init)) }
        let c = "if else for while do switch case default break continue return true false null this new void int float double char long short const static struct enum class public private protected try catch finally throw import package extends implements interface abstract final super instanceof boolean byte"
        return [
            "js": w("if else for while do switch case default break continue return true false null undefined this new const let var function class extends import export from as async await yield try catch finally throw typeof instanceof in of delete void static get set super interface type enum implements readonly namespace declare public private protected abstract satisfies keyof"),
            "rust": w("as async await break const continue crate dyn else enum extern false fn for if impl in let loop match mod move mut pub ref return self Self static struct super trait true type unsafe use where while macro_rules"),
            "swift": w("actor any as associatedtype async await break case catch class continue default defer deinit do else enum extension fallthrough false fileprivate final for func get guard if import in indirect init inout internal is lazy let mutating nil nonisolated open override private protocol public repeat rethrows return self Self set some static struct subscript super switch throw throws true try typealias unowned var weak where while"),
            "python": w("and as assert async await break class continue def del elif else except False finally for from global if import in is lambda None nonlocal not or pass raise return True try while with yield match case self print"),
            "go": w("break case chan const continue default defer else fallthrough for func go goto if import interface map package range return select struct switch type var true false nil string int error bool"),
            "sh": w("if then else elif fi for while until do done case esac function in return exit export local readonly set unset echo cd source sudo trap"),
            "sql": w("select from where and or not null insert into values update set delete create table index view drop alter add primary key foreign references join left right inner outer full on as group by order having limit offset distinct union all case when then else end exists in like between is asc desc default unique with returning begin commit rollback integer text real blob varchar boolean"),
            "ruby": w("def end if else elsif unless while until for in do class module return yield begin rescue ensure nil true false self require attr_accessor puts then case when and or not lambda proc"),
            "php": w("function class public private protected static return if else elseif foreach for while do switch case break continue new null true false echo use namespace extends implements interface trait try catch throw as fn match abstract final const"),
            "c": w(c + " auto extern typedef union unsigned signed sizeof goto include define using namespace template typename virtual override nullptr bool string var async await foreach in out ref val fun when object data sealed companion suspend is as lateinit by constructor init"),
        ]
    }()

    private static func family(_ lang: String) -> (words: String, hash: Bool, slashes: Bool)? {
        switch lang.lowercased() {
        case "js", "javascript", "jsx", "ts", "typescript", "tsx", "react", "mjs": ("js", false, true)
        case "rust", "rs": ("rust", false, true)
        case "swift": ("swift", false, true)
        case "python", "py": ("python", true, false)
        case "go", "golang": ("go", false, true)
        case "sh", "bash", "zsh", "shell", "fish", "dockerfile", "docker", "makefile", "make": ("sh", true, false)
        case "yaml", "yml", "toml", "ini", "env", "conf", "properties": ("", true, false)
        case "sql": ("sql", false, true)
        case "ruby", "rb": ("ruby", true, false)
        case "php": ("php", true, true)
        case "c", "cpp", "c++", "h", "hpp", "cs", "csharp", "java", "kotlin", "kt", "scala", "dart", "objc", "objectivec": ("c", false, true)
        case "json", "json5", "jsonc": ("json", false, true)
        case "css", "scss", "less": ("css", false, true)
        default: nil
        }
    }

    public static func spans(_ code: String, lang: String) -> [Span] {
        let s = Array(code.utf16)
        guard s.count <= most else { return [] }
        var out: [Span] = []
        switch lang.lowercased() {
        case "html", "xml", "svg", "vue", "htm", "svelte", "plist": markup(s, &out)
        case "diff", "patch": diff(s, &out)
        default:
            guard let f = family(lang) else { return [] }
            read(s, 0, s.count, f, &out)
        }
        return out
    }

    private static func u(_ c: Character) -> UInt16 { c.utf16.first! }
    private static let nl = u("\n"), quote = u("\""), apos = u("'"), tick = u("`"), slash = u("/"), star = u("*"), back = u("\\")
    private static let lt = u("<"), gt = u(">"), dash = u("-"), hash = u("#"), plus = u("+"), colon = u(":"), paren = u("("), dot = u(".")

    private static func isLetter(_ c: UInt16) -> Bool { (c >= 97 && c <= 122) || (c >= 65 && c <= 90) || c == 95 || c == 36 || c >= 0xC0 }
    private static func isDigit(_ c: UInt16) -> Bool { c >= 48 && c <= 57 }
    private static func starts(_ s: [UInt16], _ i: Int, _ end: Int, _ w: String) -> Bool {
        let w = Array(w.utf16)
        return i + w.count <= end && (0..<w.count).allSatisfy { s[i + $0] == w[$0] || (s[i + $0] | 32) == w[$0] }
    }

    private static func read(_ s: [UInt16], _ from: Int, _ end: Int, _ f: (words: String, hash: Bool, slashes: Bool), _ out: inout [Span]) {
        let known = words[f.words] ?? []
        let sql = f.words == "sql", json = f.words == "json", css = f.words == "css"
        var i = from
        func add(_ m: Mark, _ a: Int, _ b: Int) { if b > a { out.append(Span(mark: m, range: NSRange(location: a, length: b - a))) } }
        func line(_ a: Int) -> Int { var j = a; while j < end, s[j] != nl { j += 1 }; return j }
        while i < end {
            let c = s[i], next = i + 1 < end ? s[i + 1] : 0
            if (f.slashes && !sql && c == slash && next == slash && !css) || (sql && c == dash && next == dash)
                || (f.hash && c == hash && (i == from || s[i - 1] <= 32)) {
                let j = line(i)
                add(.comment, i, j)
                i = j
            } else if f.slashes, c == slash, next == star {
                var j = i + 2
                while j + 1 < end, !(s[j] == star && s[j + 1] == slash) { j += 1 }
                j = min(end, j + 2)
                add(.comment, i, j)
                i = j
            } else if c == quote || c == tick || (c == apos && !(f.words == "rust" && i + 2 < end && s[i + 2] != apos && s[i + 1] != back)) {
                let long = f.words == "python" && i + 2 < end && s[i + 1] == c && s[i + 2] == c
                var j = i + (long ? 3 : 1)
                while j < end {
                    if s[j] == back { j += 2; continue }
                    if long {
                        if j + 2 < end, s[j] == c, s[j + 1] == c, s[j + 2] == c { j += 3; break }
                    } else if s[j] == c {
                        j += 1
                        break
                    } else if s[j] == nl, c != tick {
                        break
                    }
                    j += 1
                }
                j = min(j, end)
                var k = j
                while json, k < end, s[k] == 32 { k += 1 }
                add(json && k < end && s[k] == colon ? .type : .string, i, j)
                i = j
            } else if isDigit(c), i == from || !isLetter(s[i - 1]) {
                var j = i + 1
                while j < end, isDigit(s[j]) || isLetter(s[j]) && s[j] < 128 || s[j] == dot && j + 1 < end && isDigit(s[j + 1]) { j += 1 }
                add(.number, i, j)
                i = j
            } else if isLetter(c) {
                var j = i + 1
                while j < end, isLetter(s[j]) || isDigit(s[j]) || css && s[j] == dash { j += 1 }
                let w = String(decoding: s[i..<j], as: UTF16.self)
                var k = j
                while k < end, s[k] == 32 { k += 1 }
                if known.contains(sql ? w.lowercased() : w) {
                    add(.word, i, j)
                } else if json {
                    if ["true", "false", "null"].contains(w) { add(.word, i, j) }
                } else if css || f.words.isEmpty {
                    if k < end, s[k] == colon || f.words.isEmpty && s[k] == u("=") { add(.type, i, j) }
                } else if j < end, s[j] == paren {
                    add(.function, i, j)
                } else if c >= 65, c <= 90 {
                    add(.type, i, j)
                }
                i = j
            } else {
                i += 1
            }
        }
    }

    private static func markup(_ s: [UInt16], _ out: inout [Span]) {
        let end = s.count
        var i = 0
        func add(_ m: Mark, _ a: Int, _ b: Int) { if b > a { out.append(Span(mark: m, range: NSRange(location: a, length: b - a))) } }
        while i < end {
            guard s[i] == lt else { i += 1; continue }
            if starts(s, i, end, "<!--") {
                var j = i + 4
                while j < end, !starts(s, j, end, "-->") { j += 1 }
                j = min(end, j + 3)
                add(.comment, i, j)
                i = j
                continue
            }
            var j = i + 1
            while j < end, s[j] == slash || s[j] == u("!") || s[j] == u("?") { j += 1 }
            let name = j
            while j < end, isLetter(s[j]) || isDigit(s[j]) || s[j] == dash || s[j] == colon { j += 1 }
            guard j > name else { i += 1; continue }
            add(.tag, i, j)
            let tag = String(decoding: s[name..<j], as: UTF16.self).lowercased()
            let closing = s[i + 1] == slash
            while j < end, s[j] != gt {
                if s[j] == quote || s[j] == apos {
                    let q = s[j]
                    var k = j + 1
                    while k < end, s[k] != q { k += 1 }
                    k = min(end, k + 1)
                    add(.string, j, k)
                    j = k
                } else if isLetter(s[j]) {
                    var k = j
                    while k < end, isLetter(s[k]) || isDigit(s[k]) || s[k] == dash || s[k] == colon { k += 1 }
                    add(.type, j, k)
                    j = k
                } else {
                    j += 1
                }
            }
            if j < end { add(.tag, j, j + 1); j += 1 }
            i = j
            if !closing, tag == "script" || tag == "style" {
                var k = i
                while k < end, !starts(s, k, end, "</\(tag)") { k += 1 }
                read(s, i, k, tag == "script" ? ("js", false, true) : ("css", false, true), &out)
                i = k
            }
        }
    }

    private static func diff(_ s: [UInt16], _ out: inout [Span]) {
        var i = 0
        while i < s.count {
            var j = i
            while j < s.count, s[j] != nl { j += 1 }
            if j > i, s[i] == plus || s[i] == dash || s[i] == u("@") {
                out.append(Span(mark: s[i] == plus ? .added : s[i] == dash ? .removed : .comment, range: NSRange(location: i, length: j - i)))
            }
            i = j + 1
        }
    }
}

