import Foundation

/// GitLab's own live updates: GraphQL subscriptions over its websocket, the same its pages use. Nothing has to be set up
/// on the server and no server of ours is in between. Where it doesn't work (an old GitLab, a proxy without websockets)
/// screens ask again on a timer.
public actor Live {
    private let gitlab: GitLab
    private let session = URLSession(configuration: .ephemeral)
    private var socket: URLSessionWebSocketTask?
    private var reader: Task<Void, Never>?
    private var listeners: [String: AsyncStream<Void>.Continuation] = [:]
    private var tries = 0
    public private(set) var connected = false

    public init(_ gitlab: GitLab) { self.gitlab = gitlab }

    public enum Topic: Sendable, Hashable {
        case pipeline(Int), job(Int), mergeRequest(Int), issueNotes(Int)

        var query: String {
            switch self {
            case .pipeline: "subscription($id: CiPipelineID!){ ciPipelineStatusUpdated(pipelineId: $id){ __typename } }"
            case .job: "subscription($id: CiBuildID!){ ciJobStatusUpdated(jobId: $id){ __typename } }"
            case .mergeRequest: "subscription($id: IssuableID!){ mergeRequestMergeStatusUpdated(issuableId: $id){ __typename } }"
            case .issueNotes: "subscription($id: NoteableID){ workItemNoteCreated(noteableId: $id){ __typename } }"
            }
        }
        var id: String {
            switch self {
            case let .pipeline(n): "gid://gitlab/Ci::Pipeline/\(n)"
            case let .job(n): "gid://gitlab/Ci::Build/\(n)"
            case let .mergeRequest(n): "gid://gitlab/MergeRequest/\(n)"
            case let .issueNotes(n): "gid://gitlab/WorkItem/\(n)"
            }
        }
        var identifier: String {
            let map: JSON = .map(["channel": "GraphqlChannel", "query": .string(query), "variables": .map(["id": .string(id)]), "nonce": .string(id)])
            let e = JSONEncoder()
            e.outputFormatting = .sortedKeys
            return String(decoding: (try? e.encode(map)) ?? Data(), as: UTF8.self)
        }
    }

    /// Says "something has changed" and nothing more: the screen reads the thing itself, with the call it already has.
    /// Ends when nobody listens.
    public func changes(_ topic: Topic) -> AsyncStream<Void> {
        let key = topic.identifier
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { c in
            listeners[key]?.finish()
            listeners[key] = c
            c.onTermination = { [weak self] _ in Task { await self?.leave(key) } }
            Task { await self.join(key) }
        }
    }

    private func join(_ key: String) async {
        if socket == nil { await connect() } else if connected { say("subscribe", key) }
    }

    private func leave(_ key: String) {
        guard listeners.removeValue(forKey: key) != nil else { return }
        if connected { say("unsubscribe", key) }
        if listeners.isEmpty { close() }
    }

    private func close() {
        reader?.cancel()
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        reader = nil
        connected = false
    }

    private func connect() async {
        guard let header = try? await gitlab.header(), socket == nil else { return }
        var request = URLRequest(url: gitlab.instance.cable)
        request.setValue(header.value, forHTTPHeaderField: header.name)
        request.setValue(gitlab.instance.origin, forHTTPHeaderField: "Origin")
        request.setValue("actioncable-v1-json", forHTTPHeaderField: "Sec-WebSocket-Protocol")
        let ws = session.webSocketTask(with: request)
        socket = ws
        ws.resume()
        reader = Task { [weak self] in
            while !Task.isCancelled {
                guard let message = try? await ws.receive() else { break }
                if case let .string(text) = message { await self?.heard(text) }
            }
            await self?.lost(ws)
        }
    }

    private struct Message: Decodable { var type: String?; var identifier: String?; var message: Body?; struct Body: Decodable { var result: Ignored? }; struct Ignored: Decodable {} }

    private func heard(_ text: String) {
        guard let m = try? JSONDecoder().decode(Message.self, from: Data(text.utf8)) else { return }
        switch m.type {
        case "welcome":
            connected = true
            tries = 0
            listeners.keys.forEach { say("subscribe", $0) }
        case "ping", "confirm_subscription": break
        case "reject_subscription", "disconnect": break
        default: if m.message?.result != nil, let key = m.identifier { listeners[key]?.yield() }
        }
    }

    private func lost(_ ws: URLSessionWebSocketTask) async {
        guard socket === ws else { return }
        socket = nil
        connected = false
        guard !listeners.isEmpty, tries < 6 else { return }
        tries += 1
        try? await Task.sleep(for: .seconds(min(60, 1 << tries)))
        if socket == nil, !listeners.isEmpty { await connect() }
    }

    private func say(_ command: String, _ key: String) {
        guard let data = try? JSONEncoder().encode(["command": command, "identifier": key]) else { return }
        socket?.send(.string(String(decoding: data, as: UTF8.self))) { _ in }
    }
}
