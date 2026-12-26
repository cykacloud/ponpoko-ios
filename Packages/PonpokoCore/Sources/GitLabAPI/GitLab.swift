import Foundation

/// A client of one account on one instance.
public final class GitLab: Sendable {
    public let instance: Instance
    public let transport: any Transport
    private let keeper: Keeper

    /// `saved` is called when an OAuth pair was exchanged for a new one: the old one no longer works, so it has to be
    /// stored before anything else happens.
    public init(_ instance: Instance, credential: Credential?, transport: any Transport = Wire(), saved: @escaping @Sendable (Credential) async -> Void = { _ in }) {
        self.instance = instance
        self.transport = transport
        keeper = Keeper(credential: credential, instance: instance, transport: transport, saved: saved)
    }

    // MARK: asking

    @concurrent public func get<A: Decodable & Sendable>(_ endpoint: Endpoint<A>) async throws -> A {
        try Self.read(A.self, from: await data(endpoint).0)
    }

    /// The bytes as they came, for whoever keeps them.
    @concurrent public func data<A>(_ endpoint: Endpoint<A>) async throws -> (Data, HTTPURLResponse) {
        try await send { try self.request(endpoint) }
    }

    @concurrent public func page<A: Decodable & Sendable>(_ endpoint: Endpoint<[A]>, _ number: Int = 1, size: Int = 30) async throws -> Page<A> {
        let (data, response) = try await data(endpoint.with(["page": String(number), "per_page": String(size)]))
        return Page(items: try Self.read([A].self, from: data), next: Self.next(response), total: response.value(forHTTPHeaderField: "x-total").flatMap(Int.init))
    }

    static func next(_ response: HTTPURLResponse) -> Int? { response.value(forHTTPHeaderField: "x-next-page").flatMap(Int.init) }

    /// Every page, up to `most` items.
    @concurrent public func all<A: Decodable & Sendable>(_ endpoint: Endpoint<[A]>, most: Int = 1000) async throws -> [A] {
        var items: [A] = []
        var number: Int? = 1
        while let n = number, items.count < most {
            let page = try await page(endpoint, n, size: 100)
            items += page.items
            number = page.next
        }
        return items
    }

    @discardableResult
    @concurrent public func run(_ endpoint: Endpoint<Nothing>) async throws -> HTTPURLResponse { try await data(endpoint).1 }

    /// Text as it is: a file, a job's log. `from` continues a log where the last reading ended.
    @concurrent public func text(_ endpoint: Endpoint<String>, from offset: Int = 0) async throws -> (String, HTTPURLResponse) {
        let (data, response) = try await send {
            var r = try self.request(endpoint)
            r.setValue("*/*", forHTTPHeaderField: "Accept")
            if offset > 0 { r.setValue("bytes=\(offset)-", forHTTPHeaderField: "Range") }
            return r
        }
        return (String(decoding: data, as: UTF8.self), response)
    }

    @concurrent public func file(_ endpoint: Endpoint<Data>) async throws -> URL {
        let request = try await keeper.signed(try request(endpoint))
        let (file, response) = try await Self.wrapped { try await self.transport.download(request) }
        guard (200..<300).contains(response.statusCode) else {
            let body = (try? Data(contentsOf: file)) ?? Data()
            try? FileManager.default.removeItem(at: file)
            throw Failure.reading(response.statusCode, body, response)
        }
        return file
    }

    /// A picture or an upload by its full address. Signed only when it lives on this instance.
    @concurrent public func bytes(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        if url.host() == instance.url.host(), url.port == instance.url.port, url.scheme == instance.url.scheme { request = try await keeper.signed(request) }
        let (data, response) = try await Self.wrapped { [request] in try await self.transport.send(request) }
        guard (200..<300).contains(response.statusCode) else { throw Failure.reading(response.statusCode, data, response) }
        return data
    }

    @concurrent public func graphQL<A: Decodable & Sendable>(_ query: String, _ variables: [String: JSON] = [:], as type: A.Type = A.self) async throws -> A {
        let body = try JSONEncoder().encode(JSON.map(["query": .string(query), "variables": .map(variables)]))
        let (data, _) = try await send {
            var r = URLRequest(url: self.instance.url.appending(path: "api/graphql"))
            r.httpMethod = "POST"
            r.httpBody = body
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            return r
        }
        let answer = try Self.read(GraphAnswer<A>.self, from: data)
        if let first = answer.errors?.first { throw Failure.invalid(message: first.message) }
        guard let found = answer.data else { throw Failure.unreadable("no data") }
        return found
    }

    /// Signed headers for the live channel.
    func header() async throws -> (name: String, value: String)? { try await keeper.fresh()?.header }

    // MARK: inside

    func request<A>(_ endpoint: Endpoint<A>) throws -> URLRequest {
        var parts = URLComponents(url: instance.url, resolvingAgainstBaseURL: false)!
        parts.percentEncodedPath += "/api/v4/" + endpoint.path
        if !endpoint.query.isEmpty {
            parts.queryItems = endpoint.query
            // URLComponents leaves a plus as it is, and a server reads it as a space
            parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        guard let url = parts.url else { throw Failure.invalid(message: endpoint.path) }
        var r = URLRequest(url: url)
        r.httpMethod = endpoint.method.rawValue
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body = endpoint.body {
            r.httpBody = try JSONEncoder().encode(body)
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return r
    }

    private func send(_ make: @Sendable () throws -> URLRequest) async throws -> (Data, HTTPURLResponse) {
        let plain = try make()
        var signed = try await keeper.signed(plain)
        var (data, response) = try await Self.wrapped { [signed] in try await self.transport.send(signed) }
        if response.statusCode == 401, try await keeper.renew(after: signed) {
            signed = try await keeper.signed(plain)
            (data, response) = try await Self.wrapped { [signed] in try await self.transport.send(signed) }
        }
        // a short wait is taken here and not shown; a write is never repeated
        if plain.httpMethod == "GET", response.statusCode == 429, let until = Failure.retryDate(response), until.timeIntervalSinceNow < 4 {
            try await Task.sleep(for: .seconds(max(0.5, until.timeIntervalSinceNow)))
            (data, response) = try await Self.wrapped { [signed] in try await self.transport.send(signed) }
        }
        guard (200..<300).contains(response.statusCode) else { throw Failure.reading(response.statusCode, data, response) }
        return (data, response)
    }

    static func wrapped<T>(_ work: () async throws -> T) async throws -> T {
        do { return try await work() } catch let e as URLError {
            if e.code == .cancelled { throw CancellationError() }
            throw Failure.offline
        }
    }

    public static func read<A: Decodable>(_ type: A.Type, from data: Data) throws -> A {
        if A.self == Nothing.self { return Nothing() as! A }
        do { return try decoder.decode(type, from: data) } catch {
            // a sign-in page, a proxy's page: HTML where JSON should be
            if data.first(where: { $0 > 32 }) == UInt8(ascii: "<") { throw Failure.notGitLab }
            throw Failure.unreadable(String(describing: error).prefix(300).description)
        }
    }

    public static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = try? Date(text, strategy: .iso8601.year().month().day().timeZone(separator: .colon).time(includingFractionalSeconds: true)) { return date }
            if let date = try? Date(text, strategy: .iso8601) { return date }
            if let date = try? Date(text, strategy: .iso8601.year().month().day()) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "not a date"))
        }
        return d
    }()
}

private struct GraphAnswer<D: Decodable>: Decodable {
    var data: D?
    var errors: [Problem]?
    struct Problem: Decodable { var message: String }
}

/// Holds the credential and renews it, once however many requests find it expired.
actor Keeper {
    private var credential: Credential?
    private let instance: Instance
    private let transport: any Transport
    private let saved: @Sendable (Credential) async -> Void
    private var renewing: Task<Void, any Error>?

    init(credential: Credential?, instance: Instance, transport: any Transport, saved: @escaping @Sendable (Credential) async -> Void) {
        self.credential = credential
        self.instance = instance
        self.transport = transport
        self.saved = saved
    }

    func fresh() async throws -> Credential? {
        if case let .oauth(o) = credential, o.expires.timeIntervalSinceNow < 60 { try await exchange() }
        return credential
    }

    func signed(_ request: URLRequest) async throws -> URLRequest {
        guard let header = try await fresh()?.header else { return request }
        var r = request
        r.setValue(header.value, forHTTPHeaderField: header.name)
        return r
    }

    /// True when it makes sense to ask again: somebody has renewed the token since `request` was signed, or this did.
    func renew(after request: URLRequest) async throws -> Bool {
        guard case let .oauth(o) = credential else { return false }
        if request.value(forHTTPHeaderField: "Authorization") != "Bearer \(o.access)" { return true }
        try await exchange()
        return true
    }

    private func exchange() async throws {
        if let renewing { return try await renewing.value }
        guard case let .oauth(old) = credential else { return }
        let task = Task { [instance, transport] in
            // no second attempt: GitLab takes a refresh token once, and a repeated one signs the person out everywhere
            let new = try await OAuth.refresh(old, at: instance, through: transport)
            self.keep(.oauth(new))
            await self.saved(.oauth(new))
        }
        renewing = task
        defer { renewing = nil }
        try await task.value
    }

    private func keep(_ new: Credential) { credential = new }
}
