import Foundation

// GitLab's own assistant. It is a paid thing that an instance may also switch off, so the app asks whether this person has
// it and otherwise never names it. Its answer is written by the server in the background and fetched when it is ready.

public enum Duo {
    /// One line of a talk.
    public struct Message: Codable, Sendable, Hashable, Identifiable {
        public var id: String
        public var text: String
        public var mine: Bool
        public var at: Date
        /// What went wrong, in GitLab's own words.
        public var trouble: String?
        public init(id: String = UUID().uuidString, text: String, mine: Bool, at: Date = .now, trouble: String? = nil) { self.id = id; self.text = text; self.mine = mine; self.at = at; self.trouble = trouble }
    }

    /// A talk kept by the server.
    public struct Talk: Codable, Sendable, Hashable, Identifiable {
        /// `gid://gitlab/Ai::Conversation::Thread/7`
        public var id: String
        public var title: String?
        public var lastUpdatedAt: Date?
    }

    /// What a question is about.
    public enum Subject: Codable, Sendable, Hashable {
        case issue(Int), mergeRequest(Int), job(Int), vulnerability(Int)
        /// By the number of the whole instance, not the project's.
        public var id: String {
            switch self {
            case let .issue(n): "gid://gitlab/Issue/\(n)"
            case let .mergeRequest(n): "gid://gitlab/MergeRequest/\(n)"
            case let .job(n): "gid://gitlab/Ci::Build/\(n)"
            case let .vulnerability(n): "gid://gitlab/Vulnerability/\(n)"
            }
        }
    }

    /// Where to look for the answer.
    public struct Asked: Codable, Sendable, Hashable { public var request: String; public var talk: String? }
}

public extension GitLab {
    /// What this person has here besides the usual: the right to run the instance, and its assistant. A server that doesn't
    /// know one of the words refuses the whole question, so then they are asked about one by one.
    @concurrent func powers() async -> (admin: Bool, duo: Bool) {
        do {
            let me = try await power("admin duoChatAvailable")
            return (me?.admin ?? false, me?.duoChatAvailable ?? false)
        } catch Failure.invalid {
            let admin = try? await power("admin"), duo = try? await power("duoChatAvailable")
            return (admin?.admin ?? false, duo?.duoChatAvailable ?? false)
        } catch { return (false, false) }
    }
    private func power(_ fields: String) async throws -> Graph.Power? { try await graphQL("query Powers { currentUser { \(fields) } }", as: Graph.Powered.self).currentUser }

    /// `talk` continues one that is there; `threads` when the server keeps them apart, which it does since 17.10.
    @concurrent func ask(duo words: String, about subject: Duo.Subject? = nil, in talk: String? = nil, threads: Bool) async throws -> Duo.Asked {
        struct Done: Decodable, Sendable { var requestId, threadId: String?; var errors: [String]? }
        struct Answer: Decodable, Sendable { var done: Done? }
        var chat: [String: JSON] = ["content": .string(words)]
        if let subject { chat["resourceId"] = .string(subject.id) }
        var input: [String: JSON] = ["chat": .map(chat)]
        if threads { input["conversationType"] = "DUO_CHAT" }
        if threads, let talk { input["threadId"] = .string(talk) }
        let a = try await graphQL("mutation AskDuo($input: AiActionInput!) { done: aiAction(input: $input) { requestId \(threads ? "threadId " : "")errors } }", ["input": .map(input)], as: Answer.self)
        if let first = a.done?.errors?.first { throw Failure.invalid(message: first) }
        guard let request = a.done?.requestId else { throw Failure.forbidden(message: nil, scope: false) }
        return Duo.Asked(request: request, talk: a.done?.threadId ?? talk)
    }

    /// Nil while it is still thinking.
    @concurrent func answer(duo asked: Duo.Asked) async throws -> Duo.Message? {
        let a = try await graphQL("query DuoAnswer($ids: [ID!]) { aiMessages(requestIds: $ids, roles: [ASSISTANT]) { nodes { \(Graph.Said.fields) } } }", ["ids": [.string(asked.request)]], as: Graph.Heard.self)
        return a.aiMessages?.nodes.last?.message
    }

    @concurrent func talks() async throws -> [Duo.Talk] {
        struct Answer: Decodable, Sendable { var aiConversationThreads: Graph.Nodes<Duo.Talk>? }
        return try await graphQL("query DuoTalks { aiConversationThreads(conversationType: DUO_CHAT) { nodes { id title lastUpdatedAt } } }", as: Answer.self).aiConversationThreads?.nodes ?? []
    }

    @concurrent func messages(talk: String) async throws -> [Duo.Message] {
        try await graphQL("query DuoMessages($talk: AiConversationThreadID) { aiMessages(threadId: $talk) { nodes { \(Graph.Said.fields) } } }", ["talk": .string(talk)], as: Graph.Heard.self).aiMessages?.nodes.compactMap(\.message) ?? []
    }

    @concurrent func forget(talk: String) async throws { try await tell("ForgetTalk", "deleteConversationThread", "DeleteConversationThreadInput", ["threadId": .string(talk)]) }
}

extension Graph {
    struct Powered: Decodable, Sendable { var currentUser: Power? }
    struct Power: Decodable, Sendable { var admin, duoChatAvailable: Bool? }
    struct Heard: Decodable, Sendable { var aiMessages: Nodes<Said>? }
    struct Said: Decodable, Sendable {
        static let fields = "id requestId content role timestamp errors"
        var id, requestId, content, role: String?
        var timestamp: Date?
        var errors: [String]?

        /// The server also keeps its own service lines, and lines with nothing in them yet.
        var message: Duo.Message? {
            guard let role = role?.uppercased(), role == "USER" || role == "ASSISTANT" else { return nil }
            let trouble = errors?.first
            guard trouble != nil || content?.isEmpty == false else { return nil }
            return Duo.Message(id: id ?? "\(requestId ?? "") \(role)", text: content ?? "", mine: role == "USER", at: timestamp ?? .now, trouble: trouble)
        }
    }
}
