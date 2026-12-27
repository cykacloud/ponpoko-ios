import Foundation
@testable import GitLabAPI
import Synchronization
import Testing

/// Answers by path, and remembers what was asked.
final class Script: Transport {
    let asked = Mutex<[URLRequest]>([])
    let answer: @Sendable (URLRequest, Int) -> (Int, String, [String: String])

    init(_ answer: @escaping @Sendable (URLRequest, Int) -> (Int, String, [String: String])) { self.answer = answer }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let n = asked.withLock { $0.append(request); return $0.count }
        let (status, body, headers) = answer(request, n)
        return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: headers)!)
    }
    func download(_ request: URLRequest) async throws -> (URL, HTTPURLResponse) { throw Failure.offline }
}

struct Addresses {
    @Test(arguments: [
        ("gitlab.com", "https://gitlab.com"), (" GitLab.com/ ", "https://gitlab.com"), ("https://git.example.com/team/app/-/merge_requests/4", "https://git.example.com"),
        ("example.com/gitlab/", "https://example.com/gitlab"), ("http://localhost:8080", "http://localhost:8080"), ("http://192.168.1.4", "http://192.168.1.4"),
    ])
    func reads(_ typed: String, _ url: String) throws { #expect(try Instance(typed: typed).url.absoluteString == url) }

    @Test func refusesAnOpenConnectionToTheInternet() {
        #expect(throws: Instance.Problem.insecure) { try Instance(typed: "http://git.example.com") }
        #expect(throws: Instance.Problem.insecure) { try Instance(typed: "http://10.evil.example.com") }
        #expect(throws: Instance.Problem.invalid) { try Instance(typed: "https://me:secret@git.example.com") }
        #expect(throws: Instance.Problem.invalid) { try Instance(typed: "gitlab") }
        #expect(throws: Instance.Problem.empty) { try Instance(typed: "  ") }
    }
}

struct Requests {
    let lab = Instance(url: URL(string: "https://example.com/gitlab")!)

    @Test func pathsAreEscapedWhole() throws {
        let g = GitLab(lab, credential: nil)
        let r = try g.request(Calls.file(ProjectID(path: "team/app.ios"), "src/a b.swift", ref: "feature/a+b"))
        #expect(r.url?.absoluteString == "https://example.com/gitlab/api/v4/projects/team%2Fapp%2Eios/repository/files/src%2Fa%20b%2Eswift?ref=feature/a%2Bb")
    }

    @Test func pagesAreRead() async throws {
        let script = Script { r, _ in
            r.url!.query()!.hasPrefix("page=1&") ? (200, #"[{"id":1,"name":"a","username":"a"}]"#, ["x-next-page": "2", "x-total": "2"]) : (200, #"[{"id":2,"name":"b","username":"b"}]"#, ["x-next-page": ""])
        }
        let g = GitLab(lab, credential: .token("t"), transport: script)
        let all = try await g.all(Endpoint<[User]>(.get, ["users"]))
        #expect(all.map(\.id) == [1, 2])
        #expect(script.asked.withLock { $0.allSatisfy { $0.value(forHTTPHeaderField: "PRIVATE-TOKEN") == "t" } })
    }

    @Test func anExpiredTokenIsRenewedOnceForEverybody() async throws {
        let script = Script { r, _ in
            if r.url!.path().hasSuffix("oauth/token") { return (200, #"{"access_token":"new","refresh_token":"r2","expires_in":7200}"#, [:]) }
            return r.value(forHTTPHeaderField: "Authorization") == "Bearer new" ? (200, #"{"id":1,"name":"a","username":"a"}"#, [:]) : (401, "{}", [:])
        }
        let saved = Mutex<[Credential]>([])
        let old = OAuthTokens(access: "old", refresh: "r1", expires: Date(timeIntervalSinceNow: 3600), client: "c", redirect: "ponpoko://oauth")
        let g = GitLab(lab, credential: .oauth(old), transport: script, kept: Kept(read: { nil }, write: { c in saved.withLock { $0.append(c) } }))
        try await withThrowingTaskGroup(of: User.self) { group in
            for _ in 0..<8 { group.addTask { try await g.get(Calls.me) } }
            for try await u in group { #expect(u.id == 1) }
        }
        #expect(script.asked.withLock { $0.filter { $0.url!.path().hasSuffix("oauth/token") }.count } == 1)
        #expect(saved.withLock { $0.count } == 1)
    }

    @Test func aRevokedRefreshTokenSignsOut() async throws {
        let script = Script { _, _ in (400, #"{"error":"invalid_grant","error_description":"The provided authorization grant is invalid, expired, revoked"}"#, [:]) }
        let old = OAuthTokens(access: "old", refresh: "r1", expires: .distantPast, client: "c", redirect: "r")
        let g = GitLab(lab, credential: .oauth(old), transport: script)
        await #expect(throws: Failure.signedOut) { try await g.get(Calls.me) }
    }

    @Test func aWriteIsNeverRepeated() async throws {
        let script = Script { _, _ in (429, "{}", ["Retry-After": "1"]) }
        let g = GitLab(lab, credential: .token("t"), transport: script)
        await #expect(throws: Failure.self) { try await g.run(Calls.allTodosDone) }
        #expect(script.asked.withLock { $0.count } == 1)
    }

    /// The person of this GitLab first, then Gravatar; a server that doesn't know the field is asked by the email.
    @Test(arguments: [
        (#"{"data":{"project":{"repository":{"commit":{"authorGravatar":"https://g.example/1","author":{"avatarUrl":"/uploads/2.png"}}}}}}"#, "/uploads/2.png", 1),
        (#"{"data":{"project":{"repository":{"commit":{"authorGravatar":"https://g.example/1","author":null}}}}}"#, "https://g.example/1", 1),
        (#"{"data":{"project":{"repository":{"commit":{"authorGravatar":null,"author":null}}}}}"#, nil, 1),
        (#"{"errors":[{"message":"Field 'commit' doesn't exist on type 'Repository'"}]}"#, "https://g.example/a+b", 2),
    ] as [(String, String?, Int)])
    func whoWroteACommitHasAPicture(answer: String, picture: String?, calls: Int) async throws {
        let script = Script { r, _ in
            if r.url!.path().hasSuffix("api/graphql") { return (200, answer, [:]) }
            return r.url!.path().hasSuffix("/api/v4/avatar") && r.url!.query() == "email=a%2Bb@example.com" ? (200, #"{"avatar_url":"https://g.example/a+b"}"#, [:]) : (404, "{}", [:])
        }
        var commit = Commit(id: "9b7e51d0")
        commit.authorEmail = "a+b@example.com"
        #expect(try await GitLab(lab, credential: .token("t"), transport: script).portrait(of: commit, in: "a/b").avatarUrl == picture)
        #expect(script.asked.withLock { $0.count } == calls)
    }

    @Test func aPictureElsewhereGetsNoToken() async throws {
        let script = Script { _, _ in (200, "x", [:]) }
        let g = GitLab(lab, credential: .token("secret"), transport: script)
        _ = try await g.bytes(URL(string: "https://elsewhere.example.org/a.png")!)
        _ = try await g.bytes(URL(string: "https://example.com/gitlab/uploads/a.png")!)
        let headers = script.asked.withLock { $0.map { $0.value(forHTTPHeaderField: "PRIVATE-TOKEN") } }
        #expect(headers == [nil, "secret"])
    }

    @Test(arguments: [
        ("https://a.b/uploads/-/system/project/avatar/97/logo.png?v=1", "projects/97/avatar"),
        ("https://a.b/uploads/-/system/group/avatar/2/logo.png", "groups/2/avatar"),
        ("https://a.b/team/app/uploads/0123456789abcdef0123456789abcdef/my%20shot.png", "projects/team%2Fapp/uploads/0123456789abcdef0123456789abcdef/my%20shot.png"),
        ("https://a.b/-/project/7/uploads/0123456789abcdef0123456789abcdef/a.png", "projects/7/uploads/0123456789abcdef0123456789abcdef/a.png"),
        ("https://a.b/team/sub/app/-/raw/main/docs/a%20b.png?ref_type=heads", "projects/team%2Fsub%2Fapp/repository/files/docs%2Fa%20b.png/raw?ref=main&lfs=true"),
        ("https://a.b/uploads/-/system/user/avatar/3/me.png", nil),
        ("https://a.b/api/v4/projects/1/avatar", nil),
        ("https://elsewhere.org/team/app/-/raw/main/a.png", nil),
    ] as [(String, String?)])
    func privatePicturesComeByTheAPI(address: String, api: String?) {
        #expect(Instance(url: URL(string: "https://a.b")!).viaAPI(URL(string: address)!)?.absoluteString == api.map { "https://a.b/api/v4/" + $0 })
    }
}

struct Redirects {
    private func signed(_ url: String) -> URLRequest {
        var r = URLRequest(url: URL(string: url)!)
        r.setValue("secret", forHTTPHeaderField: "PRIVATE-TOKEN")
        r.setValue("Bearer secret", forHTTPHeaderField: "Authorization")
        return r
    }
    private let from = URL(string: "https://example.com/api/v4/jobs/1/artifacts")!

    @Test func theTokenStaysAtHome() {
        let away = Wire.redirected(signed("https://storage.example.org/x"), from: from)
        #expect(away?.value(forHTTPHeaderField: "PRIVATE-TOKEN") == nil && away?.value(forHTTPHeaderField: "Authorization") == nil && away != nil)
        #expect(Wire.redirected(signed("https://example.com/y"), from: from)?.value(forHTTPHeaderField: "PRIVATE-TOKEN") == "secret")
        #expect(Wire.redirected(signed("http://example.com/y"), from: from) == nil)
    }
}

struct Answers {
    @Test(arguments: [
        (#"{"message":{"title":["is too short","is odd"],"base":["No"]}}"#, "No; title: is too short, is odd"), (#"{"message":"Branch cannot be merged"}"#, "Branch cannot be merged"),
        (#"{"error":"x is missing"}"#, "x is missing"),
    ])
    func messages(_ body: String, _ text: String) { #expect(Failure.message(in: Data(body.utf8)) == text) }

    @Test func datesInEveryShape() throws {
        struct D: Decodable { var a: Date; var b: Date; var c: Date }
        let d = try GitLab.read(D.self, from: Data(#"{"a":"2026-12-26T10:00:00.123Z","b":"2026-12-26T12:00:00+02:00","c":"2026-12-26"}"#.utf8))
        #expect(abs(d.a.timeIntervalSince(d.b)) < 1)
        #expect(d.c < d.a)
    }

    @Test func aPageInsteadOfJSONIsNotGitLab() { #expect(throws: Failure.notGitLab) { try GitLab.read(User.self, from: Data("\n<!DOCTYPE html>".utf8)) } }

    @Test func versions() {
        #expect(Version("19.7.0-ee") > "19.6")
        #expect(Version("17.10.0") > "17.9.8")
        #expect(!(Version("17.0") < "17.0.0"))
        #expect(Server(version: "18.2.0-ee", enterprise: true).has(.glql) == false)
        #expect(Server(version: "19.7.0-ee", enterprise: true).has(.resolveConflicts))
        #expect(Server(version: "19.7.0", enterprise: false, scopes: ["read_api"]).canWrite == false)
    }

    @Test func secretsDoNotDescribeThemselves() {
        let c = Credential.oauth(OAuthTokens(access: "glsecret", refresh: "glrefresh", expires: .now, client: "c", redirect: "r"))
        for text in ["\(c)", String(reflecting: c), "\(Credential.token("glsecret"))", String(reflecting: Credential.token("glsecret"))] { #expect(!text.contains("glsecret") && !text.contains("glrefresh")) }
        var dumped = ""
        dump(c, to: &dumped)
        dump(Credential.token("glsecret"), to: &dumped)
        #expect(!dumped.contains("glsecret") && !dumped.contains("glrefresh"))
    }
}
