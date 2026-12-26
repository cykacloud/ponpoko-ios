import Foundation

// GLQL is GitLab's own language of questions: `type = Issue AND assignee = currentUser() AND state = opened`. People write
// it into descriptions and wikis as a ```glql block, and since 18.7 the server answers it over REST in every edition.

public extension Calls {
    /// `text` is a whole block as people write it: YAML with the question, the fields and the project.
    static func glql(_ text: String, after: String? = nil) -> Endpoint<Found> {
        Endpoint(.post, ["glql"], body: ["glql_yaml": .string(text)].merging(after.map { ["after": .string($0)] } ?? [:]) { $1 })
    }
}

/// A question with what to show of the answer.
public struct GLQL: Codable, Sendable, Hashable {
    public enum Kind: String, Codable, Sendable, CaseIterable { case issues = "Issue", mergeRequests = "MergeRequest", pipelines = "Pipeline" }

    /// The server answers only inside a project or a group.
    public var space: Space?
    public var text: String
    public var fields: [String]
    public var sort: String?
    public var limit: Int

    public init(_ text: String, in space: Space? = nil, fields: [String] = [], sort: String? = nil, limit: Int = 20) {
        self.text = text
        self.space = space
        self.fields = fields
        self.sort = sort
        self.limit = limit
    }

    /// What `type = …` says; a question without a type is about issues.
    public var kind: Kind? {
        guard let m = text.firstMatch(of: /(?i)\btype\s*=\s*"?(\w+)/) else { return .issues }
        return Kind.allCases.first { $0.rawValue.lowercased() == m.1.lowercased() }
    }

    /// What a row needs to be worth looking at. An unknown field would fail the whole answer, so each kind has its own.
    var shown: [String] {
        if !fields.isEmpty { return fields }
        return switch kind {
        case .issues: ["title", "state", "author", "assignees", "labels", "milestone", "due", "updated"]
        case .mergeRequests: ["title", "state", "draft", "author", "reviewers", "approved", "labels", "updated"]
        case .pipelines: ["id", "status", "ref", "name", "duration", "created"]
        case nil: []
        }
    }

    public var block: String {
        var lines: [String] = []
        if let space { lines.append("\(space.isGroup ? "group" : "project"): \(Self.quoted(space.raw))") }
        if !shown.isEmpty { lines.append("fields: \(shown.joined(separator: ", "))") }
        if let sort, !sort.isEmpty { lines.append("sort: \(sort)") }
        lines.append("limit: \(min(100, max(1, limit)))")
        lines.append("query: \(text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " "))")
        return lines.joined(separator: "\n")
    }

    private static func quoted(_ s: String) -> String { s.contains(/[^\w\/.\-]/) ? "\"\(s.replacing("\"", with: ""))\"" : s }

    /// A block out of a text: one that names no project is about the project it stands in, as on GitLab's own pages.
    public static func whole(_ block: String, in space: Space?) -> String {
        var text = block.trimmingCharacters(in: .whitespacesAndNewlines)
        // the older form: the settings between two lines of dashes, and the question under them
        if text.hasPrefix("---") {
            let parts = text.dropFirst(3).components(separatedBy: "\n---")
            if parts.count > 1 { text = parts[0].trimmingCharacters(in: .newlines) + "\nquery: " + parts[1...].joined(separator: " ").split(whereSeparator: \.isNewline).joined(separator: " ") }
        }
        if text.firstMatch(of: /(?m)^\s*query\s*:/) == nil { text = "query: " + text.split(whereSeparator: \.isNewline).joined(separator: " ") }
        if let space, text.firstMatch(of: /(?i)\b(project|group|namespace)\b\s*(:|=|\bin\b)/) == nil { text = "\(space.isGroup ? "group" : "project"): \(quoted(space.raw))\n" + text }
        return text
    }

    /// How a block wants to be shown: `list`, `orderedList`, `table`, or a chart.
    public static func display(_ block: String) -> String { block.firstMatch(of: /(?m)^\s*display\s*:\s*"?(\w+)/).map { String($0.1) } ?? "table" }
}

/// What a question found: rows of values whose names the question itself chose.
public struct Found: Codable, Sendable, Hashable {
    public struct Field: Codable, Sendable, Hashable, Identifiable {
        public var key: String
        public var label: String
        public var name: String
        public var id: String { key }
        public init(key: String, label: String, name: String) { self.key = key; self.label = label; self.name = name }
    }

    public struct Item: Codable, Sendable, Hashable, Identifiable {
        public var values: [String: JSON]
        public init(_ values: [String: JSON]) { self.values = values }
        public init(from decoder: any Decoder) throws { values = try decoder.singleValueContainer().decode([String: JSON].self) }
        public func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(values) }

        public var id: String { values["id"]?.text ?? address ?? title }
        public var title: String { values["title"]?.text ?? values["name"]?.text ?? values["id"]?.text.map { "#" + $0 } ?? "" }
        /// From the root of the host for some things, whole for others.
        public var address: String? { ["webUrl", "webPath", "path"].lazy.compactMap { values[$0]?.text }.first { $0.hasPrefix("/") || $0.hasPrefix("http") } }
        /// `#19`, `!8`
        public var reference: String? { values["reference"]?.text }
        /// opened, closed, merged: GitLab says OPEN about an issue and opened about a merge request.
        public var state: String? { values["state"]?.text.map { $0.lowercased() == "open" ? "opened" : $0.lowercased() } }
        public var project: String? { values["project"]?["fullPath"]?.text }

        public func value(_ field: Field) -> Value { Value(values[field.key] ?? values[field.name], field.name) }
        public func value(_ name: String) -> Value { Value(values[name], name) }
    }

    /// A value by what it is, whatever the field is called.
    public enum Value: Sendable, Hashable {
        case none, text(String), word(String), people([User]), labels([Label]), day(String), moment(Date), yes(Bool), length(Int), done(Int, of: Int)

        init(_ json: JSON?, _ name: String) {
            switch json {
            case nil, .null: self = .none
            case let .bool(b): self = .yes(b)
            case let .int(n) where Self.lengths.contains(name): self = n > 0 ? .length(n) : .none
            case let .int(n): self = .text(String(n))
            case let .double(n): self = Self.lengths.contains(name) ? .length(Int(n)) : .text(n.formatted())
            case let .string(s) where s.isEmpty: self = .none
            case let .string(s):
                if s.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil { self = .day(s) } else if s.wholeMatch(of: /\d{4}-\d{2}-\d{2}T.*/) != nil, let d = Self.date(s) { self = .moment(d) } else if ["state", "status"].contains(name) { self = .word(s.lowercased()) } else { self = .text(s) }
            case let .list(all): self = Self.many(all)
            case let .map(m):
                if case let .list(all)? = m["nodes"] { self = Self.many(all) } else if m["username"] != nil { self = Self.many([.map(m)]) } else if case let .int(all)? = m["count"], case let .int(done)? = m["completedCount"] { self = all > 0 ? .done(done, of: all) : .none } else {
                    self = (m["title"] ?? m["name"] ?? m["body"])?.text.map(Value.text) ?? .none
                }
            }
        }

        private static let lengths: Set = ["duration", "timeEstimate", "totalTimeSpent", "queuedDuration"]
        private static func date(_ s: String) -> Date? { (try? Date(s, strategy: .iso8601)) ?? (try? Date(s, strategy: .iso8601.year().month().day().timeZone(separator: .colon).time(includingFractionalSeconds: true))) }

        private static func many(_ all: [JSON]) -> Value {
            let people = all.compactMap { p in p["username"]?.text.map { User(id: p["id"]?.text.map(Graph.number) ?? 0, username: $0, name: p["name"]?.text ?? $0, avatarUrl: p["avatarUrl"]?.text) } }
            if !people.isEmpty { return .people(people) }
            let labels = all.compactMap { l in l["title"]?.text.flatMap { t in l["color"]?.text.map { Label(name: t, color: $0) } } }
            if !labels.isEmpty { return .labels(labels) }
            let words = all.compactMap { $0.text ?? ($0["title"] ?? $0["name"])?.text }
            return words.isEmpty ? .none : .text(words.joined(separator: ", "))
        }
    }

    public var count: Int
    public var fields: [Field]
    public var items: [Item]
    public var next: String?

    public init(count: Int, fields: [Field], items: [Item], next: String? = nil) { self.count = count; self.fields = fields; self.items = items; self.next = next }

    private enum Keys: String, CodingKey { case data, fields }
    private struct Data: Codable { var count: Int?; var nodes: [Item]?; var pageInfo: Info? }
    private struct Info: Codable { var hasNextPage: Bool?; var endCursor: String? }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        let data = try c.decodeIfPresent(Data.self, forKey: .data)
        items = data?.nodes ?? []
        count = data?.count ?? items.count
        fields = try c.decodeIfPresent([Field].self, forKey: .fields) ?? []
        next = data?.pageInfo?.hasNextPage == true ? data?.pageInfo?.endCursor : nil
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(Data(count: count, nodes: items, pageInfo: Info(hasNextPage: next != nil, endCursor: next)), forKey: .data)
        try c.encode(fields, forKey: .fields)
    }
}
