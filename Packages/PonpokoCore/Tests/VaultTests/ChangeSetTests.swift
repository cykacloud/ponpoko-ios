import Demo
import Foundation
import GitLabAPI
import Testing
import Vault

@Suite struct ChangeSetTests {
    private var set = ChangeSet(project: "hoshi/planetarium", branch: "main")

    @Test mutating func anEditTakenBackIsNoChange() {
        set.write("b", to: "x.swift", before: "a", seen: "1")
        set.write("c", to: "x.swift", before: "not asked again", seen: "2")
        #expect(set.files == [FileChange(path: "x.swift", was: "x.swift", seen: "1", before: "a", after: "c")])
        #expect(set.actions == [.update("x.swift", text: "c", seen: "1")])
        set.write("a", to: "x.swift", before: "a", seen: "1")
        #expect(set.isEmpty)
    }

    @Test mutating func aNewFileLeavesNoTrace() {
        set.create("new.txt", text: "hi")
        let moved = set.move("new.txt", to: "docs/new.txt")
        #expect(moved)
        #expect(set.actions == [.create("docs/new.txt", text: "hi")])
        set.delete("docs/new.txt")
        #expect(set.isEmpty)
    }

    @Test mutating func aMovedFileKeepsItsEditAndComesBack() {
        set.write("b", to: "x.swift", before: "a", seen: "1")
        let moved = set.move("x.swift", to: "y.swift")
        #expect(moved)
        #expect(set.actions == [.move(from: "x.swift", to: "y.swift", text: "b", seen: "1")])
        #expect(set.hides("x.swift") && !set.hides("y.swift"))
        set.write("a", to: "y.swift", before: "", seen: nil)
        let back = set.move("y.swift", to: "x.swift")
        #expect(back && set.isEmpty)
    }

    @Test mutating func deletingAndMakingAgainIsAnEdit() {
        set.delete("x.swift", before: "a", seen: "1")
        #expect(set.hides("x.swift") && set.actions == [.delete("x.swift", seen: "1")])
        set.create("x.swift", text: "z")
        #expect(set.actions == [.update("x.swift", text: "z", seen: "1")])
        set.delete("x.swift")
        #expect(set.files.map(\.kind) == [.deleted])
    }

    @Test mutating func twoFilesCannotHaveOneName() {
        set.create("a.txt")
        set.create("b.txt")
        let moved = set.move("a.txt", to: "b.txt")
        #expect(!moved && set.files.count == 2)
    }

    @Test mutating func aFolderIsShownAsItWillBe() {
        func item(_ path: String, _ type: String = "blob") -> TreeItem { TreeItem(id: path, name: String(path.split(separator: "/").last!), type: type, path: path) }
        let items = [item("Sources", "tree"), item("LICENSE"), item("README.md")]
        set.delete("LICENSE")
        set.create("docs/guide/start.md")
        set.create("NOTES.md")
        #expect(set.applied(to: items, in: "").map(\.name) == ["Sources", "README.md", "docs", "NOTES.md"])
        #expect(set.applied(to: [], in: "docs").map(\.type) == ["tree"])
        #expect(set.applied(to: [], in: "docs/guide").map(\.path) == ["docs/guide/start.md"])
    }

    @Test mutating func namesItself() {
        set.write("b", to: "Sources/x.swift", before: "a", seen: nil)
        #expect(set.suggestion == "update x.swift")
        set.create("y.swift")
        #expect(set.suggestion == "update 2 files")
    }

    @Test mutating func survivesTheDisk() throws {
        set.write("b", to: "x.swift", before: "a", seen: "1")
        #expect(try JSONDecoder().decode(ChangeSet.self, from: JSONEncoder().encode(set)) == set)
    }
}

@Suite struct ArchiveTests {
    private func demo() async throws -> URL {
        try await GitLab(Demo.instance, credential: nil, transport: Demo(delay: .zero)).file(Calls.archive("hoshi/planetarium", ref: "main"))
    }

    @Test func readsARepository() async throws {
        let archive = try #require(Archive(file: await demo()))
        #expect(archive.list("Sources/Sky").map(\.path) == ["Sources/Sky/SkyRenderer.swift"])
        #expect(archive.read("Sources/Sky/SkyRenderer.swift").map { String(decoding: $0, as: UTF8.self) }?.hasPrefix("import MetalKit") == true)
        let found = archive.search("mtkviewdelegate")
        #expect(found.map(\.path) == ["Sources/Sky/SkyRenderer.swift"] && found[0].line == 5 && found[0].text.hasPrefix("final class"))
    }

    /// What git itself writes: a header with the commit, folders, a name longer than the header has room for.
    @Test func readsWhatGitWrites() async throws {
        #if os(macOS)
        let folder = FileManager.default.temporaryDirectory.appending(path: "ponpoko-" + UUID().uuidString)
        let long = "a-folder-with-a-long-name/" + String(repeating: "deep/", count: 40) + "file.txt"
        try FileManager.default.createDirectory(at: folder.appending(path: long).deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("deep".utf8).write(to: folder.appending(path: long))
        try Data("звёзды".utf8).write(to: folder.appending(path: "имя.txt"))
        func git(_ words: String...) throws {
            let p = Process()
            p.executableURL = URL(filePath: "/usr/bin/git")
            p.arguments = ["-C", folder.path, "-c", "user.name=t", "-c", "user.email=t@example.org", "-c", "commit.gpgsign=false"] + words
            p.standardOutput = FileHandle.nullDevice
            try p.run()
            p.waitUntilExit()
            #expect(p.terminationStatus == 0)
        }
        try git("init", "-q")
        try git("add", ".")
        try git("commit", "-qm", "one")
        try git("archive", "--format=tar", "--prefix=sky-main-1/", "-o", "out.tar", "HEAD")
        let archive = try #require(Archive(file: folder.appending(path: "out.tar")))
        #expect(archive.sha?.count == 40)
        #expect(archive.read(long) == Data("deep".utf8))
        #expect(archive.read("имя.txt") == Data("звёзды".utf8))
        #expect(archive.list("").map(\.path).sorted() == ["a-folder-with-a-long-name", "имя.txt"])
        #endif
    }

    @Test func aBrokenFileIsNoArchive() { #expect(Archive(Data(repeating: 65, count: 2000)) == nil) }

    @Test func keepsOneCopyOfAProject() async throws {
        let library = Library(account: UUID(), in: FileManager.default.temporaryDirectory.appending(path: "ponpoko-" + UUID().uuidString))
        _ = try await library.keep(demo(), project: "hoshi/planetarium", ref: "main")
        let copies = try await library.keep(demo(), project: "hoshi/planetarium", ref: "sky-tiles")
        #expect(copies.map(\.ref) == ["sky-tiles"] && copies[0].bytes > 1000)
        #expect(library.open(copies[0])?.read("LICENSE") != nil)
        #expect(library.remove(copies[0]).isEmpty && library.open(copies[0]) == nil)
    }

    @Test func whatWasSaidTravelsWithTheFiles() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "ponpoko-" + UUID().uuidString), id = UUID()
        let library = Library(account: id, in: root)
        _ = try await library.keep(demo(), project: "hoshi/planetarium", ref: "main")
        let bag = try #require(library.bag())
        await bag.answers.keep(Data("said".utf8), as: "talk", of: id)
        var copies = try library.pack(bag, into: "hoshi/planetarium", number: 77, issues: 3, reviews: 2)
        #expect(copies[0].issues == 3 && copies[0].reviews == 2 && copies[0].number == 77)
        #expect(await library.answers(copies[0])?.find("talk", of: id)?.data == Data("said".utf8))
        // newer files alone leave it where it is
        copies = try await library.keep(demo(), project: "hoshi/planetarium", ref: "main")
        #expect(await library.answers(copies[0])?.find("talk", of: id)?.data == Data("said".utf8))
        // a second bag throws the first one away, and one for a project that was removed meanwhile is thrown away itself
        copies = try library.pack(try #require(library.bag()), into: "hoshi/planetarium", number: 77, issues: 0, reviews: 0)
        #expect(await library.answers(copies[0])?.find("talk", of: id) == nil)
        _ = try library.pack(try #require(library.bag()), into: "hoshi/other", number: 1, issues: 0, reviews: 0)
        func folders() -> Int { (try? FileManager.default.contentsOfDirectory(at: root.appending(path: "offline/" + id.uuidString), includingPropertiesForKeys: nil).count { $0.hasDirectoryPath }) ?? 0 }
        #expect(folders() == 1)
        #expect(library.remove(copies[0]).isEmpty && folders() == 0)
    }
}
