import Foundation
import GitLabAPI
import Vault

/// The latest answers in the common folder, one file for each thing a widget can show. A widget asks the server itself;
/// what is here is shown when it can't, and is all it has of the demo.
public struct Glimpses: Sendable {
    public enum Part: Hashable, Sendable {
        case inbox, reviews, days, projects
        /// A branch's newest pipeline; without a project, the newest of all.
        case run(project: String?, ref: String?)
        case question(UUID)
        case filter(UUID)

        var name: String {
            switch self {
            case .inbox: "inbox"
            case .reviews: "reviews"
            case .days: "days"
            case .projects: "projects"
            case let .run(project, ref): "run-" + Data("\(project ?? "")\u{0}\(ref ?? "")".utf8).base64EncodedString().replacing("/", with: "_").suffix(120)
            case let .question(id): "question-" + id.uuidString
            case let .filter(id): "filter-" + id.uuidString
            }
        }
    }

    public struct Old<Value: Codable & Sendable>: Codable, Sendable { public var value: Value; public var at: Date }

    let folder: URL
    public init(in folder: URL) { self.folder = folder.appending(path: "Glimpses") }

    private func shelf<V>(_ part: Part, _ account: UUID) -> Shelf<Old<V>> { Shelf(part.name, in: folder.appending(path: account.uuidString)) }
    public func kept<V: Codable & Sendable>(_ part: Part, of account: UUID, as: V.Type = V.self) -> Old<V>? { shelf(part, account).read() }
    public func keep<V: Codable & Sendable>(_ value: V, _ part: Part, of account: UUID) { try? shelf(part, account).write(Old(value: value, at: .now)) }
    /// A person has left: nothing of theirs stays.
    public func forget(_ account: UUID) { try? FileManager.default.removeItem(at: folder.appending(path: account.uuidString)) }

    /// Asks the server and keeps the answer; without one, gives the last.
    public func fresh<V: Codable & Sendable>(_ part: Part, of account: UUID, _ ask: () async throws -> V) async -> (value: V?, at: Date?, failure: Failure?) {
        do {
            let new = try await ask()
            keep(new, part, of: account)
            return (new, .now, nil)
        } catch {
            let old: Old<V>? = kept(part, of: account)
            return (old?.value, old?.at, error as? Failure ?? .offline)
        }
    }
}

/// How many to-dos wait, and the first of them.
public struct Waiting: Codable, Sendable, Hashable {
    public var count: Int
    public var todos: [Todo]
    public init(count: Int, todos: [Todo]) { self.count = count; self.todos = todos }
}

/// A pipeline with where it belongs and how long such ones take.
public struct Run: Codable, Sendable, Hashable {
    public var project: String
    public var name: String
    public var avatar: String?
    public var flow: Flow
    public var typical: Double?
    public init(project: String, name: String, avatar: String? = nil, flow: Flow, typical: Double? = nil) { self.project = project; self.name = name; self.avatar = avatar; self.flow = flow; self.typical = typical }
    public var place: Place { .pipeline(ProjectID(path: project), flow.pipeline.id) }
}

public extension GitLab {
    @concurrent func waiting(_ size: Int = 20) async throws -> Waiting {
        let page = try await page(Calls.todos(), 1, size: size)
        return Waiting(count: page.total ?? page.items.count, todos: page.items)
    }

    /// The newest pipeline of a branch, of a project, or of everything the person works on.
    @concurrent func run(in project: String?, ref: String?) async throws -> Run? {
        guard let project else {
            guard let pulse = try await pulses(8).first else { return nil }
            return try await run(pulse.project, name: pulse.name, avatar: pulse.avatar, pulse.pipeline.id, ref: pulse.pipeline.ref)
        }
        async let about = get(Calls.project(ProjectID(path: project)))
        guard let newest = try await page(Calls.pipelines(ProjectID(path: project), ref: ref), 1, size: 1).items.first else { return nil }
        let p = try await about
        return try await run(p.pathWithNamespace, name: p.name, avatar: p.avatarUrl, newest.id, ref: newest.ref)
    }

    private func run(_ project: String, name: String, avatar: String?, _ id: Int, ref: String?) async throws -> Run {
        let flow = try await flow(project, pipeline: id)
        return Run(project: project, name: name, avatar: avatar, flow: flow, typical: flow.going ? try? await typical(project, ref: ref) : nil)
    }

    /// How long a pipeline of this branch takes, by the last ones that went through; by the whole project's when the branch has none.
    @concurrent func typical(_ project: String, ref: String?) async throws -> Double? {
        struct Answer: Decodable, Sendable { var project: P?; struct P: Decodable, Sendable { var own, all: Nodes? }; struct Nodes: Decodable, Sendable { var nodes: [N] }; struct N: Decodable, Sendable { var duration: Double? } }
        let list = "status: SUCCESS, first: 7) { nodes { duration } }"
        let a = try await graphQL("query Typical($path: ID!, $ref: String) { project(fullPath: $path) { own: pipelines(ref: $ref, \(list) all: pipelines(\(list) } }",
                                  ["path": .string(project), "ref": ref.map(JSON.string) ?? .null], as: Answer.self)
        func middle(_ list: Answer.Nodes?) -> Double? {
            let known = (list?.nodes ?? []).compactMap(\.duration).filter { $0 > 0 }.sorted()
            return known.isEmpty ? nil : known[known.count / 2]
        }
        return middle(a.project?.own) ?? middle(a.project?.all)
    }
}

// MARK: how far a pipeline is

public extension Flow {
    /// Jobs that will run by themselves.
    var counted: [Step] { stages.flatMap(\.jobs).filter { !["manual", "skipped"].contains($0.status) } }
    var finished: Int { counted.count { ["success", "failed", "canceled"].contains($0.status) } }
    /// The stage at work now.
    var current: Stage? { stages.first { ["running", "pending", "preparing", "waiting_for_resource"].contains($0.status) } ?? stages.first { $0.status == "created" } }

    /// 0…1. By the clock where it is known how long such pipelines take, by finished jobs otherwise; the last tenth is
    /// walked ever slower, so what takes longer than usual still moves and never claims to be done.
    func share(typical: Double?, now: Date = .now) -> Double {
        guard going else { return 1 }
        let jobs = Double(finished) / Double(max(1, counted.count))
        guard let start = pipeline.startedAt, let typical, typical > 0 else { return min(0.95, max(0.02, jobs)) }
        let time = max(0, now.timeIntervalSince(start)) / typical
        let slow = time < 0.9 ? time : 0.9 + 0.09 * (1 - exp((0.9 - time) * 2))
        return min(0.99, max(0.02, slow, jobs * 0.9))
    }

    /// When it should be ready.
    func due(typical: Double?, now: Date = .now) -> Date? {
        guard going, let start = pipeline.startedAt, let typical, typical > 0 else { return nil }
        let end = start.addingTimeInterval(typical)
        return end > now ? end : nil
    }
}
