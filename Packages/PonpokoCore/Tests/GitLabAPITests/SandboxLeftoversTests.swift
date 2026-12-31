import Foundation
import Testing
@testable import GitLabAPI

/// What stays after a job. Nobody runs jobs for the sandbox, so the test is its runner: it takes the job, hands in an archive
/// and a report, and says how it ended.
extension Sandbox {
    private var api: URL { gitlab.instance.url.appending(path: "api/v4") }

    private func say(_ method: String, _ path: String, _ headers: [String: String] = [:], _ body: Data = Data(), type: String = "application/json") async throws -> (Int, [String: JSON]) {
        var request = URLRequest(url: api.appending(path: path))
        request.httpMethod = method; request.httpBody = body; request.setValue(type, forHTTPHeaderField: "Content-Type")
        for (k, v) in headers { request.setValue(v, forHTTPHeaderField: k) }
        let (data, answer) = try await URLSession.shared.data(for: request)
        return ((answer as! HTTPURLResponse).statusCode, (try? JSONDecoder().decode([String: JSON].self, from: data)) ?? [:])
    }

    private func pack(_ tool: String, _ arguments: [String], _ files: [String: String]) throws -> Data {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true); defer { try? FileManager.default.removeItem(at: folder) }
        for (name, text) in files { try Data(text.utf8).write(to: folder.appending(path: name)) }
        let run = Process(), out = Pipe()
        run.executableURL = URL(filePath: tool); run.arguments = arguments + files.keys.sorted(); run.currentDirectoryURL = folder; run.standardOutput = out
        try run.run()
        let data = try out.fileHandleForReading.readToEnd() ?? Data()
        run.waitUntilExit()
        return data
    }

    private func hand(_ data: Data, _ name: String, _ kind: String, _ format: String, job: Int, _ token: String) async throws -> Int {
        let edge = "edge-\(UUID().uuidString)"
        var body = Data()
        for (k, v) in ["artifact_type": kind, "artifact_format": format, "expire_in": "3 days"] { body += Data("--\(edge)\r\nContent-Disposition: form-data; name=\"\(k)\"\r\n\r\n\(v)\r\n".utf8) }
        body += Data("--\(edge)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"\(name)\"\r\nContent-Type: application/octet-stream\r\n\r\n".utf8) + data + Data("\r\n--\(edge)--\r\n".utf8)
        return try await say("POST", "jobs/\(job)/artifacts", ["JOB-TOKEN": token], body, type: "multipart/form-data; boundary=\(edge)").0
    }

    @Test func whatAJobLeaves() async throws {
        let me = ["PRIVATE-TOKEN": ProcessInfo.processInfo.environment["PONPOKO_TOKEN"] ?? ""], tag = "ponpoko-\(Int(Date.now.timeIntervalSince1970))"
        let (code, runner) = try await say("POST", "user/runners", me, JSONEncoder().encode(["runner_type": .string("project_type"), "project_id": .int(Int(project.raw)!), "tag_list": .string(tag), "run_untagged": .bool(false)] as [String: JSON]))
        guard code == 201, case let .string(token)? = runner["token"], case let .int(id)? = runner["id"] else { Issue.record("no runner: \(code)"); return }
        do { try await leave(tag, token) } catch { Issue.record(error) }
        #expect(try await say("DELETE", "runners/\(id)", me).0 == 204)
        try await gitlab.run(Calls.deleteBranch(project, tag))
    }

    private func leave(_ tag: String, _ token: String) async throws {
        let recipe = "tests:\n  tags: [\(tag)]\n  script: echo hi\n  artifacts:\n    paths: [notes.txt]\n    reports: { junit: junit.xml }\n"
        _ = try await gitlab.get(Calls.commit(project, on: tag, from: "main", "leave something", [.create(".gitlab-ci.yml", text: recipe)]))
        var taken: [String: JSON] = [:]
        for _ in 0..<30 {
            let (code, job) = try await say("POST", "jobs/request", [:], JSONEncoder().encode(["token": .string(token), "info": .map(["name": .string("ponpoko"), "features": .map(["upload_multiple_artifacts": .bool(true)])])] as [String: JSON]))
            if code == 201 { taken = job; break }
            try await Task.sleep(for: .seconds(1))
        }
        guard case let .int(job)? = taken["id"], case let .string(key)? = taken["token"] else { Issue.record("no job came"); return }
        let report = """
            <?xml version="1.0"?><testsuites><testsuite name="Sky">
            <testcase classname="SkyTests" name="starsStay" file="Tests/SkyTests.swift" time="0.41"/>
            <testcase classname="SkyTests" name="moonRises" file="Tests/SkyTests.swift" time="1.5"><failure message="late">SkyTests.swift:12: expected 21:14:07</failure></testcase>
            <testcase classname="SkyTests" name="camera" time="0"><skipped/></testcase>
            </testsuite></testsuites>
            """
        #expect(try await hand(pack("/usr/bin/zip", ["-q", "-"], ["notes.txt": "hello\n"]), "artifacts.zip", "archive", "zip", job: job, key) == 201)
        #expect(try await hand(pack("/usr/bin/gzip", ["-c"], ["junit.xml": report]), "junit.xml.gz", "junit", "gzip", job: job, key) == 201)
        #expect(try await say("PUT", "jobs/\(job)", [:], JSONEncoder().encode(["token": .string(key), "state": .string("failed"), "failure_reason": .string("script_failure")] as [String: JSON])).0 == 200)

        var pipeline: Pipeline?
        for _ in 0..<20 where pipeline?.status != "failed" { pipeline = try await gitlab.get(Calls.pipelines(project, ref: tag)).first; try await Task.sleep(for: .seconds(1)) }
        let number = try #require(pipeline).id
        // GitLab reads the report a moment after the job has ended
        var found = try await gitlab.get(Calls.testReport(project, pipeline: number))
        for _ in 0..<20 where found.rows.isEmpty { try await Task.sleep(for: .seconds(1)); found = try await gitlab.get(Calls.testReport(project, pipeline: number)) }
        #expect(found.rows.map(\.test.outcome) == [.failed, .skipped, .passed] && found.broken.isEmpty)
        #expect(found.rows.first?.test.name == "moonRises" && found.rows.first?.test.file == "Tests/SkyTests.swift")
        #expect(found.rows.first?.test.output?.contains("SkyTests.swift:12") == true)
        for _ in 0..<20 where try await gitlab.get(Calls.testSummary(project, pipeline: number)).total.count == 0 { try await Task.sleep(for: .seconds(1)) }
        #expect(try await gitlab.get(Calls.testSummary(project, pipeline: number)).total.failed == 1)

        func left() async throws -> Job { try #require(try await gitlab.get(Calls.jobs(project, pipeline: number)).first { $0.id == job }) }
        var mine = try await left()
        #expect(mine.artifactsFile?.filename == "artifacts.zip" && mine.artifactsExpireAt != nil && mine.artifacts?.contains { $0.fileType == "junit" } == true)
        #expect(try await gitlab.file(Calls.artifacts(project, job: job)).isFileURL)
        try await gitlab.run(Calls.keep(project, artifactsOf: job))
        mine = try await left()
        #expect(mine.artifactsFile != nil && mine.artifactsExpireAt == nil)
        try await gitlab.run(Calls.delete(project, artifactsOf: job))
        for _ in 0..<20 { mine = try await left(); if mine.artifactsFile == nil { break }; try await Task.sleep(for: .seconds(1)) }
        #expect(mine.artifactsFile == nil)
    }

    @Test func aToDoIsPutOffAndBroughtBack() async throws {
        let issue = try await gitlab.get(Calls.createIssue(project, title: "Look at the moon later", description: "", [:]))
        defer { let (gitlab, project) = (gitlab, project); Task { try? await gitlab.run(Calls.update(project, issue: issue.iid, ["state_event": "close"])) } }
        let (code, made) = try await say("POST", "projects/\(project.raw)/issues/\(issue.iid)/todo", ["PRIVATE-TOKEN": ProcessInfo.processInfo.environment["PONPOKO_TOKEN"] ?? ""])
        guard code == 201, case let .int(id)? = made["id"] else { Issue.record("no to-do: \(code)"); return }
        let until = Date(timeIntervalSince1970: (Date.now.timeIntervalSince1970 + 7200).rounded())
        try await gitlab.snooze(id, until: until)
        let put = try #require(try await gitlab.snoozed().items.first { $0.id == id })
        #expect(put.snoozedUntil == until && put.target?.references?.full?.hasSuffix("#\(issue.iid)") == true)
        #expect(try await !gitlab.get(Calls.todos(done: false)).contains { $0.id == id })
        try await gitlab.snooze(id, until: nil)
        #expect(try await gitlab.get(Calls.todos(done: false)).contains { $0.id == id })
        try await gitlab.run(Calls.done(todo: id))
        try await gitlab.restore(id)
        #expect(try await gitlab.get(Calls.todos(done: false)).contains { $0.id == id })
        try await gitlab.run(Calls.done(todo: id))
    }
}
