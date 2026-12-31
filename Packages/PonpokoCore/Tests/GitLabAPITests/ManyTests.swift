import Demo
import Foundation
import Testing
@testable import GitLabAPI

/// One deed on many things: what each of them is asked, and what is left alone.
@Suite struct ManyTests {
    let gitlab = GitLab(Demo.instance, credential: nil, transport: Demo(delay: .zero))
    private actor Heard { var all: [String: Failure?] = [:]; var most: Int; init(_ most: Int = .max) { self.most = most }; func hear(_ id: String, _ f: Failure?) -> Bool { all[id] = .some(f); return all.count < most } }

    @Test func holdsWhatIsThereNow() async throws {
        let things = [Thing(.issue, "hoshi/planetarium", 31), Thing(.mergeRequest, "hoshi/planetarium", 214), Thing(.issue, "hoshi/planetarium", 9999)]
        let held = try await gitlab.held(things)
        #expect(held.map(\.id) == ["hoshi/planetarium#31", "hoshi/planetarium!214"])
        #expect(held.projects == ["hoshi/planetarium"])
        #expect(Thing(.mergeRequest(ProjectID(path: "a/b"), 3))?.id == "a/b!3" && Thing(.project("a/b")) == nil)
    }

    @Test func asksOnlyForWhatChanges() async throws {
        var one = try #require(try await gitlab.held([Thing(.issue, "hoshi/planetarium", 31)]).first)
        one.labels = [Label(name: "bug", color: "#f00"), Label(name: "ui", color: "#0f0")]
        one.milestone = nil; one.state = "opened"
        #expect(Deed.label(add: ["bug", "now"], remove: ["ui", "gone"]).fields(for: one) == ["add_labels": "now", "remove_labels": "ui"])
        #expect(Deed.label(add: ["bug"], remove: ["gone"]).fields(for: one) == nil)
        #expect(Deed.milestone(nil).fields(for: one) == nil && Deed.reopen.fields(for: one) == nil && Deed.close.fields(for: one) == ["state_event": "close"])
        one.assignees = []
        #expect(Deed.assign(nil).fields(for: one) == nil)
        one.state = "merged"
        #expect(Deed.close.fields(for: one) == nil && Deed.reopen.fields(for: one) == nil)
        #expect(Deed.close.parted([one]).left.count == 1)
    }

    @Test func doesItToEach() async throws {
        let opened = try await gitlab.page(Calls.issues(in: .project("hoshi/planetarium"), IssueFilter())).items
        let things = opened.prefix(3).map { Thing(.issue, $0.path, $0.iid) } + [Thing(.mergeRequest, "hoshi/planetarium", 214)]
        let me = try await gitlab.get(Calls.me), heard = Heard()
        await gitlab.do(.label(add: ["together"], remove: []), to: try await gitlab.held(things)) { await heard.hear($0, $1) }
        await gitlab.do(.assign(me), to: try await gitlab.held(things)) { await heard.hear($0, $1) }
        let after = try await gitlab.held(things)
        #expect(after.having("together") == 4 && after.allSatisfy { $0.assignees.map(\.id) == [me.id] })
        let said = await heard.all
        #expect(said.count == 4 && said.values.allSatisfy { $0 == nil })
        await gitlab.do(.close, to: after) { await heard.hear($0, $1) }
        #expect(try await gitlab.held(things).allSatisfy { $0.state == "closed" })
    }

    /// The first word against it is the last one begun; the rest stay.
    @Test func stopsWhenTold() async throws {
        let opened = try await gitlab.page(Calls.issues(in: .project("hoshi/planetarium"), IssueFilter())).items
        let held = try await gitlab.held(opened.map { Thing(.issue, $0.path, $0.iid) }), heard = Heard(1)
        try #require(held.count > 2)
        await gitlab.do(.close, to: held, together: 1) { await heard.hear($0, $1) }
        #expect(await heard.all.count == 1)
    }

    /// One that can't be done says why, and the others go on.
    @Test func tellsWhichFailed() async throws {
        var held = try await gitlab.held([Thing(.issue, "hoshi/planetarium", 31)])
        held.append(held[0]); held[1].thing.iid = 9999
        held[0].state = "opened"; held[1].state = "opened"
        let heard = Heard()
        await gitlab.do(.close, to: held) { await heard.hear($0, $1) }
        let all = await heard.all
        #expect(all["hoshi/planetarium#9999"] == .some(.notFound) && all["hoshi/planetarium#31"] == .some(nil))
    }

    @Test func offersWhatAllProjectsKnow() async throws {
        #expect(try await !gitlab.labels(sharedBy: ["hoshi/planetarium", "hoshi/ephemeris"]).isEmpty)
        #expect(try await gitlab.people(sharedBy: ["hoshi/planetarium"], search: "sora").count == 1)
        #expect(try await gitlab.labels(sharedBy: []).isEmpty)
        #expect(["a", "b", "a"].once == ["a", "b"])
    }
}
