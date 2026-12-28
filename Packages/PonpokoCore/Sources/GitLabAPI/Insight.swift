import Foundation

// Numbers of a while: how often pipelines pass, how long a merge request waits, how often something is deployed. Most of it
// every GitLab can count. What costs money there (DORA, lead time) or needs ClickHouse beside the database comes when the
// server has it, and isn't missed when it hasn't.

public struct Insight: Codable, Sendable, Hashable {
    /// GitLab without ClickHouse keeps the numbers of pipelines for these three and no others.
    public enum Period: String, Codable, Sendable, CaseIterable {
        case week, month, year
        public var days: Int { switch self { case .week: 7; case .month: 30; case .year: 365 } }
        var step: Calendar.Component { self == .year ? .month : .day }
    }
    /// Now, and in as long a while before.
    public struct Change: Codable, Sendable, Hashable {
        public var now: Double
        public var before: Double?
        public init(_ now: Double, _ before: Double? = nil) { self.now = now; self.before = before }
        /// 0.12: twelve per cent more than before. Nil when there was nothing before to compare with.
        public var growth: Double? { before.flatMap { $0 > 0 ? (now - $0) / $0 : nil } }
    }
    /// A day or a month of pipelines.
    public struct Bar: Codable, Sendable, Hashable, Identifiable {
        public var day: Date
        public var passed: Int
        public var failed: Int
        /// Cancelled and skipped; where the server only counts all and passed, those that failed too.
        public var other: Int
        public var id: Date { day }
        public var all: Int { passed + failed + other }
    }
    public struct Pipelines: Codable, Sendable, Hashable {
        public var bars: [Bar]
        /// Seconds a half of the pipelines stays within, and nearly all of them.
        public var usual: Double?
        public var slow: Double?
        /// False when the server doesn't tell those that failed from the cancelled ones.
        public var exact: Bool
        public var all: Int { bars.reduce(0) { $0 + $1.all } }
        public var passed: Int { bars.reduce(0) { $0 + $1.passed } }
        /// Of 0…1.
        public var rate: Double? { all > 0 ? Double(passed) / Double(all) : nil }
    }
    /// The four measures of the DORA research: a point for each day or month.
    public struct Dora: Codable, Sendable, Hashable, Identifiable {
        public enum Measure: String, Codable, Sendable, CaseIterable { case frequency, lead, restore, failures }
        public struct Point: Codable, Sendable, Hashable, Identifiable { public var day: Date; public var value: Double; public var id: Date { day } }
        public var measure: Measure
        /// Deployments a day, seconds, seconds, a part of one.
        public var value: Double
        public var points: [Point]
        public var id: Measure { measure }
    }
    /// How a job does over the while.
    public struct Step: Codable, Sendable, Hashable, Identifiable {
        public var name: String
        public var usual: Double?
        /// Of 0…1.
        public var failures: Double?
        public var id: String { name }
    }

    public var merged: Change
    /// Seconds from opening to merging, on average.
    public var waiting: Change?
    public var opened: Change
    public var closed: Change
    public var deployed: Change?
    /// Days from an issue to its end, and from the first work on it.
    public var lead: Change?
    public var cycle: Change?
    public var pipelines: Pipelines?
    public var dora: [Dora]
    public var steps: [Step]
}

/// Somebody's part in the code of a project, or in the life of a group.
public struct Contributor: Codable, Sendable, Hashable, Identifiable {
    public var name: String
    public var email: String?
    public var commits: Int
    public var id: String { name + (email ?? "") }
}

public extension Calls {
    static func contributors(_ id: ProjectID) -> Endpoint<[Contributor]> { Endpoint(.get, ["projects", id.raw, "repository", "contributors"], query: ["order_by": "commits", "sort": "desc"]) }
    static func languages(_ id: ProjectID) -> Endpoint<[String: Double]> { Endpoint(.get, ["projects", id.raw, "languages"]) }
}

public extension GitLab {
    @concurrent func insight(in space: Space, path: String, _ period: Insight.Period, now: Date = .now) async throws -> Insight {
        async let counts = counts(space, path, period, now)
        async let pipelines = pipelines(space, path, period, now)
        async let dora = try? dora(space, path, period, now)
        async let steps = try? steps(path, period, now)
        async let flow = try? flow(space, path, period, now)
        var insight = try await counts
        if let flow = await flow { (insight.deployed, insight.lead, insight.cycle) = flow }
        insight.pipelines = await pipelines
        insight.dora = await dora ?? []
        insight.steps = space.isGroup ? [] : await steps ?? []
        return insight
    }

    /// What every GitLab counts, now and before.
    private func counts(_ space: Space, _ path: String, _ period: Insight.Period, _ now: Date) async throws -> Insight {
        struct Count: Decodable, Sendable { var count: Int?; var totalTimeToMerge: Double? }
        struct S: Decodable, Sendable { var merged, mergedBefore, opened, openedBefore, closed, closedBefore: Count? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let (before, start) = Insight.spans(period, now)
        let below = space.isGroup ? ", includeSubgroups: true" : ""
        let a = try await graphQL("""
            query Insight($path: ID!, $before: Time!, $start: Time!, $now: Time!) { \(space.field)(fullPath: $path) { \
            merged: mergeRequests(mergedAfter: $start, mergedBefore: $now\(below)) { count totalTimeToMerge } mergedBefore: mergeRequests(mergedAfter: $before, mergedBefore: $start\(below)) { count totalTimeToMerge } \
            opened: issues(createdAfter: $start, createdBefore: $now\(below)) { count } openedBefore: issues(createdAfter: $before, createdBefore: $start\(below)) { count } \
            closed: issues(closedAfter: $start, closedBefore: $now\(below)) { count } closedBefore: issues(closedAfter: $before, closedBefore: $start\(below)) { count } } }
            """, ["path": .string(path), "before": .string(before.formatted(.iso8601)), "start": .string(start.formatted(.iso8601)), "now": .string(now.formatted(.iso8601))], as: Answer.self)
        guard let s = a.project ?? a.group else { throw Failure.notFound }
        func change(_ now: Count?, _ before: Count?) -> Insight.Change { .init(Double(now?.count ?? 0), Double(before?.count ?? 0)) }
        func each(_ c: Count?) -> Double? { c.flatMap { c in c.totalTimeToMerge.flatMap { t in (c.count ?? 0) > 0 ? t / Double(c.count!) : nil } } }
        return Insight(merged: change(s.merged, s.mergedBefore), waiting: each(s.merged).map { .init($0, each(s.mergedBefore)) }, opened: change(s.opened, s.openedBefore), closed: change(s.closed, s.closedBefore), pipelines: nil, dora: [], steps: [])
    }

    /// How work flows. The server looks at half a year at most, so a year is put together of parts, and what can't be added up is left out.
    private func flow(_ space: Space, _ path: String, _ period: Insight.Period, _ now: Date) async throws -> (deployed: Insight.Change?, lead: Insight.Change?, cycle: Insight.Change?) {
        struct Metric: Decodable, Sendable { var value: Double? }
        struct S: Decodable, Sendable { var flowMetrics: [String: Metric?]? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let (before, start) = Insight.spans(period, now)
        func parts(_ from: Date, _ to: Date) -> [(Date, Date)] {
            Array(stride(from: from.timeIntervalSince1970, to: to.timeIntervalSince1970, by: 170 * 86400)).map { (Date(timeIntervalSince1970: $0), Date(timeIntervalSince1970: min($0 + 170 * 86400, to.timeIntervalSince1970))) }
        }
        let whole = period != .year
        func ask(_ name: String, _ field: String, _ from: Date, _ to: Date) -> String { "\(name): \(field)(from: \"\(from.formatted(.iso8601))\", to: \"\(to.formatted(.iso8601))\") { value }" }
        let deployed = parts(start, now).enumerated().map { ask("now\($0)", "deploymentCount", $1.0, $1.1) } + parts(before, start).enumerated().map { ask("before\($0)", "deploymentCount", $1.0, $1.1) }
        let times = [ask("lead", "leadTime", start, now), ask("leadBefore", "leadTime", before, start), ask("cycle", "cycleTime", start, now), ask("cycleBefore", "cycleTime", before, start)]
        func find(_ fields: [String]) async throws -> Answer { try await graphQL("query FlowMetrics($path: ID!) { \(space.field)(fullPath: $path) { flowMetrics { \(fields.joined(separator: " ")) } } }", ["path": .string(path)], as: Answer.self) }
        let a: Answer
        // the free edition doesn't know the times even by name
        do { a = try await find(deployed + (whole ? times : [])) } catch Failure.invalid where whole { a = try await find(deployed) }
        guard let found = (a.project ?? a.group)?.flowMetrics?.compactMapValues({ $0?.value }) else { return (nil, nil, nil) }
        func sum(_ name: String) -> Double? { let all = found.filter { $0.key.hasPrefix(name) }; return all.isEmpty ? nil : all.values.reduce(0, +) }
        return (sum("now").map { .init($0, sum("before")) }, found["lead"].map { .init($0, found["leadBefore"]) }, found["cycle"].map { .init($0, found["cycleBefore"]) })
    }

    /// Two ways to ask: exactly, which takes a newer GitLab with ClickHouse, and as its own charts have always done.
    private func pipelines(_ space: Space, _ path: String, _ period: Insight.Period, _ now: Date) async -> Insight.Pipelines? {
        if let exact = try? await countedPipelines(space, path, period, now) { return exact }
        return space.isGroup ? nil : try? await chartedPipelines(path, period, now)
    }

    private func countedPipelines(_ space: Space, _ path: String, _ period: Insight.Period, _ now: Date) async throws -> Insight.Pipelines? {
        struct Big: Decodable, Sendable {
            var value: Int
            init(from d: any Decoder) throws { let c = try d.singleValueContainer(); value = try (try? c.decode(Int.self)) ?? Int(c.decode(String.self)) ?? 0 }
        }
        struct Times: Decodable, Sendable { var p50, p95: Double? }
        struct Part: Decodable, Sendable { var label: String?; var passed, failed, all: Big?; var durationStatistics: Times? }
        struct P: Decodable, Sendable { var aggregate: Part?; var timeSeries: [Part]? }
        struct S: Decodable, Sendable { var pipelineAnalytics: P? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        let calendar = Insight.calendar, days = Insight.days(period, now)
        let a = try await graphQL("""
            query PipelineCounts($path: ID!, $from: Time!, $to: Time!) { \(space.field)(fullPath: $path) { pipelineAnalytics(fromTime: $from, toTime: $to) { aggregate { durationStatistics { p50 p95 } } \
            timeSeries(period: \(period == .year ? "MONTH" : "DAY")) { label all: count passed: count(status: SUCCESS) failed: count(status: FAILED) } } } }
            """, ["path": .string(path), "from": .string(days[0].formatted(.iso8601)), "to": .string(now.formatted(.iso8601))], as: Answer.self)
        guard let p = (a.project ?? a.group)?.pipelineAnalytics, let series = p.timeSeries else { return nil }
        let found = Dictionary(series.compactMap { part in part.label.flatMap(Insight.day).map { (calendar.dateInterval(of: period.step, for: $0)!.start, part) } }) { $1 }
        // a server leaves out days when nothing ran
        let bars = days.map { day -> Insight.Bar in
            let part = found[day], passed = part?.passed?.value ?? 0, failed = part?.failed?.value ?? 0
            return .init(day: day, passed: passed, failed: failed, other: max(0, (part?.all?.value ?? 0) - passed - failed))
        }
        return .init(bars: bars, usual: p.aggregate?.durationStatistics?.p50, slow: p.aggregate?.durationStatistics?.p95, exact: true)
    }

    private func chartedPipelines(_ path: String, _ period: Insight.Period, _ now: Date) async throws -> Insight.Pipelines? {
        struct P: Decodable, Sendable { var totals, passed, times: [Int]? }
        struct S: Decodable, Sendable { var pipelineAnalytics: P? }
        struct Answer: Decodable, Sendable { var project: S? }
        let a = try await graphQL("""
            query PipelineCharts($path: ID!) { project(fullPath: $path) { pipelineAnalytics { totals: \(period.rawValue)PipelinesTotals passed: \(period.rawValue)PipelinesSuccessful times: pipelineTimesValues } } }
            """, ["path": .string(path)], as: Answer.self)
        guard let p = a.project?.pipelineAnalytics, let totals = p.totals else { return nil }
        // the last one is today or this month, whatever the server calls it in its own language
        let steps = Insight.calendar.dateInterval(of: period.step, for: now)!.start
        let bars = totals.indices.map { i -> Insight.Bar in
            let passed = p.passed.flatMap { $0.indices.contains(i) ? $0[i] : nil } ?? 0
            return .init(day: Insight.calendar.date(byAdding: period.step, value: i - totals.count + 1, to: steps)!, passed: passed, failed: 0, other: max(0, totals[i] - passed))
        }
        // minutes of the last thirty pipelines
        let times = (p.times ?? []).filter { $0 > 0 }.sorted().map { Double($0) * 60 }
        return .init(bars: bars, usual: times.isEmpty ? nil : times[times.count / 2], slow: times.isEmpty ? nil : times[min(times.count - 1, times.count * 95 / 100)], exact: false)
    }

    private func dora(_ space: Space, _ path: String, _ period: Insight.Period, _ now: Date) async throws -> [Insight.Dora] {
        struct M: Decodable, Sendable { var date: String?; var deploymentFrequency, leadTimeForChanges, timeToRestoreService, changeFailureRate: Double? }
        struct D: Decodable, Sendable { var whole: [M]?; var parts: [M]? }
        struct S: Decodable, Sendable { var dora: D? }
        struct Answer: Decodable, Sendable { var project: S?; var group: S? }
        func day(_ date: Date) -> JSON { .string(date.formatted(.iso8601.year().month().day())) }
        let fields = "date deploymentFrequency leadTimeForChanges timeToRestoreService changeFailureRate"
        let a = try await graphQL("""
            query Dora($path: ID!, $from: Date!, $to: Date!) { \(space.field)(fullPath: $path) { dora { whole: metrics(startDate: $from, endDate: $to, interval: ALL) { \(fields) } \
            parts: metrics(startDate: $from, endDate: $to, interval: \(period == .year ? "MONTHLY" : "DAILY")) { \(fields) } } } }
            """, ["path": .string(path), "from": day(Insight.days(period, now)[0]), "to": day(now)], as: Answer.self)
        guard let d = (a.project ?? a.group)?.dora, let whole = d.whole?.first else { return [] }
        func value(_ m: M, _ measure: Insight.Dora.Measure) -> Double? { switch measure { case .frequency: m.deploymentFrequency; case .lead: m.leadTimeForChanges; case .restore: m.timeToRestoreService; case .failures: m.changeFailureRate } }
        return Insight.Dora.Measure.allCases.compactMap { measure in
            value(whole, measure).map { all in
                Insight.Dora(measure: measure, value: all, points: (d.parts ?? []).compactMap { m in m.date.flatMap(Insight.day).flatMap { day in value(m, measure).map { .init(day: day, value: $0) } } }.sorted { $0.day < $1.day })
            }
        }
    }

    /// The jobs that take the longest.
    private func steps(_ path: String, _ period: Insight.Period, _ now: Date) async throws -> [Insight.Step] {
        struct Times: Decodable, Sendable { var p50: Double? }
        struct Numbers: Decodable, Sendable { var durationStatistics: Times?; var rate: Double? }
        struct J: Decodable, Sendable { var name: String?; var statistics: Numbers? }
        struct S: Decodable, Sendable { var jobAnalytics: Graph.Nodes<J>? }
        struct Answer: Decodable, Sendable { var project: S? }
        let a = try await graphQL("""
            query Steps($path: ID!, $from: Time!, $to: Time!) { project(fullPath: $path) { jobAnalytics(first: 8, sort: P50_DURATION_DESC, fromTime: $from, toTime: $to) { \
            nodes { name statistics { durationStatistics { p50 } rate(status: FAILED) } } } } }
            """, ["path": .string(path), "from": .string(Insight.days(period, now)[0].formatted(.iso8601)), "to": .string(now.formatted(.iso8601))], as: Answer.self)
        // the server says 12.5 for an eighth
        return a.project?.jobAnalytics?.nodes.compactMap { j in j.name.map { .init(name: $0, usual: j.statistics?.durationStatistics?.p50, failures: j.statistics?.rate.map { $0 / 100 }) } } ?? []
    }
}

extension Insight {
    /// Days begin at midnight in Greenwich: so does the server count them.
    static let calendar: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = .gmt; return c }()
    /// Where the while before begins, and where this one does.
    static func spans(_ period: Period, _ now: Date) -> (before: Date, start: Date) {
        let start = now.addingTimeInterval(-Double(period.days) * 86400)
        return (start.addingTimeInterval(-Double(period.days) * 86400), start)
    }
    static func day(_ text: String) -> Date? { try? Date(String(text.prefix(10)), strategy: .iso8601.year().month().day()) }
    /// The beginning of every day or month of a while, the last one being now.
    static func days(_ period: Period, _ now: Date) -> [Date] {
        let last = calendar.dateInterval(of: period.step, for: now)!.start, count = period == .year ? 12 : period.days
        return (0..<count).map { calendar.date(byAdding: period.step, value: $0 - count + 1, to: last)! }
    }
}
