import Demo
import Foundation
import Testing
@testable import GitLabAPI

/// Filters a person saves: what is asked by them, and what comes.
@Suite struct SieveTests {
    let gitlab = GitLab(Demo.instance, credential: nil, transport: Demo(delay: .zero))
    private func asked<A>(_ e: Endpoint<A>) -> [String: String] { Dictionary(e.query.map { ($0.name, $0.value ?? "") }) { $1 } }

    @Test func asksWhatWasChosen() {
        var f = IssueFilter()
        f.labels = ["type::bug", "next"]; f.assignee = .nobody; f.reviewer = .user(User(id: 2, username: "mika", name: "Mika")); f.draft = false; f.target = "main"; f.order = .due
        let q = asked(Calls.mergeRequests(in: .project("a/b"), f))
        #expect(q["labels"] == "type::bug,next" && q["assignee_id"] == "None" && q["reviewer_username"] == "mika" && q["wip"] == "no" && q["target_branch"] == "main" && q["order_by"] == "milestone_due" && q["sort"] == "asc" && q["scope"] == "all")
        #expect(f.count == 6 && !f.isPlain)
        f.type = "issue"; f.confidential = true
        #expect(f.fitted(to: .mergeRequest).type == nil && !f.fitted(to: .mergeRequest).confidential && f.fitted(to: .issue).draft == nil && f.fitted(to: .issue).type == "issue")
        #expect(asked(Calls.mergeRequests(Sieve(kind: .mergeRequest, realm: .review), me: "sora"))["reviewer_username"] == "sora")
        #expect(asked(Calls.issues(Sieve(kind: .issue, realm: .created)))["scope"] == "created_by_me")
        #expect(Sieve(kind: .issue, realm: .review).fitted.realm == .assigned)
    }

    @Test func letsThrough() async throws {
        var bugs = Sieve(name: "Bugs", kind: .issue, realm: .space(.group("hoshi")))
        bugs.filter.labels = ["type::bug"]
        let caught = try await gitlab.caught(by: bugs, me: "sora")
        #expect(caught.count == 4 && caught.issues.allSatisfy { $0.labels?.contains { $0.name == "type::bug" } == true })
        #expect(caught.found.items.count == 4 && caught.found.items.first?.reference?.hasPrefix("#") == true && caught.found.items.first?.address != nil)
        var ready = Sieve(name: "Ready", kind: .mergeRequest, realm: .review)
        ready.filter.draft = false
        let mine = try await gitlab.caught(by: ready, me: "sora")
        #expect(mine.count == 3)
        // what a list of the API doesn't say was brought by the second question
        #expect(mine.requests.first { $0.iid == 214 }?.added == 52 && mine.requests.first { $0.iid == 214 }?.pipeline != nil)
        let words = try await gitlab.words(of: .assigned, .issue, me: "sora")
        #expect(words.labels.contains { $0.name == "next" } && words.milestones.map(\.title) == ["3.2 Tiles"])
    }

    @Test func isKeptAndRead() throws {
        var s = Sieve(name: "Mine", kind: .mergeRequest, realm: .space(.project("a/b")))
        s.filter.draft = true
        #expect(try JSONDecoder().decode(Sieve.self, from: JSONEncoder().encode(s)) == s)
        #expect(s.key != Sieve(id: s.id, name: "Mine", kind: .mergeRequest, realm: .space(.project("a/c")), filter: s.filter).key)
        // one saved before merge requests had conditions of their own
        let old = #"{"state":"opened","search":"","order":"updated_at","turned":false,"labels":[],"confidential":false}"#
        #expect(try JSONDecoder().decode(IssueFilter.self, from: Data(old.utf8)) == IssueFilter())
    }
}
