import Foundation

/// Groups in groups in groups, with the projects in them, put together from two flat lists: GitLab gives both at once,
/// so nothing has to be asked for when a group is opened.
public struct Grove: Codable, Sendable, Hashable {
    public var groups: [Group]
    public var projects: [Project]
    /// Whose insides these are; nil for everything the person belongs to.
    public var root: String?
    /// There is more than was asked for.
    public var cut: Bool

    public init(groups: [Group], projects: [Project], root: String? = nil, cut: Bool = false) { self.groups = groups; self.projects = projects; self.root = root; self.cut = cut }

    public struct Node: Sendable, Hashable, Identifiable {
        public var path: String
        public var name: String
        public var avatarUrl: String?
        public var webUrl: String?
        /// Somebody's own space, not a group.
        public var isPerson = false
        public var groups: [Node] = []
        public var projects: [Project] = []
        public var id: String { path }
        public init(path: String, name: String, groups: [Node] = []) { self.path = path; self.name = name; self.groups = groups }
        /// Projects in it and in everything under it.
        public var count: Int { projects.count + groups.reduce(0) { $0 + $1.count } }
    }

    /// What a list shows, from top to bottom.
    public struct Row: Sendable, Hashable, Identifiable {
        public enum Kind: Sendable, Hashable { case group(Node, isOpen: Bool), project(Project) }
        public var id: String
        public var depth: Int
        public var kind: Kind
    }

    /// The groups at the top, each with everything under it, and what lies beside them.
    public func planted() -> Node {
        let top = root ?? ""
        var nodes: [String: Node] = [top: Node(path: top, name: top)]
        // one may belong to a group and not to the one it is in: that one is known by its path alone
        func reach(_ path: String) {
            guard nodes[path] == nil else { return }
            nodes[path] = Node(path: path, name: path.split(separator: "/").last.map(String.init) ?? path)
            if let above = Self.above(path), above != top { reach(above) }
        }
        for g in groups where g.fullPath != top && Self.lies(g.fullPath, in: root) {
            reach(g.fullPath)
            nodes[g.fullPath]!.name = g.name
            nodes[g.fullPath]!.avatarUrl = g.avatarUrl
            nodes[g.fullPath]!.webUrl = g.webUrl
        }
        for p in projects {
            let home = p.namespace?.fullPath ?? Self.above(p.pathWithNamespace) ?? top
            guard home == top || Self.lies(home, in: root) else { continue }
            reach(home)
            if p.namespace?.kind == "user" { nodes[home]!.isPerson = true; nodes[home]!.name = p.namespace?.name ?? home; nodes[home]!.avatarUrl = p.namespace?.avatarUrl }
            nodes[home]!.projects.append(p)
        }
        // from the deepest up, so that each is whole when it goes into the one above
        for path in nodes.keys.filter({ $0 != top }).sorted(by: { ($0.count(where: { $0 == "/" }), $0) > ($1.count(where: { $0 == "/" }), $1) }) {
            var node = nodes.removeValue(forKey: path)!
            node.sort()
            nodes[Self.above(path).flatMap { nodes[$0] == nil ? nil : $0 } ?? top]!.groups.append(node)
        }
        var whole = nodes[top]!
        whole.sort()
        return whole
    }

    private static func above(_ path: String) -> String? { path.lastIndex(of: "/").map { String(path[..<$0]) } }
    private static func lies(_ path: String, in root: String?) -> Bool { root.map { path == $0 || path.hasPrefix($0 + "/") } ?? true }
}

public extension Grove.Node {
    fileprivate mutating func sort() {
        // people's own spaces after groups
        groups.sort { ($0.isPerson ? 1 : 0, $0.name.lowercased()) < ($1.isPerson ? 1 : 0, $1.name.lowercased()) }
        projects.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func find(_ path: String) -> Self? {
        if self.path == path { return self }
        guard self.path.isEmpty || path.hasPrefix(self.path + "/") else { return nil }
        for g in groups { if let found = g.find(path) { return found } }
        return nil
    }

    /// All groups under it.
    var paths: [String] { groups.flatMap { [$0.path] + $0.paths } }

    /// The rows under it with these groups open. A group that holds nothing but one other goes with it in one row,
    /// `Telegram / Bots`. With a word only what has it stays, and the way to it stands open.
    func rows(open: Set<String>, word: String = "", mark: String = "") -> [Grove.Row] {
        let words = word.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        var rows: [Grove.Row] = []
        list(open, words, mark, 0, &rows)
        return rows
    }

    private func list(_ open: Set<String>, _ words: [String], _ mark: String, _ depth: Int, _ rows: inout [Grove.Row]) {
        for g in groups { g.row(open, words, mark, depth, &rows) }
        for p in projects where words.isEmpty || Self.has(words, p.pathWithNamespace, p.name) { rows.append(.init(id: mark + p.pathWithNamespace + "#", depth: depth, kind: .project(p))) }
    }

    /// Itself and what is under it.
    func row(_ open: Set<String>, _ words: [String] = [], _ mark: String, _ depth: Int, _ rows: inout [Grove.Row]) {
        var node = self
        while node.groups.count == 1, node.projects.isEmpty, let only = node.groups.first {
            var next = only
            next.name = node.name + " / " + only.name
            next.avatarUrl = only.avatarUrl ?? node.avatarUrl
            node = next
        }
        guard !words.isEmpty else {
            let isOpen = open.contains(node.path)
            rows.append(.init(id: mark + node.path, depth: depth, kind: .group(node, isOpen: isOpen)))
            if isOpen { node.list(open, [], mark, depth + 1, &rows) }
            return
        }
        var under: [Grove.Row] = []
        // a word that is in the group's own path is in the paths of all it holds: what is left of it is looked for below
        let left = words.filter { !Self.has([$0], node.path, node.name) }
        if left.isEmpty {
            let isOpen = open.contains(node.path)
            rows.append(.init(id: mark + node.path, depth: depth, kind: .group(node, isOpen: isOpen)))
            if isOpen { node.list(open, [], mark, depth + 1, &rows) }
            return
        }
        node.list(open, words, mark, depth + 1, &under)
        guard !under.isEmpty else { return }
        rows.append(.init(id: mark + node.path, depth: depth, kind: .group(node, isOpen: true)))
        rows += under
    }

    private static func has(_ words: [String], _ path: String, _ name: String) -> Bool {
        let all = (path + " " + name).lowercased()
        return words.allSatisfy(all.contains)
    }
}

public extension GitLab {
    /// Everything the person belongs to. GitLab counts the groups under a group of theirs as theirs too.
    @concurrent func grove() async throws -> Grove {
        async let groups = all(Endpoint<[Group]>(.get, ["groups"], query: ["min_access_level": "10", "order_by": "path"]))
        async let projects = all(Endpoint<[Project]>(.get, ["projects"], query: ["membership": "true", "simple": "true", "archived": "false", "order_by": "id"]))
        let found = try await (groups, projects)
        return Grove(groups: found.0, projects: found.1, cut: found.0.count >= 1000 || found.1.count >= 1000)
    }

    /// What is in a group, to the very bottom.
    /// Of a very large one only the beginning comes, with a mark that it is cut: gitlab.com has groups of thousands.
    @concurrent func grove(under group: Group) async throws -> Grove {
        let below = Endpoint<[Group]>(.get, ["groups", String(group.id), "descendant_groups"], query: ["order_by": "path"])
        let inside = Endpoint<[Project]>(.get, ["groups", String(group.id), "projects"], query: ["include_subgroups": "true", "simple": "true", "archived": "false", "order_by": "last_activity_at", "with_shared": "false"])
        async let first = page(below, 1, size: 100)
        async let second = page(inside, 1, size: 100)
        var (groups, projects) = try await (first, second)
        func isHuge(_ next: Int?, _ total: Int?) -> Bool { next != nil && (total ?? .max) > 500 }
        if isHuge(groups.next, groups.total) || isHuge(projects.next, projects.total) { return Grove(groups: groups.items, projects: projects.items, root: group.fullPath, cut: true) }
        while let next = groups.next { let more = try await page(below, next, size: 100); groups.items += more.items; groups.next = more.next }
        while let next = projects.next { let more = try await page(inside, next, size: 100); projects.items += more.items; projects.next = more.next }
        return Grove(groups: groups.items, projects: projects.items, root: group.fullPath)
    }
}
