import Demo
import Foundation
@testable import GitLabAPI
@testable import Rounds
import Synchronization
import Testing
import Vault

/// A server of two answers and more: what an address ends with, and what is said to it.
private final class Words: Transport {
    let asked = Mutex<[String]>([]), answers: [String: String]
    init(_ answers: [String: String]) { self.answers = answers }
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let url = request.url!, query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let what = String(url.path(percentEncoded: false).split(separator: "/v4/").last ?? "") + (query.first { $0.name == "path" || $0.name == "from" }?.value.map { " " + $0 } ?? "")
        asked.withLock { $0.append(what) }
        let body = answers[what]
        return (Data((body ?? #"{"message":"404 Not Found"}"#).utf8), HTTPURLResponse(url: url, statusCode: body == nil ? 404 : 200, httpVersion: nil, headerFields: nil)!)
    }
    func download(_ request: URLRequest) async throws -> (URL, HTTPURLResponse) { throw Failure.offline }
}

@Suite struct CabinetTests {
    private let id = UUID()
    private func drawer(_ n: Int, _ path: String) -> Drawer { Drawer(account: id, project: n, path: path, name: path.split(separator: "/").last.map { $0.prefix(1).uppercased() + $0.dropFirst() }!, branch: "main") }

    @Test func namesLeadBothWays() {
        let name = Cabinet.Name(101, "Sources/Sky/a b.swift")
        #expect(name.raw == "101/Sources/Sky/a b.swift" && Cabinet.Name(name.raw) == name && name.parent == Cabinet.Name(101, "Sources/Sky"))
        #expect(Cabinet.Name("101")?.parent == nil && Cabinet.Name(101, "README.md").parent == Cabinet.Name(101) && Cabinet.Name("no/7") == nil)
    }

    @Test func showsARepository() async throws {
        let cabinet = Cabinet(GitLab(Demo.instance, credential: nil, transport: Demo(delay: .zero)), [drawer(101, "hoshi/planetarium")])
        #expect(cabinet.top.map(\.title) == ["Planetarium"])
        let (top, next) = try await cabinet.inside(Cabinet.Name(101))
        #expect(next == nil && top.contains { $0.title == "Sources" && $0.isFolder } && top.contains { $0.title == "README.md" && !$0.isFolder })
        let file = try await cabinet.thing(Cabinet.Name(101, "Sources/Sky/SkyRenderer.swift"))
        let url = try await cabinet.contents(file.name); defer { try? FileManager.default.removeItem(at: url) }
        #expect(try String(contentsOf: url, encoding: .utf8).contains("SkyRenderer"))
        await #expect(throws: Failure.notFound) { try await cabinet.thing(Cabinet.Name(101, "Sources/nothing.swift")) }
        // a project that was taken out of Files is not to be had by its number
        await #expect(throws: Failure.notFound) { try await cabinet.inside(Cabinet.Name(102)) }
    }

    @Test func twoOfOneNameStandApart() {
        #expect(Cabinet(GitLab(Demo.instance, credential: nil, transport: Demo()), [drawer(1, "a/web"), drawer(2, "b/web"), drawer(3, "b/app")]).top.map(\.title) == ["a – web", "b – web", "App"])
    }

    @Test func tellsWhatHasChanged() async throws {
        func file(_ path: String, _ type: String = "blob") -> String { #"{"id":"v-\#(path)","name":"\#(path.split(separator: "/").last!)","type":"\#(type)","path":"\#(path)"}"# }
        func diff(_ old: String, _ new: String, gone: Bool = false) -> String { #"{"old_path":"\#(old)","new_path":"\#(new)","diff":"","new_file":false,"renamed_file":\#(old != new),"deleted_file":\#(gone)}"# }
        let server = Words([
            "projects/7/repository/commits/main": #"{"id":"2222222222222","short_id":"2","title":"b"}"#,
            "projects/7/repository/compare 1111111111": #"{"commits":[],"diffs":[\#(diff("src/a.swift", "src/a.swift")),\#(diff("old/x/b.swift", "src/new/b.swift")),\#(diff("gone.txt", "gone.txt", gone: true))]}"#,
            "projects/7/repository/tree": "[\(file("src", "tree")),\(file("README.md")),\(file("lib", "commit"))]",
            "projects/7/repository/tree src": "[\(file("src/a.swift")),\(file("src/c.swift")),\(file("src/new", "tree"))]",
            "projects/7/repository/tree src/new": "[\(file("src/new/b.swift"))]",
        ])
        let cabinet = Cabinet(GitLab(Instance(url: URL(string: "https://git.example.org")!), credential: nil, transport: server), [drawer(7, "a/b")])
        let now = try await cabinet.mark()
        #expect(now == "7:2222222222")
        let found = try #require(try await cabinet.changes(from: "7:1111111111 9:3333333333", to: now))
        // only what the commits touched, with the folders above it; a submodule isn't ours to show
        #expect(Set(found.new.map(\.name.path)) == ["src", "src/a.swift", "src/new", "src/new/b.swift"])
        #expect(Set(found.gone) == [Cabinet.Name(9), Cabinet.Name(7, "gone.txt"), Cabinet.Name(7, "old"), Cabinet.Name(7, "old/x"), Cabinet.Name(7, "old/x/b.swift")])
        // rewritten history: nobody knows the way from there
        #expect(try await cabinet.changes(from: "7:4444444444", to: now) == nil)
        // a new project comes as a folder
        #expect(try await cabinet.changes(from: "", to: now)?.new.map(\.name) == [Cabinet.Name(7)])
    }
}
