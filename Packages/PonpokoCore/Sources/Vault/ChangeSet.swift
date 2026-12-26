import Foundation
import GitLabAPI

/// One file as it is changed on this device and not yet committed.
public struct FileChange: Codable, Sendable, Hashable, Identifiable {
    public enum Kind: Sendable, Hashable { case added, edited, moved, deleted }

    /// Where the file will be.
    public var path: String
    /// Where it is on the server; nil for a new one.
    public var was: String?
    /// The commit that last touched it when it was read: a later one means somebody else has changed it since.
    public var seen: String?
    /// Its text on the server; nil for a new file and for one that is moved or deleted without being read.
    public var before: String?
    /// Its text now; nil when it is deleted, or moved as it is.
    public var after: String?
    public var gone: Bool
    public var id: String { path + (gone ? "\u{0}" : "") }

    public init(path: String, was: String? = nil, seen: String? = nil, before: String? = nil, after: String? = nil, gone: Bool = false) {
        self.path = path
        self.was = was
        self.seen = seen
        self.before = before
        self.after = after
        self.gone = gone
    }

    public var kind: Kind { gone ? .deleted : was == nil ? .added : was != path ? .moved : .edited }
    public var name: String { path.split(separator: "/").last.map(String.init) ?? path }

    var action: Calls.Change {
        switch kind {
        case .added: .create(path, text: after ?? "")
        case .edited: .update(path, text: after ?? "", seen: seen)
        case .moved: .move(from: was ?? path, to: path, text: after, seen: seen)
        case .deleted: .delete(was ?? path, seen: seen)
        }
    }
}

/// What is changed in one branch of one project and waits for a commit. It lives on the device until it is committed or
/// thrown away.
public struct ChangeSet: Codable, Sendable, Hashable, Identifiable {
    /// The project's path.
    public var project: String
    public var branch: String
    public private(set) var files: [FileChange] = []
    public var message = ""
    public var changedAt = Date()
    public var id: String { project + "\u{0}" + branch }

    public init(project: String, branch: String) { self.project = project; self.branch = branch }

    public var isEmpty: Bool { files.isEmpty }
    public var actions: [Calls.Change] { files.map(\.action) }

    /// The file as it is here, by the path it has now.
    public subscript(path: String) -> FileChange? { files.first { $0.path == path && !$0.gone } }
    /// Not to be found under this path any more: deleted, or moved away.
    public func hides(_ path: String) -> Bool { self[path] == nil && files.contains { $0.was == path && ($0.gone || $0.path != path) } }

    private mutating func put(_ file: FileChange) {
        changedAt = Date()
        // back where it was and as it was: nothing to commit
        let same = !file.gone && file.was == file.path && (file.after == nil || file.after == file.before)
        let at = files.firstIndex { file.was != nil ? $0.was == file.was : $0.was == nil && $0.path == file.path }
        switch (at, same) {
        case let (i?, true): files.remove(at: i)
        case let (i?, false): files[i] = file
        case (nil, true): break
        case (nil, false): files.append(file); files.sort { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        }
    }

    /// `before` and `seen` say what the server has, and only matter the first time a file is touched.
    public mutating func write(_ text: String, to path: String, before: String, seen: String?) {
        var file = self[path] ?? FileChange(path: path, was: path, seen: seen, before: before)
        if file.was != nil, file.before == nil { file.before = before }
        file.after = text
        put(file)
    }

    public mutating func create(_ path: String, text: String = "") {
        // made again where a file has just been deleted: the same file, with another text
        if let i = files.firstIndex(where: { $0.gone && $0.was == path }) {
            var file = files.remove(at: i)
            (file.gone, file.after) = (false, text)
            put(file)
        } else { put(FileChange(path: path, after: text)) }
    }

    public mutating func delete(_ path: String, before: String? = nil, seen: String? = nil) {
        if let file = self[path] {
            guard let was = file.was else { files.removeAll { $0.id == file.id }; changedAt = Date(); return }
            put(FileChange(path: was, was: was, seen: file.seen, before: file.before, gone: true))
        } else { put(FileChange(path: path, was: path, seen: seen, before: before, gone: true)) }
    }

    /// False when something is already there.
    public mutating func move(_ path: String, to new: String, before: String? = nil, seen: String? = nil) -> Bool {
        guard new != path, self[new] == nil else { return new == path }
        var file = self[path] ?? FileChange(path: path, was: path, seen: seen, before: before)
        if file.was == nil { files.removeAll { $0.id == file.id } }
        file.path = new
        put(file)
        files.sort { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        return true
    }

    public mutating func drop(_ file: FileChange) { files.removeAll { $0.id == file.id }; changedAt = Date() }

    /// A file somebody else has committed meanwhile, with their text taken in: from now on this is what mine is compared with.
    public mutating func rebase(_ file: FileChange, onto text: String, seen: String?, merged: String) {
        guard let i = files.firstIndex(where: { $0.id == file.id }) else { return }
        files[i].before = text
        files[i].seen = seen
        files[i].after = merged
        if files[i].was == files[i].path, merged == text { files.remove(at: i) }
    }

    /// A folder as it will be: what was deleted or moved away is gone, new files stand in their places.
    public func applied(to items: [TreeItem], in folder: String) -> [TreeItem] {
        var out = items.filter { $0.isFolder || !hides($0.path) }
        let prefix = folder.isEmpty ? "" : folder + "/"
        for file in files where !file.gone && file.was != file.path && file.path.hasPrefix(prefix) {
            let rest = file.path.dropFirst(prefix.count).split(separator: "/")
            guard let first = rest.first else { continue }
            let path = prefix + first
            if !out.contains(where: { $0.path == path }) { out.append(TreeItem(id: "new " + path, name: String(first), type: rest.count > 1 ? "tree" : "blob", path: path)) }
        }
        return out
    }

    /// What `git` would write by itself: a first line that says what is done.
    public var suggestion: String {
        guard let first = files.first else { return "" }
        let word = switch first.kind { case .added: "add"; case .edited: "update"; case .moved: "move"; case .deleted: "remove" }
        guard Set(files.map(\.kind)).count == 1 else { return "update \(files.count) files" }
        return files.count == 1 ? first.kind == .moved ? "move \((first.was ?? "").split(separator: "/").last ?? "") to \(first.path)" : "\(word) \(first.name)" : "\(word) \(files.count) files"
    }
}
