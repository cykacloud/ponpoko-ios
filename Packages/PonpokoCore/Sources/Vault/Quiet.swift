import Foundation

/// Hours in which notifications come without a sound, and what is let through all the same.
public struct Quiet: Codable, Sendable, Hashable {
    /// What a notification is about, as quiet hours sort them.
    public enum Pass: String, Codable, Sendable, CaseIterable { case mentions, reviews, main, followed }

    public var on = false
    /// Minutes from midnight, where the person is. The end may be on the next day; the same as the start, it is the whole day.
    public var from = 22 * 60
    public var to = 8 * 60
    /// All of Saturday and Sunday, or whichever days are the weekend there.
    public var weekends = false
    /// A pipeline somebody asked to be told of is asked for, not sent.
    public var passes: [Pass] = [.main, .followed]
    public init() {}

    public func covers(_ now: Date, _ calendar: Calendar = .current) -> Bool {
        guard on else { return false }
        if weekends, calendar.isDateInWeekend(now) { return true }
        let parts = calendar.dateComponents([.hour, .minute], from: now), minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        return from < to ? (from..<to).contains(minute) : minute >= from || minute < to
    }

    public func hushes(_ pass: Pass?, at now: Date = .now, _ calendar: Calendar = .current) -> Bool { covers(now, calendar) && !(pass.map(passes.contains) ?? false) }

    enum CodingKeys: String, CodingKey { case on, from, to, weekends, passes }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        on = (try? c.decode(Bool.self, forKey: .on)) ?? on
        from = min(24 * 60 - 1, max(0, (try? c.decode(Int.self, forKey: .from)) ?? from))
        to = min(24 * 60 - 1, max(0, (try? c.decode(Int.self, forKey: .to)) ?? to))
        weekends = (try? c.decode(Bool.self, forKey: .weekends)) ?? weekends
        if let raw = try? c.decode([String].self, forKey: .passes) { passes = raw.compactMap(Pass.init) }
    }
}
