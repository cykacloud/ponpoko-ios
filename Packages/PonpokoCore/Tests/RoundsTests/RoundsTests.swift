import Demo
import Foundation
@testable import GitLabAPI
@testable import Rounds
import Synchronization
import Testing
@testable import Vault

private let now = try! Date("2026-12-26T12:00:00Z", strategy: .iso8601)

private func todo(_ id: Int, _ action: String = "mentioned", state: String = "pending", body: String = "look **here**") -> Todo {
    let text = #"{"id":\#(id),"action_name":"\#(action)","target_type":"Issue","target_url":"https://a.b/g/p/-/issues/1","body":"\#(body)","state":"\#(state)","created_at":"2026-12-26T10:00:00Z","author":{"id":1,"username":"a","name":"Ann"},"project":{"id":1,"name":"p","path_with_namespace":"g/p"},"target":{"iid":1,"title":"Stars","references":{"full":"g/p#1"}}}"#
    return try! GitLab.read(Todo.self, from: Data(text.utf8))
}

private func flow(_ status: String, jobs: [String], started: TimeInterval?) -> Flow {
    let p = Pipeline(id: 5, status: status, ref: "main", sha: "a", startedAt: started.map { now.addingTimeInterval(-$0) })
    return Flow(pipeline: p, stages: [.init(name: "test", status: status, jobs: jobs.enumerated().map { .init(id: $0, name: "j", status: $1, allowFailure: false, playable: false, retryable: false, cancelable: false) })], downstream: [], cancelable: true, retryable: false)
}

@Suite struct MemoryTests {
    @Test func theFirstLookOnlyLearns() {
        var m = Memory(), a = UUID()
        #expect(m.fresh([todo(7), todo(5)], of: a).isEmpty)
        #expect(m.fresh([todo(9), todo(8), todo(7)], of: a).map(\.id) == [8, 9])
        #expect(m.fresh([todo(9), todo(8)], of: a).isEmpty)
        a = UUID()
        #expect(m.fresh([], of: a).isEmpty)
        #expect(m.fresh([todo(1)], of: a).map(\.id) == [1])
    }

    @Test func aBrokenDefaultBranchIsToldOfOnce() {
        func pulse(_ id: Int, _ status: String, _ project: String = "g/p", ended: Date = now) -> Pulse { var p = flow(status, jobs: [], started: nil).pipeline; (p.id, p.ref, p.finishedAt) = (id, "main", ended); return Pulse(project: project, name: "p", pipeline: p) }
        var m = Memory(); let a = UUID()
        #expect(m.broken([pulse(5, "failed")], of: a).isEmpty)
        m.looked = now
        #expect(m.broken([pulse(5, "failed")], of: a).isEmpty)
        #expect(m.broken([pulse(7, "failed"), pulse(6, "success", "g/q")], of: a).map(\.id) == [7])
        #expect(m.broken([pulse(7, "failed")], of: a).isEmpty)
        // a project that has only now become active: an old failure is no news, a new one is
        #expect(m.broken([pulse(3, "failed", "g/old", ended: now.addingTimeInterval(-60)), pulse(9, "failed", "g/new", ended: now.addingTimeInterval(60))], of: a).map(\.id) == [9])
        // one that was followed was told of when it ended
        var run = Followed(account: a, run: Run(project: "g/p", name: "p", flow: flow("failed", jobs: [], started: nil)))
        run.pipeline = 12
        m.told(run)
        #expect(m.broken([pulse(12, "failed")], of: a).isEmpty)
        m.forget(a)
        #expect(m.broken([pulse(20, "failed")], of: a).isEmpty)
        let shut = News(broken: pulse(1, "failed", "g/secret"), of: a, address: "", hidden: true)
        #expect(shut.subtitle.isEmpty && shut.body.isEmpty && !shut.thread.contains("secret") && !shut.title.contains("main"))
    }

    @Test func aFocusOpensItsAccountAndGivesTheOldOneBack() {
        var m = Memory(); let home = UUID(), work = UUID(), third = UUID()
        #expect(m.focused(on: work, open: home) == work)
        // the system says it again when its settings are changed
        #expect(m.focused(on: work, open: work) == nil)
        #expect(m.focused(on: nil, open: work) == home)
        #expect(m.focus == nil && m.focused(on: nil, open: home) == nil)
        // the person went elsewhere while it lasted
        _ = m.focused(on: work, open: home)
        #expect(m.focused(on: nil, open: third) == nil)
        // one Focus after another: back to where all of it began
        _ = m.focused(on: work, open: home)
        #expect(m.focused(on: third, open: work) == third && m.focused(on: nil, open: third) == home)
        // it was open already
        #expect(m.focused(on: home, open: home) == nil && m.focused(on: nil, open: home) == nil)
    }

    @Test func whatWasSeenInTheListIsNoNews() {
        var m = Memory(); let a = UUID()
        m.saw([todo(4)], of: a)
        m.saw([todo(2)], of: a)
        #expect(m.fresh([todo(6), todo(5, state: "done"), todo(4)], of: a).map(\.id) == [6])
    }

    @Test func aLockedAppSaysNothingOfTheWork() {
        let a = UUID(), open = News(todo(3), of: a, hidden: false) { $0.replacing("*", with: "") }, shut = News(todo(3), of: a, hidden: true) { $0 }
        #expect(open.title == "Ann" && open.subtitle == "Stars" && open.body == "look here" && open.thread == "g/p")
        for text in [shut.title, shut.subtitle, shut.body, shut.thread] { #expect(!text.contains("Ann") && !text.contains("Stars") && !text.contains("g/p") && !text.contains("look")) }
        var run = Followed(account: a, run: Run(project: "g/p", name: "p", flow: flow("failed", jobs: [], started: nil)))
        run.title = "Secret"
        let hidden = News(run, address: "https://a.b", length: "1:00", hidden: true)
        #expect(hidden.subtitle.isEmpty && hidden.body.isEmpty && !hidden.thread.contains("g/p"))
        #expect(News(run, address: "", length: "1:00", hidden: false).body == "Secret · 1:00")
        #expect(Ref.short("refs/merge-requests/12/head") == "!12")
    }
}

@Suite struct ShareTests {
    @Test func itAlwaysMovesAndNeverClaimsTheEnd() {
        let f = flow("running", jobs: ["success", "running", "created", "manual"], started: 0)
        var last = 0.0
        for second in stride(from: 0.0, through: 3000, by: 20) {
            let share = f.share(typical: 600, now: now.addingTimeInterval(second))
            #expect(share >= last && share < 1)
            last = share
        }
        #expect(last > 0.95)
        #expect(f.share(typical: 600, now: now.addingTimeInterval(300)) == 0.5)
        #expect(f.finished == 1 && f.counted.count == 3)
        #expect(flow("success", jobs: ["success"], started: 10).share(typical: nil) == 1)
        #expect(abs(f.share(typical: nil, now: now) - 1.0 / 3) < 0.01)
    }
    @Test func itSaysWhenOnlyWhileThatIsAhead() {
        let f = flow("running", jobs: ["running"], started: 100)
        #expect(f.due(typical: 300, now: now) == now.addingTimeInterval(200))
        #expect(f.due(typical: 50, now: now) == nil && f.due(typical: nil, now: now) == nil)
    }
}

private final class Script: Transport {
    let asked = Mutex<[URLRequest]>([])
    let answer: @Sendable (URLRequest) -> (Int, String, [String: String])
    init(_ answer: @escaping @Sendable (URLRequest) -> (Int, String, [String: String])) { self.answer = answer }
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        asked.withLock { $0.append(request) }
        let (status, body, headers) = answer(request)
        return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: headers)!)
    }
    func download(_ request: URLRequest) async throws -> (URL, HTTPURLResponse) { throw Failure.offline }
    static func query(_ r: URLRequest) -> [String: String] { Dictionary((URLComponents(url: r.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { ($0.name, $0.value ?? "") }) { $1 } }
}

@Suite struct DaysTests {
    private func gitlab(_ s: Script) -> GitLab { GitLab(Instance(url: URL(string: "https://a.b")!), credential: .token("t"), transport: s) }
    private func event(_ day: String) -> String { #"{"id":1,"action_name":"pushed to","created_at":"\#(day)T09:00:00Z"}"# }

    @Test func fewEventsAreCountedInOneGo() async throws {
        let s = Script { _ in (200, "[" + [event("2026-12-26"), event("2026-12-24"), event("2026-12-24")].joined(separator: ",") + "]", ["x-total": "3", "x-next-page": ""]) }
        let days = try await gitlab(s).days(of: 1, 30, known: nil, now: now)
        #expect(s.asked.withLock { $0.count } == 1)
        #expect(days.counts.count == 30 && days.counts["2026-12-24"] == 2 && days.counts["2026-12-26"] == 1 && days.counts["2026-12-25"] == 0)
        #expect(days.total(3, now: now) == 3)
        let q = Script.query(s.asked.withLock { $0[0] })
        #expect(q["after"] == "2026-11-26" && q["before"] == "2026-12-27")
    }

    @Test func manyAreCountedDayByDayAndOnlyOnce() async throws {
        let s = Script { r in Script.query(r)["per_page"] == "100" ? (200, "[]", ["x-total": "7000", "x-next-page": "2"]) : (200, "[]", ["x-total": "9"]) }
        let first = try await gitlab(s).days(of: 1, 40, known: nil, most: 25, now: now)
        #expect(first.counts.count == 25 && first.counts["2026-12-26"] == 9 && first.counts["2026-11-20"] == nil)
        let second = try await gitlab(s).days(of: 1, 40, known: first, most: 25, now: now)
        #expect(second.counts.count == 40)
        s.asked.withLock { $0 = [] }
        // the next day only that day and the one that wasn't over are asked for
        _ = try await gitlab(s).days(of: 1, 40, known: second, now: now.addingTimeInterval(86400))
        #expect(s.asked.withLock { $0.map { Script.query($0)["after"] }.sorted { $0! < $1! } } == ["2026-12-25", "2026-12-26"])
    }

    @Test func levelsStandToThePersonsOwnDays() {
        let d = Days(counts: ["2026-12-20": 1, "2026-12-21": 10, "2026-12-22": 20, "2026-12-23": 0])
        #expect(["2026-12-23", "2026-12-20", "2026-12-21", "2026-12-22", "2026-12-24"].map(d.level) == [0, 1, 2, 4, 0])
    }
}

@Suite struct GlimpseTests {
    @Test func theLastAnswerStandsInForAMissingOne() async throws {
        let g = Glimpses(in: .temporaryDirectory.appending(path: UUID().uuidString)), a = UUID()
        let part = Glimpses.Part.run(project: "g/p/with/a/long/path", ref: "feature/x")
        let none: (value: Days?, at: Date?, failure: Failure?) = await g.fresh(part, of: a) { throw Failure.offline }
        #expect(none.value == nil && none.failure == .offline)
        _ = await g.fresh(part, of: a) { Days(counts: ["2026-12-26": 1]) }
        let old: (value: Days?, at: Date?, failure: Failure?) = await g.fresh(part, of: a) { throw Failure.signedOut }
        #expect(old.value?.counts["2026-12-26"] == 1 && old.at != nil && old.failure == .signedOut)
        g.forget(a)
        #expect(g.kept(part, of: a, as: Days.self) == nil)
    }

    @Test func theDemoHasEverythingAWidgetNeeds() async throws {
        let g = GitLab(Demo.instance, credential: nil, transport: Demo(delay: .zero))
        #expect(try await g.waiting().count > 0)
        let run = try #require(try await g.run(in: nil, ref: nil))
        #expect(!run.flow.stages.isEmpty && !run.name.isEmpty)
        #expect(try await g.run(in: "hoshi/planetarium", ref: nil)?.project == "hoshi/planetarium")
        #expect(try await g.typical("hoshi/planetarium", ref: "main") ?? 0 > 0)
        #expect(try await g.days(of: Demo.me.id, 120, known: nil).counts.values.contains { $0 > 0 })
    }
}

@Suite struct DoorTests {
    @Test func anAddressLeadsWhereItWasMadeFor() {
        let id = UUID()
        for door in [Door.page(URL(string: "https://a.b/g/p/-/issues/1?x=1&y=2#note_3")!, account: id), .page(URL(string: "https://a.b")!, account: nil), .section(.inbox, account: id), .search, .newIssue, .question(id, account: nil), .filter(id, account: id)] { #expect(Door(door.url) == door) }
        #expect(Door(URL(string: "ponpoko://add?url=https://a.b")!) == nil && Door(URL(string: "https://open?url=https://a.b")!) == nil && Door(URL(string: "ponpoko://section?name=nowhere")!) == nil)
    }
}

@Suite struct PushedTests {
    private func account(_ host: String, _ id: Int) throws -> Account {
        let user = try GitLab.read(User.self, from: Data(#"{"id":\#(id),"username":"mira","name":"Mira"}"#.utf8))
        return Account(instance: Instance(url: URL(string: "https://" + host)!), user: user, server: Demo.server)
    }
    private func todo(_ id: Int) -> String { #"{"id":\#(id),"action_name":"assigned","target_type":"Issue","target_url":"https://b.c/g/p/-/issues/4","state":"pending","created_at":"2026-12-26T09:00:00Z","target":{"title":"Rings"}}"# }

    @Test func aPushIsTwoNumbers() {
        #expect(Pushed(["gitlab": ["version": 1, "type": "todo", "todo_id": 12, "user_id": 3] as [String: Any]]) != nil)
        #expect(Pushed(["gitlab": ["version": 1, "type": "badge", "user_id": 3] as [String: Any]]) == nil)
        #expect(Pushed(["account": "x"]) == nil)
    }

    @Test func itsServerIsTheOneWithTheToDo() async throws {
        let one = try account("a.b", 3), two = try account("b.c", 3), other = try account("c.d", 4)
        let push = try #require(Pushed(["gitlab": ["type": "todo", "todo_id": 12, "user_id": 3] as [String: Any]]))
        let s = Script { [mine = todo(12), theirs = todo(90)] r in (200, "[" + (r.url!.host() == "b.c" ? mine : theirs) + "]", [:]) }
        let found = await push.find(in: [other, one, two]) { GitLab($0.instance, credential: .token("t"), transport: s) }
        #expect(found?.0.instance == two.instance && found?.1.target?.title == "Rings")
        #expect(s.asked.withLock { $0.map { $0.url!.host() } } == ["a.b", "b.c"])
    }

    @Test func aToDoIsToldOfOnce() {
        let common = Common(group: "g", folder: .temporaryDirectory.appending(path: UUID().uuidString)), a = UUID()
        for n in 1...70 { Pushed.tell(n, a, common) }
        #expect(Pushed.told(a, common).count == 60 && Pushed.told(a, common).contains(70) && Pushed.told(UUID(), common).isEmpty)
    }
}
