import Foundation

/// One REST call and the shape of its answer.
public struct Endpoint<Answer: Sendable>: Sendable {
    public enum Method: String, Sendable { case get = "GET", post = "POST", put = "PUT", delete = "DELETE", patch = "PATCH" }

    public var method: Method
    /// After `/api/v4/`, already escaped.
    public var path: String
    public var query: [URLQueryItem]
    public var body: [String: JSON]?

    public init(_ method: Method = .get, _ path: [String], query: KeyValuePairs<String, String?> = [:], body: [String: JSON]? = nil) {
        self.method = method
        self.path = path.map(Self.escape).joined(separator: "/")
        self.query = query.compactMap { k, v in v.map { URLQueryItem(name: k, value: $0) } }
        self.body = body
    }

    /// One segment of a path. A project's path and a file's name travel in one segment, slashes and dots included.
    static func escape(_ segment: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-_~")
        // digits and words of the API itself have nothing to escape; a dot is escaped too, or Rails takes it for a format
        return segment.addingPercentEncoding(withAllowedCharacters: allowed.intersection(CharacterSet(charactersIn: "\u{0}"..."\u{7f}"))) ?? segment
    }

    public func with(_ extra: KeyValuePairs<String, String?>) -> Endpoint {
        var copy = self
        copy.query += extra.compactMap { k, v in v.map { URLQueryItem(name: k, value: $0) } }
        return copy
    }

    /// What the answer is kept under on the device.
    public var key: String {
        path + (query.isEmpty ? "" : "?" + query.map { "\($0.name)=\($0.value ?? "")" }.sorted().joined(separator: "&"))
    }
}

/// A value of a request's body, or of an answer whose shape nobody knows beforehand.
public enum JSON: Sendable, Hashable, Codable, ExpressibleByStringLiteral, ExpressibleByBooleanLiteral, ExpressibleByIntegerLiteral, ExpressibleByDictionaryLiteral, ExpressibleByArrayLiteral {
    case string(String), int(Int), double(Double), bool(Bool), list([JSON]), map([String: JSON]), null

    public init(stringLiteral value: String) { self = .string(value) }
    public init(booleanLiteral value: Bool) { self = .bool(value) }
    public init(integerLiteral value: Int) { self = .int(value) }
    public init(arrayLiteral elements: JSON...) { self = .list(elements) }
    public init(dictionaryLiteral elements: (String, JSON)...) { self = .map(Dictionary(elements) { $1 }) }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case let .string(v): try c.encode(v)
        case let .int(v): try c.encode(v)
        case let .double(v): try c.encode(v)
        case let .bool(v): try c.encode(v)
        case let .list(v): try c.encode(v)
        case let .map(v): try c.encode(v)
        case .null: try c.encodeNil()
        }
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null } else if let v = try? c.decode(String.self) { self = .string(v) } else if let v = try? c.decode(Bool.self) { self = .bool(v) } else if let v = try? c.decode(Int.self) { self = .int(v) } else if let v = try? c.decode(Double.self) { self = .double(v) } else if let v = try? c.decode([JSON].self) { self = .list(v) } else { self = .map(try c.decode([String: JSON].self)) }
    }

    public subscript(_ key: String) -> JSON? { if case let .map(m) = self, let v = m[key], v != .null { v } else { nil } }
    public var text: String? {
        switch self { case let .string(v): v; case let .int(v): String(v); case let .double(v): v.formatted(); default: nil }
    }
}

/// An answer nobody reads.
public struct Nothing: Decodable, Sendable { public init() {} }

/// Part of a list, and where the next part is.
public struct Page<Item: Sendable>: Sendable {
    public var items: [Item]
    public var next: Int?
    public var total: Int?

    public init(items: [Item], next: Int? = nil, total: Int? = nil) {
        self.items = items
        self.next = next
        self.total = total
    }
}
