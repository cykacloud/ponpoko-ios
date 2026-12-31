import Foundation
import Testing
@testable import Vault

@Suite struct QuietTests {
    private let calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()
    /// 1 January 2027 is a Friday.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date { calendar.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))! }

    @Test func theNightGoesOverMidnight() {
        var q = Quiet()
        #expect(!q.covers(at(1, 23), calendar))
        q.on = true
        for (h, m, quiet) in [(21, 59, false), (22, 0, true), (23, 30, true), (0, 0, true), (7, 59, true), (8, 0, false), (12, 0, false)] { #expect(q.covers(at(1, h, m), calendar) == quiet) }
        (q.from, q.to) = (13 * 60, 14 * 60)
        #expect(q.covers(at(1, 13, 30), calendar) && !q.covers(at(1, 14), calendar) && !q.covers(at(1, 2), calendar))
        q.to = q.from
        #expect(q.covers(at(1, 3), calendar) && q.covers(at(1, 13), calendar))
    }

    @Test func weekendsAndWhatPasses() {
        var q = Quiet(); q.on = true; q.weekends = true
        #expect(!q.covers(at(1, 12), calendar) && q.covers(at(2, 12), calendar) && q.covers(at(3, 12), calendar) && !q.covers(at(4, 12), calendar))
        #expect(q.hushes(.reviews, at: at(2, 12), calendar) && !q.hushes(.main, at: at(2, 12), calendar) && q.hushes(nil, at: at(2, 12), calendar))
        #expect(!q.hushes(nil, at: at(1, 12), calendar))
    }

    @Test func aFileOfAnotherVersion() throws {
        let q = try JSONDecoder().decode(Quiet.self, from: Data(#"{"on":true,"from":9000,"passes":["reviews","comets"]}"#.utf8))
        #expect(q.on && q.from == 24 * 60 - 1 && q.to == 8 * 60 && q.passes == [.reviews])
        var p = Preferences(); p.quiet = q; p.watchesMain = true
        let back = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(p))
        #expect(back.quiet == q && back.watchesMain)
        #expect(try JSONDecoder().decode(Preferences.self, from: Data("{}".utf8)).quiet == Quiet())
    }
}
