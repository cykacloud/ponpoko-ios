import Demo
import Foundation
import Testing
@testable import GitLabAPI

@Suite struct LaterTests {
    let calendar: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Moscow")!; return c }()
    func at(_ text: String) throws -> Date { try Date(text, strategy: .iso8601) }

    @Test func comesBackWhenItIsSaid() throws {
        // a Thursday
        let noon = try at("2026-12-31T12:00:00+03:00")
        #expect(try Later.hour.date(from: noon, calendar) == at("2026-12-31T13:00:00+03:00"))
        #expect(try Later.evening.date(from: noon, calendar) == at("2026-12-31T18:00:00+03:00"))
        #expect(try Later.tomorrow.date(from: noon, calendar) == at("2027-01-01T08:00:00+03:00"))
        #expect(try Later.monday.date(from: noon, calendar) == at("2027-01-04T08:00:00+03:00"))
    }

    @Test func offersNothingThatIsAlreadyHere() throws {
        #expect(try Later.evening.date(from: at("2026-12-31T17:30:00+03:00"), calendar) == nil)
        #expect(try Later.monday.date(from: at("2027-01-03T12:00:00+03:00"), calendar) == nil)
        #expect(try Later.monday.date(from: at("2027-01-04T12:00:00+03:00"), calendar) == at("2027-01-11T08:00:00+03:00"))
        #expect(try Later.monday.date(from: at("2027-01-02T12:00:00+03:00"), calendar) == at("2027-01-04T08:00:00+03:00"))
    }

    @Test func aToDoIsPutOffAndComesBack() async throws {
        let gitlab = GitLab(Demo.instance, credential: nil, transport: Demo(delay: .zero))
        let until = try at("2027-01-02T08:00:00Z")
        try await gitlab.snooze(3, until: until)
        #expect(try await gitlab.page(Calls.todos()).items.contains { $0.id == 3 } == false)
        let put = try await gitlab.snoozed().items
        #expect(put.map(\.id) == [3] && put[0].snoozedUntil == until && put[0].project?.pathWithNamespace != nil && put[0].kind == .mentions)
        #expect(put[0].target?.references?.full == "hoshi/planetarium!215")
        try await gitlab.snooze(3, until: nil)
        #expect(try await gitlab.snoozed().items.isEmpty)
        try await gitlab.run(Calls.done(todo: 3))
        #expect(try await gitlab.page(Calls.todos(done: true)).items.map(\.id) == [3])
        try await gitlab.restore(3)
        #expect(try await gitlab.page(Calls.todos()).items.contains { $0.id == 3 })
    }
}

@Suite struct LeftoversTests {
    let gitlab = GitLab(Demo.instance, credential: nil, transport: Demo(delay: .zero))
    let sky: ProjectID = "hoshi/planetarium"

    @Test func testsOfAPipeline() async throws {
        let sum = try await gitlab.get(Calls.testSummary(sky, pipeline: 9215))
        #expect(sum.bad == 2 && sum.total.count == 10)
        let report = try await gitlab.get(Calls.testReport(sky, pipeline: 9215)), rows = report.rows
        #expect(rows.count == 10 && rows.prefix(2).allSatisfy { $0.test.outcome == .failed } && rows[2].test.outcome == .skipped)
        #expect(rows[0].test.recentFailures?.count == 3 && rows[0].test.output?.contains("seam") == true && Set(rows.map(\.id)).count == 10)
        #expect(try await gitlab.get(Calls.testSummary(sky, pipeline: 9103)).total.count == 0)
    }

    /// GitLab passes on what the runner of the tests wrote, and that isn't always a text.
    @Test func readsAnyOutput() throws {
        let report = try GitLab.read(TestReport.self, from: Data(#"{"total_time":1,"test_suites":[{"name":"a","suite_error":"JUnit XML parsing failed","test_cases":null},{"name":"b","test_cases":[{"status":"error","name":"x","system_output":{"message":"no"},"stack_trace":"at y"},{"status":"success","name":"z","system_output":null}]}]}"#.utf8))
        #expect(report.broken.map(\.name) == ["a"])
        #expect(report.rows.map(\.test.output) == ["{\"message\":\"no\"}\n\nat y", nil])
    }

    @Test func filesOfAJob() async throws {
        let job = try await gitlab.get(Calls.job(sky, 612))
        #expect(job.artifactsFile?.filename == "screenshots.zip" && job.artifacts?.count == 2 && job.artifactsExpireAt != nil)
        try await gitlab.run(Calls.keep(sky, artifactsOf: 612))
        #expect(try await gitlab.get(Calls.job(sky, 612)).artifactsExpireAt == nil)
        #expect(try await gitlab.all(Calls.jobs(sky, pipeline: 9215)).filter { $0.artifactsFile != nil }.map(\.id) == [611, 612])
        try await gitlab.run(Calls.delete(sky, artifactsOf: 612))
        #expect(try await gitlab.get(Calls.job(sky, 612)).artifactsFile == nil)
    }

    @Test func aTemplateNamesWhatIsMerged() async throws {
        #expect(try await gitlab.get(Calls.templates(sky, of: .mergeRequests)).first?.isDefault == true)
        #expect(try await gitlab.get(Calls.templates(sky)).map(\.name) == ["Bug", "Idea"])
        func commit(_ message: String) throws -> Commit { try GitLab.read(Commit.self, from: JSONSerialization.data(withJSONObject: ["id": "a", "message": message])) }
        let commits = try [commit("fix: one"), commit("feat: two\n\nwith a reason\nin two lines\n")]
        #expect(Template.filled("%{source_branch} → %{target_branch}: %{first_multiline_commit_description}", from: "sky", to: "main", commits) == "sky → main: with a reason\nin two lines")
        #expect(Template.filled("%{all_commits}", from: "", to: "", commits) == "* fix: one\n\n* feat: two\n  \n  with a reason\n  in two lines")
        #expect(Template.filled("100% {done}", from: "", to: "", []) == "100% {done}")
    }
}
