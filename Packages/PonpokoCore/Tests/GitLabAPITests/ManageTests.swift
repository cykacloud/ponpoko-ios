import Foundation
import Testing
@testable import GitLabAPI

/// What a project gives out and how it is set up: the shapes that aren't read as they come.
@Suite struct ManageTests {
    @Test func aHookKeepsWhatItIsToldAbout() throws {
        let hook = try GitLab.read(Hook.self, from: Data(##"{"id": 4, "url": "https://example.org", "push_events": true, "merge_requests_events": true, "tag_push_events": false, "issues_events": null, "wiki_page_events": true, "alert_status": "disabled"}"##.utf8))
        #expect(hook.events == [.push, .mergeRequests, .wikiPage] && hook.isBroken)
        #expect(["push_hooks", "merge_request_hooks", "issue_hooks", "resource_access_token_hooks", "sky_hooks"].map(Hook.Event.init(delivery:)) == [.push, .mergeRequests, .issues, .accessToken, nil])
        // the way it is kept on the device is another one
        #expect(try JSONDecoder().decode(Hook.self, from: JSONEncoder().encode(hook)) == hook)
    }

    @Test func aSetupLeavesSecretsOut() throws {
        let setup = try GitLab.read(Setup.self, from: Data(##"{"runners_token": "GR1348", "import_url": "https://me:word@example.org", "merge_method": "ff", "squash_option": null, "build_timeout": 3600, "lfs_enabled": false, "topics": ["sky", "swift"]}"##.utf8))
        #expect(setup.fields.keys.sorted() == ["build_timeout", "lfs_enabled", "merge_method", "topics"])
        #expect(setup.text("merge_method") == "ff" && setup.number("build_timeout") == 3600 && setup.on("lfs_enabled") == false && setup.words("topics") == ["sky", "swift"] && !setup.has("squash_option"))
    }

    @Test func aStepOfProtectionIsChangedInItsPlace() throws {
        let branch = try GitLab.read(ProtectedBranch.self, from: Data(##"{"id": 1, "name": "release/*", "push_access_levels": [{"id": 8, "access_level": 40}], "merge_access_levels": [{"id": 9, "access_level": 40, "user_id": 3}]}"##.utf8))
        let call = Calls.update("a/b", branch: branch, push: 0, merge: 30, force: nil)
        #expect(call.path == "projects/a%2Fb/protected_branches/release%2F%2A" && call.method == .patch)
        // the one with a person's name isn't a step of rights and stays as it is
        #expect(call.body == ["allowed_to_push": [["access_level": 0, "id": 8]], "allowed_to_merge": [["access_level": 30]]])
    }

    @Test func strategiesThatWentAwayAreNamed() {
        let before = [FeatureFlag.Strategy(id: 1, .everybody), FeatureFlag.Strategy(id: 2, .percent, ["percentage": "20"])]
        let now = Calls.strategies([before[0], .init(.people, ["userIds": "sora"], in: ["staging"])], instead: before)
        #expect(now == [
            ["id": 1, "name": "default", "parameters": [:], "scopes": [["environment_scope": "*"]]],
            ["name": "userWithId", "parameters": ["userIds": "sora"], "scopes": [["environment_scope": "staging"]]], ["id": 2, "_destroy": true],
        ])
        #expect(before[1].percentage == 20)
    }

    @Test func aScheduleSaysItsBranch() throws {
        func ref(_ s: String) throws -> String { try GitLab.read(Schedule.self, from: Data(#"{"id": 1, "ref": "\#(s)", "cron": "0 3 * * *", "active": true}"#.utf8)).branch }
        #expect(try ref("refs/heads/main") == "main" && ref("refs/tags/v1") == "v1" && ref("feat/x") == "feat/x")
    }

    @Test func aVariableIsNamedWithItsScope() {
        let call = Calls.delete(in: .group("a/b"), variable: Variable(key: "TOKEN", value: "x", environmentScope: "review/*"))
        #expect(call.path == "groups/a%2Fb/variables/TOKEN" && call.query == [URLQueryItem(name: "filter[environment_scope]", value: "review/*")])
    }

    @Test(arguments: ["15 * * * *", "0 3 * * *", "30 9 * * 1,3,5", "0 4 1 * *"]) func cronComesBackAsItWas(_ text: String) {
        #expect(Cron(text)?.text == text)
    }

    @Test func cronKnowsTheDaysOfAWeek() {
        #expect(Cron("0 9 * * mon-fri") == .weekly(days: [1, 2, 3, 4, 5], hour: 9, minute: 0))
        #expect(Cron(" 0  9 * * 5-7 ") == .weekly(days: [5, 6, 0], hour: 9, minute: 0))
        // what isn't understood is left for a person to write
        for text in ["", "*/5 * * * *", "0 3 * *", "0 3 1 * 1", "0 3 * 6 *", "60 3 * * *", "0 24 * * *", "0 3 32 * *", "0 3 * * 8", "0 3 * * 5-1", "0 3 * * 1-2-3", "@daily"] { #expect(Cron(text) == nil, "\(text)") }
    }

    @Test func aFileOfAPackageIsAskedForByItsKind() throws {
        func path(_ kind: String, _ name: String, _ file: String) throws -> String? {
            let package = try GitLab.read(Package.self, from: Data(#"{"id": 1, "name": "\#(name)", "version": "1.2.0", "package_type": "\#(kind)"}"#.utf8))
            let file = try GitLab.read(Package.File.self, from: Data(#"{"id": 2, "file_name": "\#(file)", "size": 3}"#.utf8))
            return Calls.download("a/b", package, file)?.path.removingPercentEncoding
        }
        #expect(try path("generic", "sky", "mac/sky.zip") == "projects/a/b/packages/generic/sky/1.2.0/mac/sky.zip")
        #expect(try path("npm", "@sky/map", "map-1.2.0.tgz") == "projects/a/b/packages/npm/@sky/map/-/map-1.2.0.tgz")
        #expect(try path("maven", "org/sky/map", "map.jar") == "projects/a/b/packages/maven/org/sky/map/1.2.0/map.jar")
        #expect(try path("conan", "sky", "x") == nil)
    }

    @Test func aFilterNamesTheKindOfIssue() {
        var filter = IssueFilter()
        filter.type = "incident"
        #expect(filter.count == 1 && !filter.isPlain && Calls.issues(.assigned, filter).query.contains(URLQueryItem(name: "issue_type", value: "incident")))
    }
}
