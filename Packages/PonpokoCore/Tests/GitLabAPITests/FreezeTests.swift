import Foundation
import Testing
@testable import GitLabAPI

struct FreezeTests {
    private func at(_ text: String) -> Date { try! Date(text, strategy: .iso8601) }
    private func near(_ cron: String, _ from: String, back: Bool = false, _ zone: String = "UTC") -> String? { Ticks(cron)?.near(at(from), back: back, in: TimeZone(identifier: zone)!)?.formatted(.iso8601) }

    @Test func findsMinutesThatCronNames() {
        // the 1st of January 2027 is a Friday
        #expect(near("0 18 * * 5", "2027-01-01T12:00:00Z") == "2027-01-01T18:00:00Z")
        #expect(near("0 18 * * 5", "2027-01-01T18:00:00Z") == "2027-01-08T18:00:00Z")
        #expect(near("0 18 * * 5", "2027-01-01T18:00:00Z", back: true) == "2027-01-01T18:00:00Z")
        #expect(near("*/20 9-17 * * mon-fri", "2027-01-01T17:41:00Z") == "2027-01-04T09:00:00Z")
        #expect(near("0 0 20 12 *", "2027-01-01T12:00:00Z", back: true) == "2026-12-20T00:00:00Z")
        #expect(near("0 0 29 2 *", "2027-01-01T12:00:00Z") == "2028-02-29T00:00:00Z")
        // both days set: either will do
        #expect(near("0 0 15 * 1", "2027-01-01T12:00:00Z") == "2027-01-04T00:00:00Z")
        #expect(near("30 8 * * 1", "2027-01-01T12:00:00Z", "Asia/Tashkent") == "2027-01-04T03:30:00Z")
        for wrong in ["", "* * * *", "61 * * * *", "0 0 * * 9", "5-1 * * * *", "*/0 * * * *", "a * * * *"] { #expect(Ticks(wrong) == nil) }
    }

    @Test func knowsWhenAFreezeHolds() {
        let week = Freeze(id: 1, freezeStart: "0 18 * * 5", freezeEnd: "0 8 * * 1", cronTimezone: "UTC"), year = Freeze(id: 2, freezeStart: "0 0 20 12 *", freezeEnd: "0 0 5 1 *")
        #expect(week.end(at: at("2027-01-02T12:00:00Z")) == at("2027-01-04T08:00:00Z"))
        #expect(week.end(at: at("2027-01-01T17:59:00Z")) == nil && week.end(at: at("2027-01-04T08:00:00Z")) == nil)
        #expect(week.start(after: at("2027-01-04T09:00:00Z")) == at("2027-01-08T18:00:00Z"))
        #expect([week, year].end(at: at("2027-01-02T12:00:00Z")) == at("2027-01-05T00:00:00Z"))
        #expect([week, year].end(at: at("2027-01-06T12:00:00Z")) == nil)
    }

    @Test func hidesWhatAMirrorSignsInWith() throws {
        let m = try JSONDecoder().decode(RepoMirror.self, from: Data(#"{"id":1,"url":"https://*****:*****@code.example/sky/map.git"}"#.utf8))
        #expect(m.place == "code.example/sky/map.git" && !m.hasFailed && !m.isGoing)
    }

    @Test func takesTheHeadingOffAChangelog() {
        #expect(Calls.Changelog(notes: "## 1.2.0 (2027-01-01)\n\n### Added (1 change)\n\n- One\n").words == "### Added (1 change)\n\n- One")
        #expect(Calls.Changelog(notes: "## 1.2.0 (2027-01-01)\n\nNo changes.\n").words == "")
    }
}
