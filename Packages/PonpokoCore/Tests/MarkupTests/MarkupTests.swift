import Foundation
@testable import Markup
import Testing

struct Diffs {
    @Test func readsAPatch() {
        let d = Diff(patch: "@@ -1,3 +1,4 @@ func body()\n import SwiftUI\n-let a = 1\n+let a = 2\n+let b = 3\n end\n\\ No newline at end of file\n@@ -10 +11 @@\n-x\n+y\n")
        #expect(d.hunks.count == 2 && d.added == 3 && d.removed == 2)
        #expect(d.hunks[0].title == "func body()")
        #expect(d.hunks[0].lines.map(\.new) == [1, nil, 2, 3, 4])
        #expect(d.hunks[0].lines.last?.noNewline == true)
        #expect(d.hunks[1].oldStart == 10 && d.hunks[1].newStart == 11)
    }

    @Test func marksTheWordThatChanged() {
        let d = Diff(patch: "@@ -1 +1 @@\n-let name = \"Мира\" // 🦝 a\n+let name = \"Ника\" // 🦝 a\n")
        #expect(d.hunks[0].lines[0].changed == [12..<16])
        #expect(d.hunks[0].lines[1].changed == [12..<16])
    }

    @Test func ofTwoTexts() {
        let old = (1...30).map { "line \($0)" }.joined(separator: "\n") + "\n"
        let d = Diff(from: old, to: old.replacingOccurrences(of: "line 5\n", with: "line five\n").replacingOccurrences(of: "line 25\n", with: ""))
        #expect(d.hunks.count == 2 && d.added == 1 && d.removed == 2)
        #expect(d.hunks[0].oldStart == 2 && d.hunks[0].lines.count == 8)
        #expect(Diff(from: old, to: old).hunks.isEmpty)
        #expect(Diff(from: "", to: "a\n").added == 1)
    }
}

struct Merges {
    let base = "a\nb\nc\nd\ne\n"

    @Test func changesInDifferentPlacesMeet() {
        #expect(Merge(base: base, mine: "a\nB\nc\nd\ne\n", theirs: "a\nb\nc\nd\nE\nf\n").clean == "a\nB\nc\nd\nE\nf\n")
        #expect(Merge(base: base, mine: base, theirs: "x\n").clean == "x\n")
        #expect(Merge(base: base, mine: "x\n", theirs: base).clean == "x\n")
        #expect(Merge(base: base, mine: "a\nZ\nc\nd\ne\n", theirs: "a\nZ\nc\nd\ne\n").conflicts == 0)
        #expect(Merge(base: "", mine: "a\n", theirs: "").clean == "a\n")
    }

    @Test func theSamePlaceIsAskedAbout() {
        let m = Merge(base: base, mine: "a\nmine\nc\nd\ne\n", theirs: "a\ntheirs\nc\nd\nE\n")
        #expect(m.conflicts == 1 && m.clean == nil && m.text([nil]) == nil)
        #expect(m.text([.mine]) == "a\nmine\nc\nd\nE\n")
        #expect(m.text([.theirs]) == "a\ntheirs\nc\nd\nE\n")
        #expect(m.text([.both]) == "a\nmine\ntheirs\nc\nd\nE\n")
    }

    /// Whatever the texts are, choosing mine everywhere keeps every line I added.
    @Test func mineIsNeverLost() {
        var random = Seeded(state: 7)
        for _ in 0..<400 {
            let o = (0..<Int.random(in: 0...12, using: &random)).map { _ in String(Int.random(in: 0...5, using: &random)) }
            func edit(_ tag: String) -> [String] {
                var x = o
                for n in 0..<Int.random(in: 0...4, using: &random) {
                    let at = Int.random(in: 0...x.count, using: &random)
                    if at < x.count, Bool.random(using: &random) { x.remove(at: at) } else { x.insert("\(tag)\(n)", at: at) }
                }
                return x
            }
            let a = edit("mine"), b = edit("theirs")
            let m = Merge(base: o.joined(separator: "\n"), mine: a.joined(separator: "\n"), theirs: b.joined(separator: "\n"))
            let text = m.text(Array(repeating: .mine, count: m.conflicts)) ?? ""
            let lines = Set(text.split(separator: "\n").map(String.init))
            #expect(a.filter { $0.hasPrefix("mine") }.allSatisfy(lines.contains))
        }
    }

    struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state ^ (state >> 29) }
    }
}

struct Logs {
    @Test func coloursAndSections() {
        var log = JobLog()
        log.feed("section_start:1700000000:build[collapsed=true]\r\u{1B}[0K\u{1B}[32;1mBuilding\u{1B}[0;m\n one\nsection_end:1700000012:build\r\u{1B}[0K\nafter \u{1B}[38;5;208mx\u{1B}[0m\n")
        #expect(log.lines.map(\.text) == ["Building", " one", "after x"])
        #expect(log.sections.first?.name == "build" && log.sections.first?.collapsed == true && log.sections.first?.duration == 12)
        #expect(log.lines[0].opens == 0 && log.lines[1].inside == [0] && log.lines[2].inside.isEmpty)
        #expect(log.lines[0].spans[0].style.bold && log.lines[0].spans[0].style.ink == 2)
        #expect(log.lines[2].spans[1].style.ink == 208)
    }

    @Test(arguments: [
        ("x^2", "<msup><mi>x</mi><mn>2</mn></msup>"),
        ("x^23", "<mrow><msup><mi>x</mi><mn>2</mn></msup><mn>3</mn></mrow>"),
        ("a_{ij}'", "<msubsup><mi>a</mi><mrow><mi>i</mi><mi>j</mi></mrow><mo>′</mo></msubsup>"),
        ("\\frac{1}{2}", "<mfrac><mn>1</mn><mn>2</mn></mfrac>"),
        ("\\frac12", "<mfrac><mn>1</mn><mn>2</mn></mfrac>"),
        ("\\sqrt[3]{x}", "<mroot><mi>x</mi><mn>3</mn></mroot>"),
        ("a < b", "<mrow><mi>a</mi><mo>&lt;</mo><mi>b</mi></mrow>"),
        ("\\mathbb{R}\\mathrm{kg}", "<mrow><mi>ℝ</mi><mi mathvariant=\"normal\">kg</mi></mrow>"),
        ("\\sum_{i=1}^n i", "<mrow><munderover><mo>∑</mo><mrow><mi>i</mi><mo>=</mo><mn>1</mn></mrow><mi>n</mi></munderover><mi>i</mi></mrow>"),
        ("\\text{if } x", "<mrow><mtext>if\u{A0}</mtext><mi>x</mi></mrow>"),
        ("\\left(\\frac{a}{b}\\right]", "<mrow><mo fence=\"true\" stretchy=\"true\">(</mo><mfrac><mi>a</mi><mi>b</mi></mfrac><mo fence=\"true\" stretchy=\"true\">]</mo></mrow>"),
    ]) func formula(_ tex: String, _ xml: String) { #expect(Formula.mathML(tex, display: true) == "<math display=\"block\">\(xml)</math>") }

    /// Whatever people write, it is drawn whole or not at all.
    @Test func formulasAsPeopleWriteThem() {
        for good in [#"m = -2.5 \log_{10} \frac{F}{F_0}"#, #"\begin{pmatrix} a & b \\ c & d \end{pmatrix}"#, #"f(x) = \begin{cases} 1 & \text{if } x > 0 \\ 0 & \text{otherwise} \end{cases}"#, #"\int_0^\infty e^{-x^2}\,dx = \frac{\sqrt{\pi}}{2}"#,
                     #"\begin{aligned} a &= b + c \\ &= d \end{aligned}"#, #"\lim_{n\to\infty} \left(1 + \frac1n\right)^n = e"#, #"a \\ b"#, #"\hat{\theta} \not= \vec v"#, #"P\left(A \mid B\right)"#, "x % the unknown\n + 1", #"\{x \in \mathbb{N} \mid x > 2\}"#] {
            #expect(Formula.mathML(good, display: true) != nil, "\(good)")
        }
        for bad in [#"\frac{1}"#, #"\left( x"#, "{x", "x}", #"\begin{matrix} a"#, #"\unknown x"#, "a & }", #"\href{javascript:x}{y}"#, #"\color{red;}{x}"#] { #expect(Formula.mathML(bad, display: true) == nil, "\(bad)") }
    }

    /// Markdown has its own idea of `_` and `\`: a formula is taken out of its hands.
    @Test func formulasInText() {
        func words(_ s: String) -> [Prose.Inline] { if case let .paragraph(i)? = Prose(s).blocks.first { i } else { [] } }
        #expect(words(#"so $a_i + b_i = \{1\}$ and $`\frac12`$"#).map(\.text) == ["so ", #"a_i + b_i = \{1\}"#, " and ", #"\frac12"#])
        #expect(words("it costs $5 or $6, `$a$` is code, and \\$b$ isn't").allSatisfy { !$0.marks.contains(.formula) })
        #expect(words("[about $x$](https://a.b/$c$)").first == Prose.Inline("about $x$", link: "https://a.b/$c$"))
        #expect(Prose("Here:\n$$\na_1\n+ b\n$$\nthere").blocks == [.paragraph([.init("Here:")]), .formula("a_1\n+ b"), .paragraph([.init("there")])])
        #expect(Prose("- one\n  $$x$$").blocks == [.list([.init(marker: .dot, blocks: [.paragraph([.init("one")]), .formula("x")])])])
        #expect(Prose("```sh\necho $a $b$\n```").blocks == [.code(language: "sh", text: "echo $a $b$")])
        #expect(Prose("    echo $a$").blocks == [.code(language: "", text: "echo $a$")])
    }

    /// Two logs of a job are never the same to the letter: only what is said for the first time matters.
    @Test func newsOfALog() {
        var passed = JobLog(), failed = JobLog()
        passed.feed("Running with gitlab-runner 19.6.1 (ab12cd34)\n  on mini-1 t0k\nUsing Docker image sha256:0011223344 for swift:6 with digest swift@sha256:aabbccddeeff ...\n$ make\n[1/3] Compiling 0.4s\n✔ reads (0.01 seconds)\nBuild 9b7e51d0 ready\nJob succeeded\n")
        failed.feed("Running with gitlab-runner 19.7.0 (ab12cd35)\n  on mini-1 t0k\nUsing Docker image sha256:0011223345 for swift:6 with digest swift@sha256:bbbbccddeeff ...\n$ make\n[1/4] Compiling 0.9s\n✘ reads (0.02 seconds)\nerror: a != b\nBuild c03aa1f9 ready\n")
        #expect(failed.news(since: passed).map(\.text) == ["✘ reads (0.02 seconds)", "error: a != b"])
        #expect(passed.setting == JobLog.Setting(version: "19.6.1", runner: "mini-1", image: "swift:6 (aabbccdd)"))
        #expect(failed.setting.image == "swift:6 (bbbbccdd)")
    }

    @Test func fedInPiecesIsTheSame() {
        let text = "2026-12-26T10:00:00.123456Z 00O hello \u{1B}[31mred\u{1B}[0m\r\n2026-12-26T10:00:01.000000Z 00O+ and more\n10%\r50%\r100%\nsection_start:1:a\r\u{1B}[0Ktitle\nend"
        var whole = JobLog()
        whole.feed(text)
        for size in [1, 3, 7] {
            var parts = JobLog()
            let u = Array(text.unicodeScalars)
            for i in stride(from: 0, to: u.count, by: size) {
                var s = ""
                s.unicodeScalars.append(contentsOf: u[i..<min(i + size, u.count)])
                parts.feed(s)
            }
            #expect(parts.lines == whole.lines)
            #expect(parts.bytes == text.utf8.count)
        }
        #expect(whole.lines.map(\.text) == ["hello red and more", "100%", "title", "end"])
        #expect(whole.lines[0].time != nil)
    }

    @Test func findsTheError() {
        var log = JobLog()
        log.feed("ok\n0 errors\nsrc/a.swift:3: error: no such thing\nERROR: Job failed: exit code 1\n")
        #expect(log.firstError == 2)
    }
}

struct Texts {
    @Test func blocks() {
        let p = Prose("# Title\n\nHello **bold** `code`\n\n- [ ] one\n- [x] two\n  1. in\n\n| a | b |\n|:-:|--:|\n| 1 | 2 |\n\n```swift title=x\nlet a = 1\n```\n\n---\n")
        #expect(p.blocks.count == 6 && p.tasks == 2)
        #expect(p.blocks[0] == .heading(1, [.init("Title")], anchor: "title"))
        #expect(p.blocks[1] == .paragraph([.init("Hello "), .init("bold", .bold), .init(" "), .init("code", .code)]))
        guard case let .list(items) = p.blocks[2] else { Issue.record("no list"); return }
        #expect(items.map(\.marker) == [.box(false), .box(true)] && items.map(\.task) == [1, 2])
        #expect(items[1].blocks.count == 2)
        #expect(p.blocks[3] == .table(columns: [.center, .trailing], head: [[.init("a")], [.init("b")]], rows: [[[.init("1")], [.init("2")]]]))
        #expect(p.blocks[4] == .code(language: "swift", text: "let a = 1"))
    }

    @Test func references() {
        guard case let .paragraph(i)? = Prose("See #12, team/app!34 and @mira.k, mail a@b.co, ~\"in review\" &5 https://x.dev/a#1.").blocks.first else { Issue.record("no text"); return }
        #expect(i.compactMap(\.reference).map { "\($0.kind.rawValue)\($0.project ?? "")|\($0.name)" } == ["#|12", "!team/app|34", "@|mira.k", "~|in review", "&|5"])
        #expect(i.first { $0.link != nil }?.link == "https://x.dev/a#1")
        #expect(i.last?.text == ".")
        guard case let .paragraph(j)? = Prose("`#1` and [#2](https://a.b) cost $5 and $6, C# 100%").blocks.first else { Issue.record("no text"); return }
        #expect(j.allSatisfy { $0.reference == nil && !$0.marks.contains(.formula) })
        guard case let .paragraph(k)? = Prose("so $a^2 + b$ holds").blocks.first else { Issue.record("no text"); return }
        #expect(k.map(\.text) == ["so ", "a^2 + b", " holds"] && k[1].marks == .formula)
    }

    @Test func htmlOfReadmes() {
        // Markdown between the tags of a centred header, as every second README starts
        let head = Prose("""
        <div align="center">

        <img src="assets/banner.svg" width="100%" alt="Ponpoko" />

        **A client**, [docs](docs) &amp; more<br>second line

        <picture>
          <source media="(prefers-color-scheme: dark)" srcset="dark.webp" />
          <img src="light.webp" width="640px" height=320 alt="Screens">
        </picture>

        </div>

        after
        """).blocks
        #expect(head.count == 2 && head[1] == .paragraph([.init("after")]))
        guard case let .centered(inside) = head[0], inside.count == 3 else { Issue.record("\(head)"); return }
        #expect(inside[0] == .paragraph([.init("Ponpoko", picture: .init("assets/banner.svg", width: .share(1)))]))
        #expect(inside[1] == .paragraph([.init("A client", .bold), .init(", "), .init("docs", link: "docs"), .init(" & more\nsecond line")]))
        #expect(inside[2] == .paragraph([.init("Screens", picture: .init("light.webp", dark: "dark.webp", width: .points(640), height: 320))]))

        // badges in links, on one line and on several
        let badges = Prose("<a href=\"https://a.b\"><img src=\"x.svg\" alt=\"CI\"></a> [![npm](y.svg)](https://npm.im)\n<img src='z.png'>").blocks
        #expect(badges == [.paragraph([.init("CI", link: "https://a.b", picture: .init("x.svg")), .init(" "), .init("npm", link: "https://npm.im", picture: .init("y.svg")), .init(" "), .init("", picture: .init("z.png"))])])

        // a table and a list, with the closing tags people forget
        let table = Prose("<table align=\"center\"><tr><th>A<th>B</tr><tr><td><b>1</b><td><img src=\"p.png\"><br>two</table>\n\n<ul><li>one<li>two <code>x</code></ul>").blocks
        #expect(table == [
            .table(columns: [.center, .center], head: [[.init("A")], [.init("B")]], rows: [[[.init("1", .bold)], [.init("", picture: .init("p.png")), .init("\ntwo")]]]),
            .list([.init(marker: .dot, blocks: [.paragraph([.init("one")])]), .init(marker: .dot, blocks: [.paragraph([.init("two "), .init("x", .code)])])]),
        ])
        #expect(Prose("<h1 align=\"center\">Big &#128512;</h1>\n<p>words<!-- no --></p><script>no()</script>").blocks == [.centered([.heading(1, [.init("Big 😀")], anchor: "big-")]), .paragraph([.init("words")])])
        #expect(Prose.summary("<p align=\"center\"><img src=\"a.png\" alt=\"logo\"></p>\n\nWhat it is") == "What it is")
    }

    @Test func alertsFoldsAndPictures() {
        let p = Prose("> [!WARNING] Mind\n> the **gap**\n\n<details><summary>More <b>x</b></summary>\n\n- a\n\n</details>\n\n![shot](/uploads/1/a.png)\n\n<div align=\"center\"><img src=\"b.svg\" alt=\"logo\"></div>")
        #expect(p.blocks.first == .alert(.warning, title: "Mind", [.paragraph([.init("the "), .init("gap", .bold)])]))
        #expect(p.blocks.contains(.details(summary: "More x", [.list([.init(marker: .dot, blocks: [.paragraph([.init("a")])])])])))
        #expect(p.blocks.contains(.paragraph([.init("shot", picture: .init("/uploads/1/a.png"))])) && p.blocks.contains(.centered([.paragraph([.init("logo", picture: .init("b.svg"))])])))
    }

    @Test func ticking() {
        let s = "- [ ] a\n```\n- [ ] not this\n```\n> 1. [x] b\n"
        #expect(Prose.tick(s, task: 1, true) == "- [x] a\n```\n- [ ] not this\n```\n> 1. [x] b\n")
        #expect(Prose.tick(s, task: 2, false) == "- [ ] a\n```\n- [ ] not this\n```\n> 1. [ ] b\n")
        #expect(["- [x] b", "1. [x] b", "> - [x] b", "> 1. [x] b", "- a\n  - [ ] b", "- - [ ] b"].map { Prose($0).tasks } == [1, 1, 1, 1, 1, 1])
        #expect(Prose(s).tasks == 2)
        #expect(Prose.summary("# A\n\nb **c**\n\n```\nx\n```") == "A: b c")
        #expect(Prose.words("# A\n\nb **c**\n\n```\nx\n```\n\n- one\n- two") == "A\n\nb c\n\n– one\n– two")
        #expect(Prose.summary("## Fixed\n- the **compass**\n- the moon\n\n## Links") == "Fixed: the compass; the moon Links")
    }
}

@Test func emojiByName() {
    #expect(Prose.summary("Shipped :tada: at 10:30:45, `:tada:` :no_such_thing: :white_check_mark:") == "Shipped 🎉 at 10:30:45, :tada: :no_such_thing: ✅")
    #expect(Emoji.named("thumbsup") == "👍")
}

@Test func aMergeKeepsWindowsLines() {
    let merge = Merge(base: "a\r\nb\r\nc\r\n", mine: "a\r\nB\r\nc\r\n", theirs: "a\r\nb\r\nc\r\nd\r\n")
    #expect(merge.clean == "a\r\nB\r\nc\r\nd\r\n")
}

@Test func aMergeReadsGitsMarks() {
    let merge = Merge(marked: "a\n<<<<<<< sky\nb\n=======\nc\nd\n>>>>>>> main\ne\n")
    #expect(merge.parts == [.settled(["a"]), .conflict(mine: ["b"], theirs: ["c", "d"], base: []), .settled(["e"])])
    #expect(merge.text([.both]) == "a\nb\nc\nd\ne\n" && merge.text([.theirs]) == "a\nc\nd\ne\n")
}

@Test func aWikisLinksBecomeOrdinaryOnes() {
    #expect(WikiText.plain("[[_TOC_]]\nSee [[Home]] and [[the lens|guide/my lens]].") == "[[_TOC_]]\nSee [Home](</Home>) and [the lens](</guide/my-lens>).")
    #expect(WikiText.plain("`[[Home]]` [[a|https://b.example/c]]\n```\n[[Home]]\n```") == "`[[Home]]` [a](<https://b.example/c>)\n```\n[[Home]]\n```")
    #expect(WikiText.slug("guide/my lens") == "guide/my-lens" && WikiText.title("guide/my-lens") == "my lens")
}

@Test func returnGoesOnWithAList() {
    #expect(["- a", "  * [x] b", "9. c", "2) [ ] d", "> e", "> > f"].map(ListLine.init(after:)) == [.goesOn("- "), .goesOn("  * [ ] "), .goesOn("10. "), .goesOn("3) [ ] "), .goesOn("> "), .goesOn("> > ")])
    #expect(["- ", "- [ ] ", "3. ", "> "].map(ListLine.init(after:)) == [.ends, .ends, .ends, .ends])
    #expect(["", "a", "-a", "**b** c", "1.5 m", "---"].map(ListLine.init(after:)) == [nil, nil, nil, nil, nil, nil])
}

@Suite struct ExcerptTests {
    @Test func keepsWhatTellsWhy() {
        var log = JobLog()
        log.feed("section_start:1:prepare_executor\r\u{1B}[0KPreparing\nError: not this one\nsection_end:1:prepare_executor\r\u{1B}[0K\n")
        log.feed((1...400).map { "step \($0) of the build goes on as it should" }.joined(separator: "\n") + "\n")
        log.feed("Sky.swift:12: error: cannot find 'cloud' in scope\n")
        log.feed((1...400).map { "more \($0) of the same" }.joined(separator: "\n") + "\nERROR: Job failed: exit code 65\n")
        let text = log.excerpt(1500)
        #expect(text.count <= 1500 + 20 && text.contains("cannot find 'cloud'") && text.contains("step 400 ") && text.contains("exit code 65") && text.contains("…") && !text.contains("not this one"))
        #expect(!text.contains("step 300 "))
    }
    @Test func tellsTheEndWhenNothingWentWrong() {
        var log = JobLog()
        log.feed((1...300).map { "line \($0)" }.joined(separator: "\n") + "\n")
        let text = log.excerpt(400)
        #expect(text.contains("line 300") && !text.contains("line 1\n") && text.count <= 420)
    }

    @Test func sideBySide() {
        let diff = Diff(patch: "@@ -1,5 +1,5 @@\n one\n-two\n-three\n+2\n four\n+five\n-six\n")
        let rows = diff.hunks[0].pairs.map { "\($0.left?.text ?? "") | \($0.right?.text ?? "")" }
        #expect(rows == ["one | one", "two | 2", "three | ", "four | four", " | five", "six | "])
    }
}

struct Reading {
    private func first(_ s: String) -> [Prose.Inline] { if case let .paragraph(i)? = Prose(s).blocks.first { i } else { [] } }

    @Test func footnotes() {
        let p = Prose("# Top[^b]\n\nOne[^b], two[^a] and `[^a]`, [^none].\n\n[^a]: The **first**\n    goes on\n\n    - with a list\n[^b]: See [^a]\nand #12\n\nafter\n\n[^unused]: x")
        #expect(p.blocks.count == 3 && p.blocks.last == .paragraph([.init("after")]))
        #expect(p.blocks[1] == .paragraph([.init("One"), .init("1", note: 1), .init(", two"), .init("2", note: 2), .init(" and "), .init("[^a]", .code), .init(", [^none].")]))
        #expect(p.headings == [.init(level: 1, text: "Top", anchor: "top")])
        #expect(p.notes.count == 2)
        #expect(p.notes[0] == [.paragraph([.init("See "), .init("2", note: 2), .init(" and "), .init("#12", reference: .init(kind: .issue, project: nil, name: "12"))])])
        #expect(p.notes[1] == [.paragraph([.init("The "), .init("first", .bold), .init(" goes on")]), .list([.init(marker: .dot, blocks: [.paragraph([.init("with a list")])])])])
        // not a note: a list of letters in code, and a text without any
        #expect(Prose("```\n[^1]: a\n```\nx[^1]").blocks == [.code(language: "", text: "[^1]: a"), .paragraph([.init("x[^1]")])])
        #expect(Prose.summary("Ready[^1]\n\n[^1]: no") == "Ready")
    }

    @Test func contentsAndAnchors() {
        let p = Prose("[[_TOC_]]\n\n## Как начать: шаг 1\n### C++ & `make -j`\n## How  to\n## How to\n<details><summary>s</summary>\n\n# Hidden\n\n</details>\n\n<h2 align=center>Ends</h2>")
        #expect(p.blocks.first == .contents)
        #expect(p.headings.map(\.anchor) == ["как-начать-шаг-1", "c-make-j", "how-to", "how-to-1", "ends"] && p.headings.map(\.level) == [2, 3, 2, 2, 2])
        #expect(Prose("[TOC]").blocks == [.contents] && Prose("see [TOC] there").blocks != [.contents])
    }

    @Test func filmsAndSounds() {
        #expect(first("![clip](/uploads/1/a.mov)").first?.picture?.medium == .video && first("![](talk.mp3?x=1)").first?.picture?.medium == .audio && first("![](a.webp)").first?.picture?.medium == .picture)
        let film = Prose.Inline("film.mp4", picture: .init("docs/film.mp4", width: .points(640), medium: .video, poster: "p.png"))
        #expect(Prose("<video controls width=\"640\" poster=\"p.png\">\n<source src=\"docs/film.mp4\" type=\"video/mp4\">\nYour browser can't.\n</video>\n\nafter").blocks == [.paragraph([film]), .paragraph([.init("after")])])
        #expect(first("see <video src=\"docs/film.mp4\" width=640 poster=p.png></video> here") == [.init("see "), film, .init(" here")])
        #expect(Prose("<p align=center><video src=\"docs/film.mp4\" width=640 poster=p.png controls></p>").blocks == [.centered([.paragraph([film])])])
        #expect(first("![a](b.png){width=600 height=\"400\"} c") == [.init("a", picture: .init("b.png", width: .points(600), height: 400)), .init(" c")])
        #expect(first("![a](b.png){width=75%}") == [.init("a", picture: .init("b.png", width: .share(0.75)))])
    }

    @Test func marksOfGitLab() {
        #expect(first("H<sub>2</sub>O m<sup>2</sup>") == [.init("H"), .init("2", .low), .init("O m"), .init("2", .high)])
        #expect(first("was {- ten -} {+ **no** +} [+ eleven +], [- x] {-}") == [.init("was "), .init("ten", .removed), .init(" {+ "), .init("no", .bold), .init(" +} "), .init("eleven", .added), .init(", [- x] {-}")])
        #expect(first("so :tada: :party-parrot: at 10:30:45 a:zz:c") == [.init("so 🎉 "), .init(":party-parrot:", emoji: "party-parrot"), .init(" at 10:30:45 a:zz:c")])
        #expect(first("`#1f6feb`").first?.shade == Shade("#1F6FEB") && first("`#12`").first?.shade == nil && first("#123").first?.shade == nil)
        #expect(Shade("RGB(255, 0, 51)") == Shade("#f03") && Shade("rgba(0,255,0,0.3)")?.alpha == 0.3 && Shade("HSL(540,70%,50%)") == nil && Shade("rgb(300,0,0)") == nil)
        let green = Shade("hsl(120, 100%, 50%)")
        #expect(green.map { [$0.red, $0.green, $0.blue] } == [0, 1, 0])
    }

    @Test func tablesOfData() {
        let t = Prose("```json:table\n{\"items\":[{\"name\":\"Moon\",\"far_km\":384400,\"ok\":true},{\"name\":\"Sun\"}],\"caption\":\"Sky\"}\n```").blocks
        #expect(t == [.table(columns: [.leading, .leading, .leading], head: [[.init("Name")], [.init("Far km")], [.init("Ok")]], rows: [[[.init("Moon")], [.init("384400")], [.init("true")]], [[.init("Sun")], [], []]]), .paragraph([.init("Sky", .italic)])])
        let m = Prose("```json:table\n{\"fields\":[{\"key\":\"a\",\"label\":\"AA\",\"sortable\":true},\"b\"],\"items\":[{\"b\":\"[x](y)\",\"a\":\"**1**\"}],\"markdown\":true}\n```").blocks
        #expect(m == [.table(columns: [.leading, .leading], head: [[.init("AA")], [.init("B")]], rows: [[[.init("1", .bold)], [.init("x", link: "y")]]])])
        #expect(Prose("```json:table\n{broken\n```").blocks == [.code(language: "json", text: "{broken")])

        #expect(Sheet(csv: "a,b\r\n\"x, \"\"y\"\"\",\"two\nlines\"\r\n\r\n1,\n").rows == [["a", "b"], ["x, \"y\"", "two\nlines"], ["1", ""]])
        #expect(Sheet(csv: "a;b,c;d\n1;2;3").rows == [["a", "b,c", "d"], ["1", "2", "3"]] && Sheet(csv: "a\tb").rows == [["a", "b"]])
        let long = Sheet(csv: (1...50).map { "\($0),x" }.joined(separator: "\n"), most: 10)
        #expect(long.rows.count == 10 && long.whole == 50 && long.width == 2)
    }

    @Test func notebooks() throws {
        let source = ##"{"nbformat":4,"metadata":{"language_info":{"name":"python"}},"cells":[{"cell_type":"markdown","source":["# Sky\n","one"]},{"cell_type":"code","execution_count":3,"source":"1/0","outputs":[{"output_type":"stream","text":["a\n","b\n"]},{"output_type":"display_data","data":{"text/plain":"<Figure>","image/png":"aGk=\n"}},{"output_type":"error","ename":"E","evalue":"v","traceback":["\u001b[0;31mE\u001b[0m: v"]}]},{"cell_type":"code","source":[],"outputs":[]}]}"##
        let n = try #require(Notebook(Data(source.utf8)))
        #expect(n.language == "python" && n.cells.count == 2)
        #expect(n.cells[0] == .init(kind: .markdown, text: "# Sky\none", count: nil, outputs: []))
        #expect(n.cells[1] == .init(kind: .code, text: "1/0", count: 3, outputs: [.text("a\nb"), .picture(Data("hi".utf8)), .trouble("E: v")]))
        #expect(Notebook(Data("{}".utf8)) == nil)
    }
}
