import Foundation

/// How work goes from a thought to its users, step by step. A free GitLab knows one such way for every project.
public struct ValueStream: Codable, Sendable, Hashable, Identifiable {
    public struct Stage: Codable, Sendable, Hashable, Identifiable {
        public var id: String
        public var name: String
        /// What begins it and what ends it, in words of the server.
        public var from: String
        public var to: String
        /// Made by a person. The others are the same everywhere, and the app has words for them.
        public var custom: Bool
        /// Whether the server tells what went through it: of the free ones it only has numbers.
        public var tells: Bool { Graph.number(id) > 0 }
        /// issue, plan, code, test, review, staging; nil for one of somebody's own.
        public var known: String? { let word = name.lowercased(); return !custom && ["issue", "plan", "code", "test", "review", "staging"].contains(word) ? word : nil }
    }
    /// How a stage has been doing.
    public struct Pace: Codable, Sendable, Hashable, Identifiable {
        public var id: String
        /// Of what went through it. A server stops counting at a thousand, or ten if it is paid for.
        public var count: Int
        /// Seconds a half of them stayed within, now and in the while before.
        public var usual: Insight.Change?
    }
    /// An issue or a merge request that went through a stage.
    public struct Passed: Codable, Sendable, Hashable, Identifiable {
        public var title: String
        public var reference: String
        public var webUrl: String
        public var state: String
        public var merges: Bool
        public var seconds: Double
        public var left: Date?
        public var id: String { reference }
    }
    public var id: String
    public var name: String
    public var stages: [Stage]
    /// The free one has a word for a number, and the server stumbles over it when it is asked by that.
    var asked: String { Graph.number(id) > 0 ? "(id: \"\(id)\")" : "" }

    /// The server looks at half a year at most.
    public static func days(_ period: Insight.Period) -> Int { min(period.days, 180) }
    static func span(_ period: Insight.Period, _ now: Date, back: Int = 0) -> String {
        let length = Double(days(period)) * 86400, end = now.addingTimeInterval(-Double(back) * length), style = Date.ISO8601FormatStyle.iso8601.year().month().day()
        return "{start: \"\(end.addingTimeInterval(-length + 86400).formatted(style))\", end: \"\(end.formatted(style))\"}"
    }
}

public extension GitLab {
    @concurrent func valueStreams(in space: Space, path: String) async throws -> [ValueStream] {
        struct St: Decodable, Sendable { var id, name: String; var custom, hidden: Bool?; var startEventHtmlDescription, endEventHtmlDescription: String? }
        struct V: Decodable, Sendable { var id, name: String; var stages: [St]? }
        struct S: Decodable, Sendable { var valueStreams: Graph.Nodes<V>? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let a = try await graphQL("""
        query ValueStreams($path: ID!) { \(space.field)(fullPath: $path) { valueStreams(first: 20) { nodes { id name stages { id name custom hidden startEventHtmlDescription endEventHtmlDescription } } } } }
        """, ["path": .string(path)], as: Answer.self)
        return ((a.project ?? a.group)?.valueStreams?.nodes ?? []).map { v in
            ValueStream(id: v.id, name: v.name, stages: (v.stages ?? []).filter { $0.hidden != true }.map { .init(id: $0.id, name: $0.name, from: Self.words($0.startEventHtmlDescription), to: Self.words($0.endEventHtmlDescription), custom: $0.custom == true) })
        }.filter { !$0.stages.isEmpty }
    }

    /// Two questions side by side: a large project takes seconds to count each.
    @concurrent func pace(of stream: ValueStream, in space: Space, path: String, _ period: Insight.Period, now: Date = .now) async throws -> [ValueStream.Pace] {
        struct Number: Decodable, Sendable { var value: Double? }
        struct Metrics: Decodable, Sendable { var count, median: Number? }
        struct St: Decodable, Sendable { var id: String; var metrics: Metrics? }
        struct V: Decodable, Sendable { var stages: [St]? }
        struct S: Decodable, Sendable { var valueStreams: Graph.Nodes<V>? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        @Sendable func ask(_ back: Int) async throws -> [String: Metrics] {
            let a = try await graphQL("""
            query Pace($path: ID!) { \(space.field)(fullPath: $path) { valueStreams\(stream.asked) { nodes { stages { id metrics(timeframe: \(ValueStream.span(period, now, back: back))) { count { value } median { value } } } } } } }
            """, ["path": .string(path)], as: Answer.self)
            return Dictionary(((a.project ?? a.group)?.valueStreams?.nodes.first?.stages ?? []).compactMap { s in s.metrics.map { (s.id, $0) } }) { $1 }
        }
        async let before = try? ask(1)
        let found = try await ask(0), old = await before ?? [:]
        return stream.stages.compactMap { s in found[s.id].map { m in .init(id: s.id, count: Int(m.count?.value ?? 0), usual: m.median?.value.map { .init($0, old[s.id]?.median?.value) }) } }
    }

    /// What stayed in a stage the longest. A server older than 17.4 doesn't tell.
    @concurrent func passed(_ stage: ValueStream.Stage, of stream: ValueStream, in space: Space, path: String, _ period: Insight.Period, now: Date = .now, after: String? = nil) async throws -> Slice<ValueStream.Passed> {
        struct R: Decodable, Sendable { var __typename: String; var title, webUrl, reference, state: String? }
        struct I: Decodable, Sendable { var durationInMilliseconds: String?; var endEventTimestamp: Date?; var record: R? }
        struct Metrics: Decodable, Sendable { var items: Graph.Nodes<I?>? }
        struct St: Decodable, Sendable { var metrics: Metrics? }
        struct V: Decodable, Sendable { var stages: [St]? }
        struct S: Decodable, Sendable { var valueStreams: Graph.Nodes<V>? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let fields = "title webUrl reference(full: true) state"
        let a = try await graphQL("""
        query Passed($path: ID!, $stage: ID!, $after: String) { \(space.field)(fullPath: $path) { valueStreams\(stream.asked) { nodes { stages(id: $stage) { metrics(timeframe: \(ValueStream.span(period, now))) { \
        items(first: 20, after: $after, sort: DURATION_DESC) { nodes { durationInMilliseconds endEventTimestamp record { __typename ... on Issue { \(fields) } ... on MergeRequest { \(fields) } } } pageInfo { hasNextPage endCursor } } } } } } } }
        """, ["path": .string(path), "stage": .string(stage.id), "after": after.map(JSON.string) ?? .null], as: Answer.self)
        guard let list = (a.project ?? a.group)?.valueStreams?.nodes.first?.stages?.first?.metrics?.items else { throw Failure.notFound }
        return Slice(list.nodes.compactMap { i in
            guard let i, let r = i.record, let title = r.title, let web = r.webUrl else { return nil }
            return .init(title: title, reference: r.reference ?? web, webUrl: web, state: r.state ?? "opened", merges: r.__typename == "MergeRequest", seconds: (i.durationInMilliseconds.flatMap(Double.init) ?? 0) / 1000, left: i.endEventTimestamp)
        }, next: list.pageInfo.flatMap { $0.hasNextPage ? $0.endCursor : nil })
    }

    /// The server describes an event in HTML: a label in it is a dozen tags around two words.
    static func words(_ html: String?) -> String {
        guard let html else { return "" }
        let plain = html.replacing(/<[^>]*>/, with: " ").replacing("&amp;", with: "&").replacing("&lt;", with: "<").replacing("&gt;", with: ">").replacing("&quot;", with: "\"").replacing("&#39;", with: "'")
        return plain.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
