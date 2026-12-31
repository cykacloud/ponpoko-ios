import Foundation

/// A `.tar` as GitLab makes it, read in place: the file is mapped and nothing is unpacked.
public struct Archive: Sendable {
    public struct Entry: Sendable, Hashable { public var path: String; public var isFolder: Bool; var from: Int; var size: Int }

    public let entries: [Entry]
    /// The commit it was made of, as git writes it in the header.
    public let sha: String?
    private let data: Data
    private let places: [String: Int]

    public init?(file: URL) {
        guard let data = try? Data(contentsOf: file, options: .alwaysMapped) else { return nil }
        self.init(data)
    }

    public init?(_ data: Data) {
        self.data = data
        var found: [Entry] = [], sha: String?, long: String?
        var at = data.startIndex
        while at + 512 <= data.endIndex, data[at] != 0 {
            let head = data[at..<(at + 512)]
            func text(_ from: Int, _ count: Int) -> String { String(decoding: head[(at + from)..<(at + from + count)].prefix { $0 != 0 }, as: UTF8.self) }
            guard let size = Int(text(124, 12).trimmingCharacters(in: .whitespaces), radix: 8), size >= 0 else { return nil }
            let body = at + 512, kind = head[at + 156]
            guard body + size <= data.endIndex else { return nil }
            let prefix = text(345, 155), name = text(0, 100)
            switch kind {
            case UInt8(ascii: "g"), UInt8(ascii: "x"):
                for (key, value) in Self.notes(data[body..<(body + size)]) { if key == "comment" { sha = value } else if key == "path" { long = value } }
            case UInt8(ascii: "L"): long = String(decoding: data[body..<(body + size)].prefix { $0 != 0 }, as: UTF8.self)
            case UInt8(ascii: "0"), 0, UInt8(ascii: "5"):
                let whole = long ?? (prefix.isEmpty ? name : prefix + "/" + name)
                long = nil
                // everything lies in one folder named after the project and the commit
                let path = whole.split(separator: "/", omittingEmptySubsequences: true).dropFirst().joined(separator: "/")
                if !path.isEmpty { found.append(Entry(path: path, isFolder: kind == UInt8(ascii: "5"), from: body, size: size)) }
            // a link, a device: nothing to read
            default: long = nil
            }
            at = body + (size + 511) / 512 * 512
        }
        entries = found
        self.sha = sha
        places = Dictionary(found.enumerated().map { ($1.path, $0) }) { _, b in b }
    }

    /// `52 comment=9b7e51d…\n`, one after another.
    private static func notes(_ data: Data) -> [(String, String)] {
        var out: [(String, String)] = [], rest = data
        while let space = rest.firstIndex(of: 0x20), let length = Int(String(decoding: rest[rest.startIndex..<space], as: UTF8.self)), length > 0, rest.startIndex + length <= rest.endIndex {
            let line = String(decoding: rest[(space + 1)..<(rest.startIndex + length)], as: UTF8.self)
            if let cut = line.firstIndex(of: "=") { out.append((String(line[..<cut]), String(line[line.index(after: cut)...].dropLast()))) }
            rest = rest[(rest.startIndex + length)...]
        }
        return out
    }

    public func read(_ path: String) -> Data? { places[path].map { Data(data[entries[$0].from..<(entries[$0].from + entries[$0].size)]) } }

    /// What lies right in a folder.
    public func list(_ folder: String) -> [Entry] {
        let prefix = folder.isEmpty ? "" : folder + "/"
        return entries.filter { $0.path.hasPrefix(prefix) && !$0.path.dropFirst(prefix.count).contains("/") && $0.path != folder }
    }

    public struct Found: Sendable, Hashable { public var path: String; public var line: Int; public var text: String }

    /// Lines with these words, in files that are text. The first of each file.
    public func search(_ words: String, most: Int = 60) -> [Found] {
        var out: [Found] = []
        for entry in entries where !entry.isFolder && entry.size < 1_000_000 {
            if Task.isCancelled || out.count == most { break }
            let body = data[entry.from..<(entry.from + entry.size)]
            guard !body.prefix(1000).contains(0), let text = String(data: body, encoding: .utf8), let hit = text.range(of: words, options: .caseInsensitive) else { continue }
            let line = text[..<hit.lowerBound].unicodeScalars.count { $0 == "\n" } + 1
            let start = text[..<hit.lowerBound].lastIndex(where: \.isNewline).map { text.index(after: $0) } ?? text.startIndex
            out.append(Found(path: entry.path, line: line, text: String(text[start...].prefix { !$0.isNewline }.prefix(300))))
        }
        return out
    }
}

/// Repositories taken along: one file for each, by account.
public struct Library: Sendable {
    public struct Copy: Codable, Sendable, Hashable, Identifiable {
        public var project: String
        public var ref: String
        public var sha: String?
        public var bytes: Int
        public var at: Date
        /// How many issues and merge requests came along with the files.
        public var issues: Int?
        public var reviews: Int?
        /// The project's number: screens ask by it as often as by the path.
        public var number: Int?
        var file: String
        /// The folder with what the server answered about them.
        var bag: String?
        public var id: String { project }
    }

    let folder: URL
    private let shelf: Shelf<[Copy]>
    public init(account: UUID, in root: URL) {
        folder = root.appending(path: "offline/" + account.uuidString)
        shelf = Shelf("copies", in: folder)
    }

    public func copies() -> [Copy] { shelf.read() ?? [] }

    /// One copy of a project: a newer one takes its place.
    public func keep(_ archive: URL, project: String, ref: String) throws -> [Copy] {
        guard let read = Archive(file: archive) else { throw CocoaError(.fileReadCorruptFile) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var folder = folder
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
        let name = UUID().uuidString + ".tar", place = folder.appending(path: name)
        try FileManager.default.moveItem(at: archive, to: place)
        #if os(iOS)
        try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: place.path)
        #endif
        let size = (try? FileManager.default.attributesOfItem(atPath: place.path)[.size] as? Int) ?? 0
        var all = copies()
        let old = all.first { $0.project == project }
        if let old { try? FileManager.default.removeItem(at: folder.appending(path: old.file)) }
        all.removeAll { $0.project == project }
        // what was said stays as it was until it is asked for again
        all.append(Copy(project: project, ref: ref, sha: read.sha, bytes: size, at: Date(), issues: old?.issues, reviews: old?.reviews, number: old?.number, file: name, bag: old?.bag))
        try shelf.write(all.sorted { $0.project < $1.project })
        return copies()
    }

    /// An empty place for answers of the server. It belongs to no copy until it is packed.
    public struct Bag: Sendable { let name: String; public let answers: Cache }
    public func bag() -> Bag? {
        let name = UUID().uuidString
        return Cache(file: folder.appending(path: name + "/answers.sqlite")).map { Bag(name: name, answers: $0) }
    }

    /// The full bag takes the place of the one the copy had. The copy may have been removed in the meantime.
    public func pack(_ bag: Bag, into project: String, number: Int, issues: Int, reviews: Int) throws -> [Copy] {
        var all = copies()
        guard let i = all.firstIndex(where: { $0.project == project }) else { drop(bag); return all }
        if let old = all[i].bag { try? FileManager.default.removeItem(at: folder.appending(path: old)) }
        (all[i].bag, all[i].number, all[i].issues, all[i].reviews) = (bag.name, number, issues, reviews)
        try shelf.write(all)
        return copies()
    }
    public func drop(_ bag: Bag) { try? FileManager.default.removeItem(at: folder.appending(path: bag.name)) }

    /// What the server said about the project when it was taken.
    public func answers(_ copy: Copy) -> Cache? { copy.bag.flatMap { Cache(file: folder.appending(path: $0 + "/answers.sqlite")) } }

    public func open(_ copy: Copy) -> Archive? { Archive(file: folder.appending(path: copy.file)) }

    public func remove(_ copy: Copy) -> [Copy] {
        try? FileManager.default.removeItem(at: folder.appending(path: copy.file))
        if let bag = copy.bag { try? FileManager.default.removeItem(at: folder.appending(path: bag)) }
        try? shelf.write(copies().filter { $0.id != copy.id })
        return copies()
    }

    public func removeAll() { try? FileManager.default.removeItem(at: folder) }
}
