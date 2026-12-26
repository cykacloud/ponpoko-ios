import Foundation
import GitLabAPI

/// How much a person did on each day. The calendar on GitLab's own pages counts only public projects for an app, so this
/// counts events instead, and what is counted once stays.
public struct Days: Codable, Sendable, Hashable {
    /// `2026-12-26`, by the server's clock.
    public var counts: [String: Int]
    /// Days before this one were over when they were counted.
    public var until: String?

    public init(counts: [String: Int] = [:], until: String? = nil) { self.counts = counts; self.until = until }

    static let calendar: Calendar = { var c = Calendar(identifier: .iso8601); c.timeZone = .gmt; return c }()
    static func text(_ date: Date) -> String { date.formatted(.iso8601.year().month().day()) }

    /// The server leaves out both ends of a span, so they are named by their neighbours.
    static func beside(_ day: String, _ by: Int) -> String {
        guard let date = try? Date(day, strategy: .iso8601.year().month().day()) else { return day }
        return text(calendar.date(byAdding: .day, value: by, to: date)!)
    }

    /// The last days, the oldest first, today at the end.
    public static func last(_ count: Int, now: Date = .now) -> [String] {
        (0..<count).reversed().map { text(calendar.date(byAdding: .day, value: -$0, to: now)!) }
    }

    /// Those not counted yet, and those that weren't over.
    func missing(_ count: Int, now: Date) -> [String] { Self.last(count, now: now).filter { counts[$0] == nil || $0 >= (until ?? "") } }

    /// Whether all of the last days have been counted.
    public func knows(_ count: Int, now: Date = .now) -> Bool { Self.last(count, now: now).allSatisfy { counts[$0] != nil } }

    public func total(_ count: Int, now: Date = .now) -> Int { Self.last(count, now: now).reduce(0) { $0 + (counts[$1] ?? 0) } }

    /// 0…4 as on GitLab: how a day stands to the person's own busy ones.
    public func level(_ day: String) -> Int {
        guard let n = counts[day], n > 0 else { return 0 }
        let busy = counts.values.filter { $0 > 0 }.sorted()
        let most = Double(busy[min(busy.count - 1, busy.count * 9 / 10)])
        return max(1, min(4, Int((Double(n) / max(1, most) * 4).rounded(.up))))
    }
}

public extension GitLab {
    /// Counts what isn't known of the last `count` days. `most` keeps a widget from asking for months at once: the newest
    /// days come first, and the next time goes on from there.
    @concurrent func days(of user: Int, _ count: Int, known: Days?, most: Int = 60, now: Date = .now) async throws -> Days {
        var days = known ?? Days()
        let missing = days.missing(count, now: now)
        guard let first = missing.first, let last = missing.last else { return days }
        if missing.count > 10 {
            let all = Calls.events(of: user, between: Days.beside(first, -1), and: Days.beside(last, 1))
            let head = try await page(all, 1, size: 100)
            if let total = head.total, total <= 1200 {
                let rest = head.next == nil ? [] : try await together(Array(2...max(2, (total + 99) / 100))) { try await self.page(all, $0, size: 100).items }
                missing.forEach { days.counts[$0] = 0 }
                for e in head.items + rest.flatMap(\.self) { days.counts[Days.text(e.createdAt), default: 0] += 1 }
                days.until = Days.last(1, now: now)[0]
                return days
            }
        }
        let asked = Array(missing.suffix(most))
        let counts = try await together(asked) { day in
            let page = try await self.page(Calls.events(of: user, between: Days.beside(day, -1), and: Days.beside(day, 1)), 1, size: 1)
            return page.total ?? page.items.count
        }
        for (day, n) in zip(asked, counts) { days.counts[day] = n }
        days.until = Days.last(1, now: now)[0]
        return days
    }

    /// A few at a time: a phone and a server both have other things to do.
    private func together<I: Sendable, O: Sendable>(_ items: [I], _ work: @escaping @Sendable (I) async throws -> O) async throws -> [O] {
        try await withThrowingTaskGroup(of: (Int, O).self) { group in
            var out = [O?](repeating: nil, count: items.count), next = 0
            while next < min(5, items.count) { let i = next; group.addTask { (i, try await work(items[i])) }; next += 1 }
            while let (i, o) = try await group.next() {
                out[i] = o
                if next < items.count { let i = next; group.addTask { (i, try await work(items[i])) }; next += 1 }
            }
            return out.compactMap(\.self)
        }
    }
}
