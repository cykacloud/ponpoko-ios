import Foundation
import GitLabAPI
import Vault

/// A project that stands as a folder in the system's Files.
public struct Drawer: Codable, Sendable, Hashable, Identifiable {
    public var account: UUID
    public var project: Int
    public var path: String
    public var name: String
    public var branch: String
    public var id: String { "\(account) \(project)" }
    public init(account: UUID, project: Int, path: String, name: String, branch: String) { self.account = account; self.project = project; self.path = path; self.name = name; self.branch = branch }

    public static func shelf(in folder: URL) -> Shelf<[Drawer]> { Shelf("drawers", in: folder) }
    /// The mark the system keeps of what it has seen may take 500 bytes, and every project takes its place there.
    public static let most = 20
}

/// The repositories of one account as folders and files, for reading. What Files of iOS asks is answered from here; the
/// names of the system's own things stay in its extension.
public struct Cabinet: Sendable {
    /// A project by its number, or something in it by its path.
    public struct Name: Hashable, Sendable {
        public var project: Int
        public var path: String
        public init(_ project: Int, _ path: String = "") { self.project = project; self.path = path }
        public init?(_ raw: String) {
            let parts = raw.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false)
            guard let n = parts.first.flatMap({ Int($0) }) else { return nil }
            self.init(n, parts.count > 1 ? String(parts[1]) : "")
        }
        public var raw: String { path.isEmpty ? String(project) : "\(project)/\(path)" }
        /// nil for a project: it stands at the top.
        public var parent: Name? { path.isEmpty ? nil : Name(project, path.contains("/") ? String(path[..<path.lastIndex(of: "/")!]) : "") }
    }

    public struct Thing: Hashable, Sendable {
        public var name: Name
        public var title: String
        public var isFolder: Bool
        /// Changes when what is inside does.
        public var version: String
    }

    public let gitlab: GitLab
    public let drawers: [Drawer]
    public init(_ gitlab: GitLab, _ drawers: [Drawer]) { self.gitlab = gitlab; self.drawers = drawers }

    private func drawer(_ id: Int) throws(Failure) -> Drawer { if let d = drawers.first(where: { $0.project == id }) { d } else { throw .notFound } }

    public var top: [Thing] {
        // two projects may be called the same, and a folder can't hold both names
        let taken = Dictionary(grouping: drawers) { $0.name.lowercased() }
        return drawers.map { d in Thing(name: Name(d.project), title: Self.safe(taken[d.name.lowercased()]!.count > 1 ? d.path.replacing("/", with: " – ") : d.name), isFolder: true, version: d.name + d.branch) }
    }

    /// A hundred at a time; the number of the next page, when there is one.
    public func inside(_ name: Name, page: Int = 1) async throws -> (things: [Thing], next: Int?) {
        let d = try drawer(name.project), found = try await gitlab.page(Calls.tree(ProjectID(d.project), path: name.path, ref: d.branch), page, size: 100)
        return (found.items.compactMap { Self.thing($0, of: d.project) }, found.next)
    }

    public func thing(_ name: Name) async throws -> Thing {
        guard let parent = name.parent else { _ = try drawer(name.project); return top.first { $0.name == name }! }
        var page: Int? = 1
        while let n = page {
            let (things, next) = try await inside(parent, page: n)
            if let it = things.first(where: { $0.name == name }) { return it }
            page = next
        }
        throw Failure.notFound
    }

    /// The file itself, in a place of its own that is the caller's to remove.
    public func contents(_ name: Name) async throws -> URL {
        let d = try drawer(name.project)
        return try await gitlab.file(Calls.raw(ProjectID(d.project), name.path, ref: d.branch))
    }

    // MARK: what has changed

    /// Where every branch stands: "12:9b7e51d0ab 15:…". A project whose server doesn't answer keeps its old place.
    public func mark(_ old: String? = nil, only project: Int? = nil) async throws -> String {
        let before = Self.places(old ?? "")
        return try await withThrowingTaskGroup(of: (Int, String).self) { group in
            for d in drawers where project == nil || d.project == project {
                group.addTask {
                    do { return (d.project, String(try await gitlab.get(Calls.commit(ProjectID(d.project), d.branch)).id.prefix(10))) } catch Failure.notFound { return (d.project, "0") } catch { if let was = before[d.project] { return (d.project, was) } else { throw error } }
                }
            }
            return try await group.reduce(into: [:]) { $0[$1.0] = $1.1 }.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }.joined(separator: " ")
        }
    }
    static func places(_ mark: String) -> [Int: String] {
        mark.split(separator: " ").reduce(into: [:]) { let p = $1.split(separator: ":"); if p.count == 2, let n = Int(p[0]) { $0[n] = String(p[1]) } }
    }

    /// What is new and what is gone between two marks. nil when there is too much of it to tell, or the old place is no longer
    /// known to the server: then everything that was looked at is to be read again.
    public func changes(from old: String, to new: String) async throws -> (new: [Thing], gone: [Name])? {
        let was = Self.places(old), now = Self.places(new)
        var fresh = top.filter { was[$0.name.project] == nil }, gone = was.keys.filter { now[$0] == nil }.map { Name($0) }
        for (id, sha) in now.sorted(by: { $0.key < $1.key }) {
            guard let before = was[id], before != sha else { continue }
            guard before != "0", sha != "0", let all = try? await gitlab.get(Calls.compare(ProjectID(id), from: before, to: sha, straight: true)), all.compareTimeout != true, all.diffs.count < 300 else { return nil }
            // a file is new in its folder, and the folder in the one above it
            var touched = Set<Name>(), folders = Set<Name>()
            for path in all.diffs.flatMap({ [$0.oldPath, $0.newPath] }) {
                var name = Name(id, path)
                while let parent = name.parent { touched.insert(name); folders.insert(parent); name = parent }
            }
            guard folders.count <= 40 else { return nil }
            var there = Set<Name>()
            for folder in folders.sorted(by: { $0.path < $1.path }) {
                // a folder that is gone is told of by the one above it
                var page: Int? = 1
                while let n = page {
                    guard let (things, next) = try await found({ try await inside(folder, page: n) }) else { break }
                    for t in things where touched.contains(t.name) { there.insert(t.name); fresh.append(t) }
                    page = next
                }
            }
            gone += touched.subtracting(there).sorted { $0.path < $1.path }
        }
        return (fresh, gone)
    }
    private func found<A>(_ ask: () async throws -> A) async throws -> A? { do { return try await ask() } catch Failure.notFound { return nil } }

    private static func thing(_ item: TreeItem, of project: Int) -> Thing? {
        // a submodule is another repository, and there is nothing of it here
        item.type == "commit" ? nil : Thing(name: Name(project, item.path), title: safe(item.name), isFolder: item.isFolder, version: item.id)
    }
    /// A name in a folder has no slash, and doesn't hide itself unless it does so in the repository.
    private static func safe(_ name: String) -> String { name.replacing("/", with: "–").replacing(":", with: "–") }
}
