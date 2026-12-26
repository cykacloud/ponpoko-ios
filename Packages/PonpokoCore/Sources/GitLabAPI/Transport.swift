import Foundation

/// The one door to the network. The real one is `Wire`; the demo and the tests answer from made-up data.
public protocol Transport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
    func download(_ request: URLRequest) async throws -> (URL, HTTPURLResponse)
}

/// URLSession without cookies and without a cache of its own: what is kept on the device is decided by `Vault`.
public final class Wire: NSObject, Transport, URLSessionTaskDelegate {
    private let session: URLSession

    override public init() {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCache = nil
        config.timeoutIntervalForRequest = 30
        config.waitsForConnectivity = false
        config.httpAdditionalHeaders = ["User-Agent": Self.agent]
        session = URLSession(configuration: config)
    }

    static let agent: String = {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        return "Ponpoko/\(version)"
    }()

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request, delegate: self)
        guard let http = response as? HTTPURLResponse else { throw Failure.notGitLab }
        return (data, http)
    }

    public func download(_ request: URLRequest) async throws -> (URL, HTTPURLResponse) {
        let (file, response) = try await session.download(for: request, delegate: self)
        guard let http = response as? HTTPURLResponse else { throw Failure.notGitLab }
        // the system removes its file when this returns
        let kept = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.moveItem(at: file, to: kept)
        return (kept, http)
    }

    // with a completion handler: the async form of this method crashes the compiler (Swift 6.4.2)
    public func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                           newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(task.originalRequest?.url.flatMap { Self.redirected(request, from: $0) })
    }

    /// Artifacts and avatars are redirected to object storage. The token stays with the host it was made for.
    static func redirected(_ request: URLRequest, from: URL) -> URLRequest? {
        guard let to = request.url else { return nil }
        // never from https to http
        if from.scheme == "https", to.scheme != "https" { return nil }
        guard from.host() != to.host() || from.port != to.port else { return request }
        var clean = request
        clean.setValue(nil, forHTTPHeaderField: "PRIVATE-TOKEN")
        clean.setValue(nil, forHTTPHeaderField: "Authorization")
        return clean
    }
}
