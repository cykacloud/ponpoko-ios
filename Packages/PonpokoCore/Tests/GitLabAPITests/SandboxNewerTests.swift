import Foundation
import Testing
@testable import GitLabAPI

/// What came with 1.3, on a live server.
extension Sandbox {
    @Test func aFreezeComesAndGoes() async throws {
        let made = try await gitlab.get(Calls.freeze(project, nil, from: "0 0 * * *", to: "59 23 * * *", zone: "UTC"))
        #expect(made.freezeStart == "0 0 * * *" && made.end() != nil)
        #expect(try await gitlab.get(Calls.freezes(project)).contains { $0.id == made.id })
        #expect(try await gitlab.get(Calls.freeze(project, made.id, from: "0 23 * * 5", to: "0 7 * * 1", zone: "Europe/Berlin")).cronTimezone == "Europe/Berlin")
        try await gitlab.run(Calls.delete(project, freeze: made.id))
        #expect(try await !gitlab.get(Calls.freezes(project)).contains { $0.id == made.id })
    }

    /// Switched off, so nothing is ever sent to the address.
    @Test func aMirrorThatSendsNothing() async throws {
        let made = try await gitlab.get(Calls.addMirror(project, ["url": "https://somebody:secret@example.org/sky.git", "enabled": false, "only_protected_branches": true]))
        #expect(made.place == "example.org/sky.git" && made.enabled == false && made.url?.contains("secret") != true && !made.hasFailed && !made.isGoing)
        #expect(try await gitlab.get(Calls.update(project, mirror: made.id, ["only_protected_branches": false])).onlyProtectedBranches == false)
        #expect(try await gitlab.get(Calls.mirrors(project)).contains { $0.id == made.id })
        try await gitlab.run(Calls.delete(project, mirror: made.id))
    }

    @Test func aNoteForTheTeamAndTheLetters() async throws {
        let issue = try await gitlab.get(Calls.createIssue(project, title: "A letter", description: "", [:]))
        let on = Calls.Subject.issue(project, issue.iid)
        #expect(try await gitlab.get(Calls.comment(on, "only us", inside: true)).thing?.internal == true)
        #expect(try await gitlab.get(Calls.comment(on, "everybody")).thing?.internal != true)
        _ = try await gitlab.page(Calls.letters(in: project, state: "opened", search: ""))
        _ = try await gitlab.get(Calls.project(project)).serviceDeskEnabled
        try await gitlab.run(Calls.delete(project, issue: issue.iid))
    }

    @Test func whatHasChanged() async throws {
        let now = Int(Date.now.timeIntervalSince1970), before = try await gitlab.get(Calls.commit(project, on: "main", "chore: before \(now)", [.create("log-\(now).txt", text: "1\n")]))
        #expect(try await gitlab.get(Calls.changelog(project, version: "9.9.\(now)", from: before.id, to: "main")).words.isEmpty)
        _ = try await gitlab.get(Calls.commit(project, on: "main", "Draw the sky in tiles\n\nChangelog: added", [.update("log-\(now).txt", text: "2\n")]))
        let words = try await gitlab.get(Calls.changelog(project, version: "9.9.\(now)", from: before.id, to: "main")).words
        #expect(words.contains("Draw the sky in tiles") && !words.contains("9.9."))
        _ = try await gitlab.get(Calls.commit(project, on: "main", "chore: after \(now)", [.delete("log-\(now).txt")]))
    }

    /// What a free plan or a server without it says has to read as "there is none", not as a failure.
    @Test func whatIsNotThere() async throws {
        let path = try await gitlab.get(Calls.project(project)).pathWithNamespace
        for ask in [{ _ = try await gitlab.get(Calls.train(project, nil)) }, { _ = try await gitlab.get(Calls.protectedEnvironments(project)) }, { _ = try await gitlab.faults(path) }, { _ = try await gitlab.get(Calls.source(project)) }] as [() async throws -> Void] {
            do { try await ask() } catch Failure.notFound {} catch Failure.forbidden {}
        }
    }

    @Test func whatTheWatchAsks() async throws {
        _ = try await gitlab.get(Calls.errands())
        let beats = try await gitlab.beats(5)
        guard let beat = beats.first else { return }
        let course = try await gitlab.course(beat)
        #expect(!course.status.isEmpty && course.status == course.status.lowercased())
    }
}
