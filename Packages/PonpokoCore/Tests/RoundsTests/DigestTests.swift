import Demo
import Foundation
import GitLabAPI
import Testing
@testable import Rounds

@Suite struct DigestTests {
    private let calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()
    /// 1 January 2027 is a Friday.
    private func at(_ day: Int, _ hour: Int = 0) -> Date { calendar.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour))! }
    private var span: DateInterval { DateInterval(start: at(5), end: at(6)) }

    private func event(_ action: String, _ type: String?, _ iid: Int?, _ title: String?, day: Int = 5, hour: Int = 10, more: String = "") -> Event {
        try! GitLab.read(Event.self, from: Data(#"{"id":1,"project_id":7,"action_name":"\#(action)","target_type":\#(type.map { "\"\($0)\"" } ?? "null"),"target_iid":\#(iid.map(String.init) ?? "null"),"target_title":\#(title.map { "\"\($0)\"" } ?? "null"),"created_at":"\#(at(day, hour).formatted(.iso8601))"\#(more)}"#.utf8))
    }
    private func push(_ ref: String, _ n: Int, _ title: String = "x", type: String = "branch", action: String = "pushed to") -> Event { event(action, nil, nil, nil, more: #","push_data":{"commit_count":\#(n),"ref":"\#(ref)","ref_type":"\#(type)","commit_title":"\#(title)"}"#) }

    @Test func daysOfAStandUp() {
        func span(_ s: Digest.Span, _ day: Int) -> [Int] { let d = s.dates(at(day, 9), calendar); return [calendar.component(.day, from: d.start), calendar.component(.day, from: d.end)] }
        #expect(span(.today, 5) == [5, 5] && span(.before, 6) == [5, 6] && span(.week, 8) == [2, 8])
        // a Monday looks back at Friday and the weekend, a Sunday at Saturday
        #expect(span(.before, 4) == [1, 4] && span(.before, 3) == [2, 3])
    }

    @Test func aThingIsNamedOnceByHowFarItCame() {
        let items = Digest.gather([
            event("opened", "MergeRequest", 1, "Sky"), event("commented on", "MergeRequest", 1, "Sky", hour: 11), event("accepted", "MergeRequest", 1, "Sky", hour: 12),
            event("commented on", "DiffNote", 900, "Moon", more: #","note":{"noteable_type":"MergeRequest","noteable_iid":2}"#), event("approved", "MergeRequest", 2, "Moon", hour: 9),
            event("opened", "WorkItem", 3, "Sun"), event("closed", "Issue", 3, "Sun", hour: 13),
            event("commented on", "Note", 901, "Mars", more: #","note":{"noteable_type":"Issue","noteable_iid":4}"#), event("commented on", "Note", 902, "Mars", hour: 15, more: #","note":{"noteable_type":"Issue","noteable_iid":4}"#),
            event("opened", "Issue", 5, "Yesterday", day: 4), event("joined", nil, nil, nil),
        ], in: span)
        #expect(items.map { "\($0.part.rawValue) \($0.iid ?? 0) \($0.count)" } == ["talked 4 2", "closed 3 1", "merged 1 1", "reviewed 2 1"])
    }

    @Test func commitsAndTags() {
        let items = Digest.gather([push("tiles", 2), push("tiles", 3), push("main", 6, "Merge branch 'tiles' into 'main'"), push("old", 0, action: "deleted"), push("new", 0, action: "pushed new"), push("v1.2", 1, type: "tag", action: "pushed new")], in: span)
        #expect(Set(items.map { "\($0.part.rawValue) \($0.title) \($0.count)" }) == ["commits tiles 5", "tags v1.2 1"])
    }

    @Test func whatOthersMergedOfMineCounts() throws {
        func mr(_ iid: Int, _ merged: Date) throws -> MergeRequest {
            let demo = #"{"id":1,"iid":\#(iid),"project_id":7,"title":"Mine","state":"merged","web_url":"https://a.b","source_branch":"a","target_branch":"b","created_at":"2027-01-01T00:00:00Z","updated_at":"2027-01-05T00:00:00Z","merged_at":"\#(merged.formatted(.iso8601))"}"#
            return try GitLab.read(MergeRequest.self, from: Data(demo.utf8))
        }
        let items = Digest.gather([event("accepted", "MergeRequest", 1, "Mine")], merged: [try mr(1, at(5, 10)), try mr(2, at(5, 11)), try mr(3, at(3))], in: span)
        #expect(items.map(\.iid) == [2, 1] && items.allSatisfy { $0.part == .merged && $0.count == 1 })
    }

    @Test func asTextAndAsMarkdown() {
        var d = Digest(items: Digest.gather([event("accepted", "MergeRequest", 1, "Fix *all* [stars]"), push("tiles", 1)], in: span), paths: [7: "sky/map"])
        let lab = Instance(url: URL(string: "https://gitlab.example")!)
        let plain = d.text("Today", markdown: false, on: lab), marked = d.text("Today", markdown: true, on: lab)
        #expect(plain.contains("• Fix *all* [stars] (map!1)") && plain.contains("• map: ") && plain.hasPrefix("Today\n\n"))
        #expect(marked.contains(#"- Fix \*all\* \[stars\] ([map!1](https://gitlab.example/sky/map/-/merge_requests/1))"#) && marked.contains("`tiles`") && marked.hasPrefix("**Today**"))
        d.paths = [:]
        #expect(d.text("", markdown: false, on: lab).contains("(!1)"))
    }

    @Test func theDemoHasDoneThings() async throws {
        let gitlab = GitLab(Instance(url: URL(string: "https://gitlab.example")!), credential: nil, transport: Demo())
        let d = try await gitlab.digest(of: 1, in: Digest.Span.week.dates())
        #expect(!d.items(.merged).isEmpty && !d.items(.commits).isEmpty && !d.items(.closed).isEmpty)
        #expect(d.items.allSatisfy { d.path($0).hasPrefix("hoshi/") && d.place($0) != nil })
    }
}

/// Only reads, on the server of `PONPOKO_URL` and as whom `PONPOKO_TOKEN` belongs to. It says how much there was, not what.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["PONPOKO_TOKEN"]?.isEmpty == false))
struct DigestLiveTests {
    @Test func theLastWeekOfARealPerson() async throws {
        let gitlab = GitLab(Instance(url: URL(string: ProcessInfo.processInfo.environment["PONPOKO_URL"] ?? "https://gitlab.example")!), credential: .token(ProcessInfo.processInfo.environment["PONPOKO_TOKEN"] ?? ""))
        let me = try await gitlab.get(Calls.me), span = Digest.Span.week.dates(), found = try await gitlab.digest(of: me.id, in: span)
        #expect(found.items.allSatisfy { span.contains($0.at) && !$0.title.isEmpty && $0.count > 0 })
        #expect(Set(found.items.map(\.id)).count == found.items.count)
        #expect(found.items.allSatisfy { found.paths[$0.project] != nil }, "every project has a name")
        print("digest:", Dictionary(grouping: found.items, by: \.part).mapValues(\.count), "projects:", found.paths.count)
        print("mains:", try await gitlab.mains().count)
    }
}
