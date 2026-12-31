import Demo
import Foundation
import Testing
@testable import GitLabAPI

struct GroveTests {
    private func group(_ path: String) -> Group { Group(id: path.hashValue, name: path.split(separator: "/").last!.capitalized, fullPath: path, webUrl: "https://a.b/groups/" + path) }
    private func project(_ path: String, person: Bool = false) -> Project {
        var p = try! JSONDecoder().decode(Project.self, from: Data(#"{"id": \#(abs(path.hashValue)), "name": "\#(path.split(separator: "/").last!)", "pathWithNamespace": "\#(path)", "webUrl": "x"}"#.utf8))
        p.namespace = Namespace(id: 1, name: person ? "Ann" : "x", kind: person ? "user" : "group", fullPath: String(path[..<path.lastIndex(of: "/")!]))
        return p
    }
    private func names(_ rows: [Grove.Row]) -> [String] {
        rows.map { row in String(repeating: "  ", count: row.depth) + { switch row.kind { case let .group(g, isOpen): (isOpen ? "- " : "+ ") + g.name + " \(g.count)"; case let .project(p): p.name } }() }
    }

    @Test func groupsHoldOneAnother() {
        let grove = Grove(groups: ["a", "a/b", "a/b/c", "a/z", "solo", "solo/only", "solo/only/deep"].map(group), projects: [project("a/one"), project("a/b/two"), project("a/b/c/three"), project("solo/only/deep/four"), project("solo/only/deep/five"), project("ann/dots", person: true)])
        let top = grove.planted()
        #expect(names(top.rows(open: [])) == ["+ A 3", "+ Solo / Only / Deep 2", "+ Ann 1"])
        #expect(names(top.rows(open: ["a", "a/b", "solo/only/deep"])) == ["- A 3", "  - B 2", "    + C 1", "    two", "  + Z 0", "  one", "- Solo / Only / Deep 2", "  five", "  four", "+ Ann 1"])
        // a word leaves what has it and the way there
        #expect(names(top.rows(open: [], word: "three")) == ["- A 3", "  - B 2", "    - C 1", "      three"])
        #expect(names(top.rows(open: [], word: "DEEP fi")) == ["- Solo / Only / Deep 2", "  five"])
        // a group that has it is one row, to be opened by hand
        #expect(names(top.rows(open: [], word: "a/b")) == ["- A 3", "  + B 2"])
        #expect(top.rows(open: [], word: "nowhere").isEmpty)
        #expect(top.find("a/b/c")?.projects.count == 1 && top.find("a/x") == nil && top.paths.count == 8)
        #expect(Set(top.rows(open: Set(top.paths)).map(\.id)).count == top.rows(open: Set(top.paths)).count)
    }

    /// Somebody may be let into a group deep down and not into what is over it.
    @Test func aGroupIsKnownByItsPathAlone() {
        let top = Grove(groups: [group("x/y/z")], projects: [project("x/y/z/p"), project("q/r/s")]).planted()
        #expect(names(top.rows(open: ["x/y/z", "q/r"])) == ["- q / r 1", "  s", "- x / y / Z 1", "  p"])
    }

    @Test func insidesOfOneGroup() {
        let top = Grove(groups: ["a", "a/b", "ab"].map(group), projects: [project("a/one"), project("a/b/two"), project("ab/no")], root: "a").planted()
        #expect(names(top.rows(open: ["a/b"])) == ["- B 1", "  two", "one"])
    }

    @Test func theDemoHasOne() async throws {
        let gitlab = GitLab(Demo.instance, credential: nil, transport: Demo(delay: .zero))
        let top = try await gitlab.grove().planted()
        #expect(names(top.rows(open: ["hoshi"])).prefix(4) == ["- Hoshi 12", "  + Instruments 5", "  + Outreach / Schools 2", "  Ephemeris"])
        let group = try await gitlab.get(Endpoint<Group>(.get, ["groups", "hoshi/instruments"]))
        #expect(try await names(gitlab.grove(under: group).planted().rows(open: [])) == ["+ Mounts 4", "Camera Driver"])
    }
}

@Test func whatCameAfterMyReview() async throws {
    let g = GitLab(Demo.instance, credential: nil, transport: Demo(delay: .zero)), p = ProjectID(path: "hoshi/planetarium")
    let talk = try await g.all(Calls.discussions(.mergeRequest(p, 214)))
    let word = try #require(talk.lastWord(of: Demo.me.username))
    // Mika has only pushed and asked for reviews at first, and then answered
    #expect(talk.lastWord(of: Demo.me.username, before: word).map { $0 < word } ?? true)
    #expect(talk.lastWord(of: "nobody") == nil && talk.lastWord(of: "mika")! > word)
    let versions = try await g.all(Calls.versions(p, 214)), mr = try await g.get(Calls.mergeRequest(p, 214))
    let then = try #require(versions.standing(at: word))
    #expect(then.headCommitSha != mr.sha && versions.standing(at: .now)?.headCommitSha == mr.sha && versions.standing(at: .distantPast) == nil)
    let all = try await g.changes(p, 214), new = try await g.get(Calls.compare(p, from: then.headCommitSha, to: mr.sha!, straight: true)).diffs
    #expect(!new.isEmpty && new.count < all.count)
}
