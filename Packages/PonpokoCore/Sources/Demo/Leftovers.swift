import Foundation
import GitLabAPI

/// What the jobs of the made-up world leave behind: files, results of tests, and texts to start a merge request from.
extension World {
    private static let files: [String: (String, Int)] = ["611": ("planetarium.zip", 18_442_910), "612": ("screenshots.zip", 3_870_719), "601": ("planetarium.zip", 18_391_004), "641": ("plan.zip", 48_213)]

    func left(by job: String) -> Map {
        guard let (name, size) = Self.files[job] else { return [:] }
        let reports: [Map] = job == "612" ? [["file_type": "junit", "size": 21_840, "filename": "junit.xml.gz"]] : []
        return ["artifacts_file": ["filename": name, "size": size] as Map, "artifacts": [["file_type": "archive", "size": size, "filename": name] as Map] + reports,
                "artifacts_expire_at": stays.contains(job) ? NSNull() : now.addingTimeInterval(27 * 86400).formatted(.iso8601)]
    }

    mutating func artifacts(_ method: String, _ path: [String]) -> Answer {
        if method == "DELETE" { gone.insert(path[3]); return json(Map()) }
        if method == "POST" { stays.insert(path[3]); return json(Map()) }
        // an archive with nothing in it: only its end
        return gone.contains(path[3]) || Self.files[path[3]] == nil ? .nothing : Answer(body: Data([0x50, 0x4b, 5, 6] + [UInt8](repeating: 0, count: 18)), plain: true)
    }

    func tests(_ path: [String]) -> Answer? {
        guard path.count == 5, path[4].hasPrefix("test_report") else { return nil }
        let failed = path[3] == "9215", has = ["9214", "9215", "9209"].contains(path[3])
        func test(_ name: String, _ type: String, _ time: Double, _ status: String = "success", _ output: String? = nil, before: Int = 0) -> Map {
            var t: Map = ["status": status, "name": name, "classname": type, "file": "Tests/\(type).swift", "execution_time": time, "system_output": output ?? NSNull(), "stack_trace": NSNull()]
            if before > 0 { t["recent_failures"] = ["count": before, "base_branch": "main"] as Map }
            return t
        }
        let phone = [
            test("testStarsStayWhereTheyAre", "SkyTests", 0.41), test("testZoomKeepsTheCentre", "SkyTests", 0.18),
            failed ? test("testTilesMeetWithoutASeam", "SkyRendererTests", 1.92, "failed", "SkyRendererTests.swift:88: error: XCTAssertEqual failed: (\"0.0031\") is not equal to (\"0.0\") +/- (\"0.001\")\n  tile 14/4821/6160, edge: right\n  the seam is 2 pixels wide", before: 3) : test("testTilesMeetWithoutASeam", "SkyRendererTests", 1.88),
            failed ? test("testDarkSkyIsDark", "SkyRendererTests", 0.77, "failed", "SkyRendererTests.swift:131: error: XCTAssertLessThan failed: (\"0.082\") is not less than (\"0.05\")") : test("testDarkSkyIsDark", "SkyRendererTests", 0.74),
            test("testMoonRisesOnTime", "EphemerisTests", 0.09), test("testLeapSecond", "EphemerisTests", 0.02), test("testBarcodeScanner", "CameraTests", 0, "skipped"),
        ]
        let pad = [test("testTwoColumns", "LayoutTests", 0.33), test("testPencilDrawsALine", "LayoutTests", 0.61), test("testSkyFillsTheScreen", "LayoutTests", 0.28)]
        let suites = has ? [("test: iPhone", phone), ("test: iPad", pad)] : []
        func count(_ tests: [Map], _ status: String) -> Int { tests.count { $0["status"] as? String == status } }
        let every = suites.flatMap(\.1), time = every.reduce(0) { $0 + ($1["execution_time"] as! Double) }
        if path[4] == "test_report_summary" {
            return json(["total": ["time": time, "count": every.count, "success": count(every, "success"), "failed": count(every, "failed"), "skipped": count(every, "skipped"), "error": 0] as Map, "test_suites": [Map]()])
        }
        return json(["total_time": time, "total_count": every.count, "test_suites": suites.map { ["name": $0.0, "total_time": $0.1.reduce(0) { $0 + ($1["execution_time"] as! Double) }, "suite_error": NSNull(), "test_cases": $0.1] as Map }])
    }

    func template(_ path: [String]) -> Answer {
        let all = path.count > 3 && path[3] == "merge_requests"
            ? [("Default", "## What changes\n\n%{first_multiline_commit_description}\n\n## How to check\n\n- [ ] Looked at it in the dark\n- [ ] Tests pass\n"), ("Hotfix", "## What broke\n\n## Why it will not again\n\n/label ~bug\n")]
            : [("Bug", "## What happened\n\n## What should have happened\n\n## How to see it\n\n1. \n"), ("Idea", "## What for\n\n## How it could look\n")]
        guard path.count > 4 else { return json(all.map { ["key": $0.0, "name": $0.0] }) }
        return all.first { $0.0 == path[4] }.map { json(["name": $0.0, "content": $0.1]) } ?? .nothing
    }
}
