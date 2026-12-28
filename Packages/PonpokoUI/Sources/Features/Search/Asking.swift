import Foundation
import GitLabAPI
import Kit

/// The first few of everything a word finds.
struct Top {
    var projects: [Project] = [], reviews: [Brief] = [], issues: [Issue] = [], people: [User] = []
    var isEmpty: Bool { projects.isEmpty && reviews.isEmpty && issues.isEmpty && people.isEmpty }

    /// One of the lists may be switched off on a server; that is no reason to show nothing.
    static func find(_ word: String, _ gitlab: GitLab) async throws -> Top {
        async let projects = gitlab.page(Calls.projects(.all, search: word), 1, size: 4).items
        async let reviews: [MergeRequest] = gitlab.page(Calls.search(word, scope: "merge_requests"), 1, size: 4).items
        async let issues: [Issue] = gitlab.page(Calls.search(word, scope: "issues"), 1, size: 4).items
        async let people: [User] = gitlab.page(Calls.search(word, scope: "users"), 1, size: 4).items
        let first: (any Error)?
        do { _ = try await projects; first = nil } catch { first = error }
        let found = Top(projects: (try? await projects) ?? [], reviews: ((try? await reviews) ?? []).map(Brief.init), issues: (try? await issues) ?? [], people: (try? await people) ?? [])
        try Task.checkCancellation()
        if let first, found.isEmpty { throw first }
        return found
    }
}

extension Place {
    /// What was typed is itself an address, or a reference as GitLab writes them: `group/project!12`, and of the project
    /// that is open simply `!12`.
    init?(typed text: String, on instance: Instance, in home: ProjectID? = nil) {
        let word = text.trimmingCharacters(in: .whitespaces)
        if let url = URL(string: word), url.scheme?.hasPrefix("http") == true { self.init(url: url, on: instance); return }
        guard let m = word.wholeMatch(of: /([\w.\-]+(?:\/[\w.\-]+)*)?([!#&$])(\d+)/), let n = Int(m.3) else { return nil }
        let owner = m.1.map(String.init), project = owner.map { $0.contains("/") ? ProjectID(path: $0) : nil } ?? home
        switch m.2 {
        case "!": guard let project else { return nil }; self = .mergeRequest(project, n)
        case "#": guard let project else { return nil }; self = .issue(project, n)
        // an epic is a group's, and a group may be one word; a snippet may be nobody's
        case "&": guard let owner else { return nil }; self = .epic(owner, n)
        default: guard owner == nil || project != nil else { return nil }; self = .snippet(owner == nil ? nil : project, n)
        }
    }
}
