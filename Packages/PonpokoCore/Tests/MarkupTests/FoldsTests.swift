import Markup
import Testing

struct FoldsTests {
    /// Every fold as the line that stays and how many go under it.
    private func folds(_ text: String, _ kind: Folds.Kind = .code) -> [String] {
        let lines = text.components(separatedBy: "\n")
        return Folds.find(in: text, kind).map { "\(lines[$0.lowerBound].trimmingCharacters(in: .whitespaces)) +\($0.count - 1)" }
    }

    @Test func codeFoldsByItsIndent() {
        #expect(folds("""
        struct Sky {
            let stars = 3

            func draw() {
                for star in stars {
                    print(star)
                }
            }
        }

        let sky = Sky()
        """) == ["struct Sky { +7", "func draw() { +3", "for star in stars { +1"])
    }

    @Test func emptyLinesAtTheEndStayOutside() {
        #expect(folds("def a():\n    one\n\n    two\n\n\ndef b():\n    three\n") == ["def a(): +3", "def b(): +1"])
    }

    @Test func tabsCountAsIndent() { #expect(folds("a:\n\tb\n\t\tc\nd") == ["a: +2", "b +1"]) }

    @Test func linesOfWindowsAreTheSame() { #expect(Folds.find(in: "a {\r\n  b\r\n\r\n}\r\n") == [0...1]) }

    @Test func yamlListsHangFromTheirName() {
        #expect(folds("""
        stages:
        - build
        - test
        build:
          script:
            - make
            - make install
          variables:
            A: 1
        items:
        - name: a
          size: 1
        - name: b
        """, .yaml) == ["stages: +2", "build: +5", "script: +2", "variables: +1", "items: +3", "- name: a +1"])
        // the start of a document isn't an item of a list
        #expect(folds("---\na: 1\n", .yaml).isEmpty)
    }

    @Test func markdownFoldsByHeadings() {
        #expect(folds("""
        # One

        Words.

        ## Two
        More.
        ```sh
        # not a heading
        ls
        ```

        ## Three
        #tag
        # Four
        """, .markdown) == ["# One +12", "## Two +5", "```sh +3", "## Three +1"])
    }

    @Test func nothingToFold() {
        #expect(folds("").isEmpty)
        #expect(folds("one\ntwo\n").isEmpty)
        #expect(folds("\n\n   \n").isEmpty)
    }

    @Test func aLongFileIsQuick() {
        let text = String(repeating: "func a() {\n    if b {\n        c()\n    }\n}\n\n", count: 20_000)
        let clock = ContinuousClock()
        var found = 0
        let took = clock.measure { found = Folds.find(in: text).count }
        #expect(found == 40_000)
        #expect(took < .seconds(2))
    }
}
