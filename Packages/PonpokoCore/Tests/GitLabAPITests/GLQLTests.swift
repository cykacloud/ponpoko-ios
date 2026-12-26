import Demo
import Foundation
import Synchronization
import Testing
@testable import GitLabAPI

@Suite struct GLQLTests {
    @Test func aQuestionBecomesABlock() {
        let q = GLQL("type = Issue\n  AND state = opened", in: .project("team/app"), fields: ["title", "due"], sort: "due asc", limit: 500)
        #expect(q.block == "project: team/app\nfields: title, due\nsort: due asc\nlimit: 100\nquery: type = Issue AND state = opened")
        #expect(GLQL("state = opened", in: .group("my team")).block.hasPrefix("group: \"my team\"\nfields: title, state"))
        #expect(GLQL("type = MergeRequest").kind == .mergeRequests && GLQL("type=pipeline").kind == .pipelines && GLQL("type = Epic").kind == nil && GLQL("label = ~a").kind == .issues)
    }

    @Test(arguments: [
        ("display: table\nquery: type = Issue", "project: a/b\ndisplay: table\nquery: type = Issue"),
        ("type = Issue\nAND state = opened", "project: a/b\nquery: type = Issue AND state = opened"),
        ("query: project = \"x/y\" AND type = Issue", "query: project = \"x/y\" AND type = Issue"),
        ("group: x\nquery: type = Issue", "group: x\nquery: type = Issue"),
        ("---\ndisplay: list\n---\ntype = Issue", "project: a/b\ndisplay: list\nquery: type = Issue"),
    ]) func aBlockOfATextIsAboutItsProject(_ given: String, _ wanted: String) {
        #expect(GLQL.whole(given, in: .project("a/b")) == wanted)
    }

    @Test func anAnswerIsReadByWhatItsValuesAre() throws {
        let text = #"""
        {"data":{"count":9,"nodes":[{"id":"gid://gitlab/WorkItem/408","iid":"19","title":"Moon","titleHtml":"Moon","webUrl":"https://a.b/g/p/-/work_items/19","reference":"#19","state":"OPEN","widgets":null,
        "author":{"id":"gid://gitlab/User/2","avatarUrl":"/uploads/a.png","username":"ann","name":"Ann","webUrl":"https://a.b/ann"},"assignees":{"nodes":[]},"labels":{"nodes":[{"id":"x","title":"probe","color":"#6699cc","textColor":"#FFFFFF"}]},
        "milestone":{"id":"y","title":"First light"},"dueDate":null,"due":"2027-01-15","created":"2026-12-26T18:03:06Z","taskCompletionStatus":{"completedCount":1,"count":2},"timeEstimate":3600,"weight":3,"confidential":false}],
        "pageInfo":{"endCursor":"abc","hasNextPage":true}},"error":null,"fields":[{"key":"title","label":"Title","name":"title","field":"title"},{"key":"due","label":"Due","name":"dueDate","field":"due"}],"success":true}
        """#
        let found = try GitLab.read(Found.self, from: Data(text.utf8)), item = try #require(found.items.first)
        #expect(found.count == 9 && found.next == "abc" && item.reference == "#19" && item.state == "opened" && item.title == "Moon")
        #expect(item.value(found.fields[1]) == .day("2027-01-15"))
        #expect(item.value("labels") == .labels([Label(name: "probe", color: "#6699cc")]))
        if case let .people(p) = item.value("author") { #expect(p.first?.username == "ann" && p.first?.id == 2) } else { Issue.record("no author") }
        #expect(item.value("assignees") == .none && item.value("milestone") == .text("First light") && item.value("weight") == .text("3") && item.value("confidential") == .yes(false))
        #expect(item.value("taskCompletionStatus") == .done(1, of: 2) && item.value("timeEstimate") == .length(3600) && item.value("state") == .word("open"))
        if case .moment = item.value("created") {} else { Issue.record("no moment") }
        // what is kept on the device reads back the same
        #expect(try GitLab.read(Found.self, from: JSONEncoder().encode(found)) == found)
    }

    @Test func theDemoAnswersAndRefuses() async throws {
        let g = GitLab(Demo.instance, credential: nil, transport: Demo(delay: .zero))
        let issues = try await g.get(Calls.glql(GLQL("type = Issue AND state = opened", in: .group("hoshi")).block))
        #expect(issues.count > 2 && issues.fields.count == 8)
        #expect(try await g.get(Calls.glql(GLQL("type = MergeRequest AND reviewer = currentUser() AND state = opened", in: .group("hoshi")).block)).count == 3)
        #expect(try await g.get(Calls.glql(GLQL("type = Pipeline AND status = failed", in: .project("hoshi/planetarium")).block)).items.first?.address?.contains("/-/pipelines/") == true)
        await #expect(throws: Failure.invalid(message: "Error: `project or group` is required for work items.")) { try await g.get(Calls.glql("query: type = Issue")) }
        #expect(try await g.upload(Data([1, 2]), name: "a\"b.png", type: "image/png", to: "hoshi/planetarium").markdown.hasPrefix("!["))
    }
}

/// The app and a widget are two clients with one place for the token between them.
@Suite struct TwoClientsTests {
    @Test func onlyOneExchangesTheToken() async throws {
        let stored = Mutex<Credential?>(.oauth(OAuthTokens(access: "old", refresh: "r1", expires: .distantPast, client: "c", redirect: "r")))
        let script = Script { r, _ in
            if r.url!.path().hasSuffix("oauth/token") { return String(decoding: r.httpBody!, as: UTF8.self).contains("refresh_token=r1") ? (200, #"{"access_token":"new","refresh_token":"r2","expires_in":7200}"#, [:]) : (400, #"{"error":"invalid_grant"}"#, [:]) }
            return r.value(forHTTPHeaderField: "Authorization") == "Bearer new" ? (200, #"{"id":1,"name":"a","username":"a"}"#, [:]) : (401, "{}", [:])
        }
        let turn = Turn()
        let kept = Kept(read: { stored.withLock { $0 } }, write: { new in stored.withLock { $0 = new } }, alone: { try await turn.run($0) })
        let place = Instance(url: URL(string: "https://a.b")!), app = GitLab(place, credential: stored.withLock { $0 }, transport: script, kept: kept), widget = GitLab(place, credential: stored.withLock { $0 }, transport: script, kept: kept)
        async let a = app.get(Calls.me), b = widget.get(Calls.me)
        #expect(try await (a.id, b.id) == (1, 1))
        #expect(script.asked.withLock { $0.count { $0.url!.path().hasSuffix("oauth/token") } } == 1)
        // the app's own copy went stale while it slept: the live channel takes the kept one
        stored.withLock { $0 = .oauth(OAuthTokens(access: "newer", refresh: "r3", expires: .distantFuture, client: "c", redirect: "r")) }
        #expect(try await app.header()?.value == "Bearer newer")
    }

    private actor Turn {
        private var last: Task<Void, any Error>?
        func run(_ work: @escaping @Sendable () async throws -> Void) async throws {
            let before = last
            let mine = Task { _ = await before?.result; try await work() }
            last = mine
            try await mine.value
        }
    }
}
