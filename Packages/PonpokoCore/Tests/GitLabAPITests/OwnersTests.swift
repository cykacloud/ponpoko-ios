import Demo
import Foundation
import Testing
@testable import GitLabAPI

@Suite struct OwnersTests {
    private func fits(_ pattern: String, _ path: String) -> Bool { "/\(path)".range(of: CodeOwners.regex(pattern), options: .regularExpression) != nil }

    @Test func patterns() {
        // as in GitLab's own examples
        for (pattern, path, yes) in [
            ("*", "a/b/c.rb", true), ("*.rb", "a/b.rb", true), ("*.rb", "b.rbx", false), ("README.md", "docs/README.md", true), ("/README.md", "docs/README.md", false), ("/README.md", "README.md", true),
            ("/docs/", "docs/a/b.md", true), ("/docs/", "x/docs/a.md", false), ("docs/", "x/docs/a.md", true), ("/docs", "docs/a.md", false), ("/docs/*", "docs/a.md", true), ("/docs/*", "docs/a/b.md", false),
            ("/docs/**/*.md", "docs/a.md", true), ("/docs/**/*.md", "docs/a/b/c.md", true), ("/docs/*.md", "docs/a/b.md", false), ("lib/", "app/lib/x", true), ("/a?c", "abc", true), ("/a?c", "a/c", false),
            ("/[ab].txt", "a.txt", true), ("/[!ab].txt", "a.txt", false), ("/[!ab].txt", "c.txt", true), ("/path\\ with\\ spaces/", "path with spaces/x", true), ("\\#file", "#file", true), (".hidden", "a/.hidden", true), ("/a.c", "abc", false), ("/**", "a", true), ("/**", "a/b", false), ("a+(b)", "a+(b)", true),
        ] { #expect(fits(pattern, path) == yes, "\(pattern) and \(path)") }
    }

    private let text = """
    # who answers for what
    * @lead   # everybody's

    *.swift @mika @hoshi/ios
    docs/ docs@hoshi.example
    LICENSE

    [Sky][2] @juno
    /Sources/Sky/
    /Sources/Sky/Tile.swift @taro @ines
    !/Sources/Sky/Generated/

    ^[Words]
    *.md @ines

    [sky]
    *.metal
    """

    @Test func theLastLineCountsInEachSection() {
        let rules = CodeOwners(text).rules(for: ["Sources/Sky/Star.swift", "Sources/Sky/Tile.swift", "Sources/Sky/Generated/A.swift", "docs/README.md", "LICENSE", "Makefile", "Shaders/Sky.metal"])
        func rule(_ section: String, _ pattern: String) -> CodeOwners.Rule? { rules.first { $0.section == section && $0.pattern == pattern } }
        #expect(rule("", "*")?.files == ["Makefile", "Shaders/Sky.metal"] && rule("", "*")?.owners == ["@lead"])
        #expect(rule("", "*.swift")?.owners == ["@mika", "@hoshi/ios"] && rule("", "*.swift")?.files.count == 3)
        #expect(rule("", "docs/")?.owners == ["docs@hoshi.example"])
        // a line without owners takes the file from everybody
        #expect(!rules.contains { $0.files.contains("LICENSE") })
        #expect(rule("Sky", "/Sources/Sky/")?.owners == ["@juno"] && rule("Sky", "/Sources/Sky/")?.files == ["Sources/Sky/Star.swift"] && rule("Sky", "/Sources/Sky/")?.approvals == 2)
        #expect(rule("Sky", "/Sources/Sky/Tile.swift")?.owners == ["@taro", "@ines"])
        #expect(rule("Sky", "*.metal")?.owners == ["@juno"])
        #expect(rule("Words", "*.md")?.optional == true && rule("Words", "*.md")?.approvals == 1)
        #expect(rules.count == 7)
    }

    @Test func whatIsBrokenIsPassedOver() {
        #expect(CodeOwners("").rules(for: ["a"]).isEmpty)
        #expect(CodeOwners("[open @a\n[] @b\n/[x @c\n* nobody").rules(for: ["a"]).isEmpty)
    }

    @Test func whoHasSaidYes() async throws {
        let gitlab = GitLab(Instance(url: URL(string: "https://gitlab.example")!), credential: nil, transport: Demo())
        let sky = ProjectID(path: "hoshi/planetarium"), mr = try await gitlab.get(Calls.mergeRequest(sky, 214)), files = try await gitlab.changes(sky, 214).map(\.newPath)
        let before = try #require(try await gitlab.owners("hoshi/planetarium", mr, files: files, approved: []))
        #expect(before.contains { !$0.isDone && !$0.optional } && before.allSatisfy { !$0.files.isEmpty })
        let me = try await gitlab.get(Calls.me), after = try #require(try await gitlab.owners("hoshi/planetarium", mr, files: files, approved: [me]))
        #expect(after.filter(\.isDone).count > before.filter(\.isDone).count)
        #expect(try await gitlab.owners("hoshi/ephemeris", mr, files: files, approved: []) == nil)
    }
}
