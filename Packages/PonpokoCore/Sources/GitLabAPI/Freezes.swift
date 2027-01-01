import Foundation

// When a project isn't put to work, and who may put it there.

/// The minutes cron names, from any of them to the next and back. `Cron` is for what people set; this reads whatever is there.
public struct Ticks: Sendable, Hashable {
    private var minutes: [Int], hours: [Int], days: Set<Int>, months: Set<Int>, weekdays: Set<Int>
    private var anyDay: Bool, anyWeekday: Bool

    public init?(_ text: String) {
        let words = text.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        let moons = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"], names = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
        guard words.count == 5, let minutes = Self.numbers(words[0], 0...59), let hours = Self.numbers(words[1], 0...23), let days = Self.numbers(words[2], 1...31),
              let months = Self.numbers(words[3], 1...12, moons, from: 1), let weekdays = Self.numbers(words[4], 0...7, names) else { return nil }
        (self.minutes, self.hours, self.days, self.months) = (minutes.sorted(), hours.sorted(), days, months)
        self.weekdays = Set(weekdays.map { $0 % 7 })
        (anyDay, anyWeekday) = (words[2].hasPrefix("*"), words[4].hasPrefix("*"))
    }

    /// `*`, `5`, `1-5`, `*/15`, `mon,wed-fri`
    private static func numbers(_ text: String, _ range: ClosedRange<Int>, _ names: [String] = [], from first: Int = 0) -> Set<Int>? {
        func number(_ s: Substring) -> Int? { (names.firstIndex(of: String(s)).map { $0 + first } ?? Int(s)).flatMap { range.contains($0) ? $0 : nil } }
        var out: Set<Int> = []
        for part in text.split(separator: ",", omittingEmptySubsequences: false) {
            let halves = part.split(separator: "/", omittingEmptySubsequences: false)
            guard halves.count < 3, let step = halves.count == 2 ? Int(halves[1]) : 1, step > 0 else { return nil }
            let ends = halves[0].split(separator: "-", omittingEmptySubsequences: false)
            let span: ClosedRange<Int>
            if halves[0] == "*" { span = range } else if ends.count == 2, let a = number(ends[0]), let b = number(ends[1]), a <= b { span = a...b } else if ends.count == 1, let a = number(ends[0]) { span = halves.count == 2 ? a...range.upperBound : a...a } else { return nil }
            out.formUnion(stride(from: span.lowerBound, through: span.upperBound, by: step))
        }
        return out.isEmpty ? nil : out
    }

    /// The next one after this moment, or the last one up to it. Looks four years around, for the sake of the 29th of February.
    public func near(_ date: Date, back: Bool = false, in zone: TimeZone) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let today = calendar.startOfDay(for: date)
        for n in 0..<1462 {
            guard let day = calendar.date(byAdding: .day, value: back ? -n : n, to: today) else { return nil }
            let c = calendar.dateComponents([.year, .month, .day, .weekday], from: day)
            guard months.contains(c.month ?? 0) else { continue }
            let byDay = days.contains(c.day ?? 0), byWeekday = weekdays.contains((c.weekday ?? 1) - 1)
            // with both of them set cron takes either
            guard anyDay || anyWeekday ? byDay && byWeekday : byDay || byWeekday else { continue }
            let all = hours.lazy.flatMap { h in minutes.lazy.compactMap { m in calendar.date(from: DateComponents(year: c.year, month: c.month, day: c.day, hour: h, minute: m)) } }
            if let found = back ? all.last(where: { $0 <= date }) : all.first(where: { $0 > date }) { return found }
        }
        return nil
    }
}

/// A time in which a project isn't to be put to work: from one line of cron to another.
public struct Freeze: Codable, Sendable, Hashable, Identifiable {
    public var id: Int
    public var freezeStart: String
    public var freezeEnd: String
    public var cronTimezone: String?
    public init(id: Int, freezeStart: String, freezeEnd: String, cronTimezone: String? = nil) { self.id = id; self.freezeStart = freezeStart; self.freezeEnd = freezeEnd; self.cronTimezone = cronTimezone }

    public var zone: TimeZone { cronTimezone.flatMap { TimeZone(identifier: $0) ?? TimeZone(abbreviation: $0) } ?? .gmt }

    /// When it lets go, if it holds at this moment.
    public func end(at now: Date = .now) -> Date? {
        guard let start = Ticks(freezeStart), let end = Ticks(freezeEnd), let began = start.near(now, back: true, in: zone), let next = end.near(now, in: zone) else { return nil }
        if let ended = end.near(now, back: true, in: zone), ended >= began { return nil }
        return next
    }
    public func start(after now: Date = .now) -> Date? { Ticks(freezeStart)?.near(now, in: zone) }
}

public extension [Freeze] {
    /// When the last of those that hold now lets go.
    func end(at now: Date = .now) -> Date? { compactMap { $0.end(at: now) }.max() }
    func start(after now: Date = .now) -> Date? { compactMap { $0.start(after: now) }.min() }
}

/// An environment only some may deploy to; a paid tier's.
public struct ProtectedEnvironment: Codable, Sendable, Hashable, Identifiable {
    public struct Rule: Codable, Sendable, Hashable {
        public var id: Int?
        public var userId: Int?
        public var groupId: Int?
        public var accessLevel: Int?
        public var accessLevelDescription: String?
        public var requiredApprovals: Int?
        public var isNamed: Bool { userId != nil || groupId != nil }
    }
    public var name: String
    public var deployAccessLevels: [ProtectedBranch.Step]?
    public var approvalRules: [Rule]?
    public var id: String { name }
}

public extension Calls {
    static func freezes(_ id: ProjectID) -> Endpoint<[Freeze]> { Endpoint(.get, ["projects", id.raw, "freeze_periods"]) }
    static func freeze(_ id: ProjectID, _ freeze: Int?, from start: String, to end: String, zone: String) -> Endpoint<Freeze> {
        Endpoint(freeze == nil ? .post : .put, ["projects", id.raw, "freeze_periods"] + (freeze.map { [String($0)] } ?? []), body: ["freeze_start": .string(start), "freeze_end": .string(end), "cron_timezone": .string(zone)])
    }
    static func delete(_ id: ProjectID, freeze: Int) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "freeze_periods", String(freeze)]) }

    static func protectedEnvironments(_ id: ProjectID) -> Endpoint<[ProtectedEnvironment]> { Endpoint(.get, ["projects", id.raw, "protected_environments"]) }
    static func protectedEnvironment(_ id: ProjectID, _ name: String) -> Endpoint<ProtectedEnvironment> { Endpoint(.get, ["projects", id.raw, "protected_environments", name]) }
    /// Without `guarded` it is protected anew. Named people and groups stay as they are: only the step of rights is changed.
    static func protect(_ id: ProjectID, environment name: String, _ guarded: ProtectedEnvironment? = nil, deploy: Int, approve: Int, approvals: Int) -> Endpoint<ProtectedEnvironment> {
        func away(_ id: Int?) -> [JSON] { id.map { [["id": .int($0), "_destroy": true]] } ?? [] }
        let step = guarded?.deployAccessLevels?.first { !$0.isNamed }, rule = guarded?.approvalRules?.first { !$0.isNamed }
        var body: [String: JSON] = [:]
        if step?.accessLevel != deploy { body["deploy_access_levels"] = .list(away(step?.id) + [["access_level": .int(deploy)]]) }
        if approvals == 0 { if let rule { body["approval_rules"] = .list(away(rule.id)) } } else if rule?.accessLevel != approve || rule?.requiredApprovals != approvals {
            body["approval_rules"] = .list(away(rule?.id) + [["access_level": .int(approve), "required_approvals": .int(approvals)]])
        }
        if guarded != nil { return Endpoint(.put, ["projects", id.raw, "protected_environments", name], body: body) }
        body["name"] = .string(name)
        return Endpoint(.post, ["projects", id.raw, "protected_environments"], body: body)
    }
    static func unprotect(_ id: ProjectID, environment: String) -> Endpoint<Nothing> { Endpoint(.delete, ["projects", id.raw, "protected_environments", environment]) }
}
