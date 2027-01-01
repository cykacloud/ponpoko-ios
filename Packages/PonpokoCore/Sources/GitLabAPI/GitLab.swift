import Foundation

/// A client of one account on one instance.
public final class GitLab: Sendable {
    public let instance: Instance
    public let transport: any Transport
    private let keeper: Keeper

    /// `kept` is where the credential is stored: an OAuth pair exchanged for a new one no longer works, so the new one goes
    /// there before anything else happens, and one that a widget has already exchanged is taken from there.
    public init(_ instance: Instance, credential: Credential?, transport: any Transport = Wire(), kept: Kept? = nil) {
        self.instance = instance
        self.transport = transport
        keeper = Keeper(credential: credential, instance: instance, transport: transport, kept: kept)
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
    @concurrent public func all<A: Decodable & Sendable>(_ endpoint: Endpoint<[A]>, by size: Int = 100, most: Int = 1000) async throws -> [A] {
        var items: [A] = []
        var number: Int? = 1
        while let n = number, items.count < most {
            let page = try await page(endpoint, n, size: size)
            items += page.items
            number = page.next
        }
        return items
    }

    /// What a merge request changes. A server of the seventeens breaks when it is asked for more than thirty files at once.
    @concurrent public func changes(_ project: ProjectID, _ iid: Int) async throws -> [DiffFile] {
        do { return try await all(Calls.diffs(project, iid)) } catch Failure.server { return try await all(Calls.diffs(project, iid), by: 30) }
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

    /// How many bytes stand behind an address, without fetching them. Nil when the server doesn't say.
    @concurrent public func weight(_ url: URL) async -> Int? {
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        if url.host() == instance.url.host(), url.port == instance.url.port, url.scheme == instance.url.scheme { guard let signed = try? await keeper.signed(request) else { return nil }; request = signed }
        guard let (_, response) = try? await transport.send(request), response.statusCode == 200 else { return nil }
        return (response.value(forHTTPHeaderField: "X-Gitlab-Size") ?? response.value(forHTTPHeaderField: "Content-Length")).flatMap(Int.init)
    }

    /// Puts a file into a project's uploads. What comes back goes into a text as it is: a picture or a link.
    @concurrent public func upload(_ file: Data, name: String, type: String, to project: ProjectID) async throws -> Upload {
        try await form([:], file: file, field: "file", name: name, type: type) { try self.request(Endpoint<Upload>(.post, ["projects", project.raw, "uploads"])) }
    }

    /// Sends a file as a page's form does. The other fields go before it, in the order of their names backwards: GraphQL wants
    /// its `operations` before its `map`.
    func form<A: Decodable & Sendable>(_ fields: [String: String], file: Data, field: String, name: String, type: String, method: String = "POST", to make: @Sendable () throws -> URLRequest) async throws -> A {
        let mark = "ponpoko-" + UUID().uuidString
        let safe = name.replacing(/[\r\n"\\]/, with: "_")
        var body = Data()
        for (key, value) in fields.sorted(by: { $0.key > $1.key }) { body.append(Data("--\(mark)\r\nContent-Disposition: form-data; name=\"\(key)\"\r\n\r\n\(value)\r\n".utf8)) }
        body.append(Data("--\(mark)\r\nContent-Disposition: form-data; name=\"\(field)\"; filename=\"\(safe)\"\r\nContent-Type: \(type)\r\n\r\n".utf8))
        body.append(file)
        body.append(Data("\r\n--\(mark)--\r\n".utf8))
        let (data, _) = try await send { [body] in
            var r = try make()
            r.httpMethod = method
            r.httpBody = body
            r.timeoutInterval = 180
            r.setValue("multipart/form-data; boundary=\(mark)", forHTTPHeaderField: "Content-Type")
            return r
        }
        return try Self.read(A.self, from: data)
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

    func signed(_ request: URLRequest) async throws -> URLRequest { try await keeper.signed(request) }

    /// Signed headers for the live channel, which can't tell a stale token from a lost connection: the kept one is read again.
    func header() async throws -> (name: String, value: String)? {
        await keeper.reread()
        return try await keeper.fresh()?.header
    }

    /// A key for the watch: fresh, and without what renews it.
    public func lent() async throws -> Credential? {
        await keeper.reread()
        return try await keeper.fresh()?.lent
    }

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
        // what is asked for is so already: a to-do that is there, a page that is followed
        let already = response.statusCode == 304 && plain.httpMethod != "GET"
        guard already || (200..<300).contains(response.statusCode) else { throw Failure.reading(response.statusCode, data, response) }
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

struct GraphAnswer<D: Decodable & Sendable>: Decodable, Sendable {
    var data: D?
    var errors: [Problem]?
    struct Problem: Decodable, Sendable { var message: String }
}

/// The place a credential is stored in, as the client needs it. The app, its widgets and its other parts are separate
/// processes with one place between them.
public struct Kept: Sendable {
    public var read: @Sendable () async -> Credential?
    public var write: @Sendable (Credential) async -> Void
    /// Runs the work while nobody else, in this process or another, runs theirs.
    public var alone: @Sendable (@escaping @Sendable () async throws -> Void) async throws -> Void

    public init(read: @escaping @Sendable () async -> Credential?, write: @escaping @Sendable (Credential) async -> Void, alone: @escaping @Sendable (@escaping @Sendable () async throws -> Void) async throws -> Void = { try await $0() }) {
        self.read = read
        self.write = write
        self.alone = alone
    }
}

/// Holds the credential and renews it, once however many requests find it expired.
actor Keeper {
    private var credential: Credential?
    private let instance: Instance
    private let transport: any Transport
    private let kept: Kept?
    private var renewing: Task<Void, any Error>?

    init(credential: Credential?, instance: Instance, transport: any Transport, kept: Kept?) {
        self.credential = credential
        self.instance = instance
        self.transport = transport
        self.kept = kept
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

    /// Takes what is stored now, when another process has changed it.
    func reread() async {
        guard renewing == nil, case .oauth = credential, let found = await kept?.read() else { return }
        credential = found
    }

    private func exchange() async throws {
        if let renewing { return try await renewing.value }
        guard case let .oauth(old) = credential else { return }
        let task = Task { [instance, transport, kept] in
            let work: @Sendable () async throws -> Void = {
                var last = old
                // a widget, or the app itself, was here first
                if case let .oauth(found)? = await kept?.read(), found != old {
                    if found.expires.timeIntervalSinceNow > 60 { return await self.hold(.oauth(found)) }
                    last = found
                }
                // a borrowed key is renewed by whoever lent it
                guard !last.refresh.isEmpty else { throw Failure.signedOut }
                // no second attempt: GitLab takes a refresh token once, and a repeated one signs the person out everywhere
                let new = try await OAuth.refresh(last, at: instance, through: transport)
                await kept?.write(.oauth(new))
                await self.hold(.oauth(new))
            }
            if let kept { try await kept.alone(work) } else { try await work() }
        }
        renewing = task
        defer { renewing = nil }
        try await task.value
    }

    private func hold(_ new: Credential) { credential = new }
}
