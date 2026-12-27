import Foundation

/// When something runs by itself, out of the five words of cron. Only what people set most often is understood: anything
/// else is shown and changed as it is written.
public enum Cron: Sendable, Hashable {
    case hourly(minute: Int)
    case daily(hour: Int, minute: Int)
    /// 0 is Sunday, as cron counts.
    case weekly(days: Set<Int>, hour: Int, minute: Int)
    case monthly(day: Int, hour: Int, minute: Int)

    public init?(_ text: String) {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        guard words.count == 5, words[3] == "*", let minute = Int(words[0]), (0..<60).contains(minute) else { return nil }
        if words[1] == "*" {
            guard words[2] == "*", words[4] == "*" else { return nil }
            self = .hourly(minute: minute)
            return
        }
        guard let hour = Int(words[1]), (0..<24).contains(hour) else { return nil }
        switch (words[2], words[4]) {
        case ("*", "*"): self = .daily(hour: hour, minute: minute)
        case ("*", let days): guard let days = Self.days(days) else { return nil }; self = .weekly(days: days, hour: hour, minute: minute)
        case (let day, "*"): guard let day = Int(day), (1...31).contains(day) else { return nil }; self = .monthly(day: day, hour: hour, minute: minute)
        default: return nil
        }
    }

    /// `1`, `1,3`, `1-5`, `mon-fri`
    private static func days(_ text: String) -> Set<Int>? {
        let names = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
        func day(_ s: Substring) -> Int? { names.firstIndex(of: s.lowercased()) ?? Int(s).flatMap { (0...7).contains($0) ? $0 : nil } }
        var out: Set<Int> = []
        for part in text.split(separator: ",") {
            let ends = part.split(separator: "-").map(day)
            guard let first = ends.first ?? nil, let last = ends.last ?? nil, ends.count < 3, first <= last else { return nil }
            out.formUnion((first...last).map { $0 % 7 })
        }
        return out.isEmpty ? nil : out
    }

    public var text: String {
        switch self {
        case let .hourly(minute): "\(minute) * * * *"
        case let .daily(hour, minute): "\(minute) \(hour) * * *"
        case let .weekly(days, hour, minute): "\(minute) \(hour) * * \(days.isEmpty ? "*" : days.sorted().map(String.init).joined(separator: ","))"
        case let .monthly(day, hour, minute): "\(minute) \(hour) \(day) * *"
        }
    }
}
