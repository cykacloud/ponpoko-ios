import Foundation
import GitLabAPI
import Observation
import Vault

/// The names answers are kept under, in one place: what is taken along has to be found by the screens that ask for it.
public nonisolated enum Asked {
    public static func issues(_ space: Space, _ state: String) -> String { "issues \(space.key) \(state)" }
    public static func reviews(_ space: Space, _ state: String) -> String { "reviews \(space.key) \(state)" }
    public static func issue(_ p: ProjectID, _ iid: Int) -> String { "issue \(p.raw)#\(iid)" }
    public static func around(_ p: ProjectID, _ iid: Int) -> String { "around \(p.raw)#\(iid)" }
    public static func review(_ p: ProjectID, _ iid: Int) -> String { "mr \(p.raw)!\(iid)" }
    public static func changes(_ p: ProjectID, _ iid: Int, _ sha: String?) -> String { "diffs \(p.raw)!\(iid) \(sha ?? "")" }
    public static func commits(_ p: ProjectID, _ iid: Int) -> String { "commits \(p.raw)!\(iid)" }
    public static func talk(_ subject: Calls.Subject) -> String {
        switch subject { case let .mergeRequest(p, n): "talk \(p.raw)!\(n)"; case let .issue(p, n): "talk \(p.raw)#\(n)"; case let .epic(g, _, n): "talk \(g)&\(n)" }
    }

    /// The project a name speaks of: the word after the first, up to the number.
    static func project(in key: String) -> Substring? { key.split(separator: " ", maxSplits: 2).dropFirst().first?.prefix { $0 != "#" && $0 != "!" } }
}

/// What stands around an issue; any of it may be missing on a server.
public nonisolated struct Around: Codable, Sendable { public var family: Family?; public var links: [LinkedIssue]; public var reviews: [MergeRequest]; public var standing: GitLabAPI.Standing? }
/// A merge request with everything its first page shows.
public nonisolated struct Reviewed: Codable, Sendable { public var mr: MergeRequest; public var approvals: Approvals?; public var pipelines: [Pipeline]
    /// Everybody on the way into the same branch, when it takes them one after another.
    public var train: [TrainCar]?
    /// Its place among them.
    public var car: (place: Int, car: TrainCar)? { train?.firstIndex { $0.mergeRequest.id == mr.id }.map { ($0 + 1, train![$0]) } }
}

/// What a server may not have, or may choke on, is left out. Without the server itself there is nothing to leave out of.
nonisolated func ifThere<A: Sendable>(_ ask: () async throws -> A) async throws -> A? {
    do { return try await ask() } catch let failure as Failure {
        switch failure { case .offline, .signedOut, .busy: throw failure; default: return nil }
    }
}

public extension GitLab {
    nonisolated func around(_ project: ProjectID, _ path: String, _ iid: Int, paid: Bool) async throws -> Around {
        async let family = ifThere { try await self.family(path, iid) }
        async let links = ifThere { try await self.get(Calls.links(project, issue: iid)) }
        async let reviews = ifThere { try await self.get(Calls.mergeRequests(project, issue: iid)) }
        async let standing = paid ? ifThere { try await self.standing(path, iid) } : nil
        return try await Around(family: family, links: links ?? [], reviews: reviews ?? [], standing: standing)
    }

    /// `labels` are asked for when nobody has them yet, and a train only where there are trains.
    nonisolated func whole(_ project: ProjectID, _ iid: Int, labels: [Label]? = nil, trains: Bool = false) async throws -> Reviewed {
        async let mr = get(Calls.mergeRequest(project, iid))
        async let approvals = try? get(Calls.approvals(project, iid))
        async let pipelines = try? page(Calls.pipelines(project, mr: iid)).items
        async let asked = labels == nil ? try? all(Calls.labels(project)) : labels
        var one = try await mr
        // the answer about one merge request names its labels without their colours
        if let known = await asked { one.labels = one.labels?.map { l in known.first { $0.name == l.name } ?? l } }
        let train = trains && one.state == "opened" ? try? await page(Calls.train(project, one.targetBranch), size: 100).items : nil
        return Reviewed(mr: one, approvals: await approvals, pipelines: await pipelines ?? [], train: train)
    }
}

/// Projects taken along: the files of a branch, and the issues and merge requests that are open.
@Observable
public final class Offline {
    /// How far a project on its way here has come; there is nothing to count while its files are loading.
    public struct Way: Hashable, Sendable { public var done = 0; public var all = 0 }

    /// The most that comes along, those changed last.
    public nonisolated static let mostIssues = 50, mostReviews = 30

    public private(set) var copies: [Library.Copy]
    public private(set) var coming: [String: Way] = [:]
    @ObservationIgnored private let library: Library?
    @ObservationIgnored private let gitlab: GitLab
    @ObservationIgnored private let account: Account
    @ObservationIgnored private var opened: [String: (Library.Copy, Archive)] = [:]
    @ObservationIgnored private var said: [String: (Library.Copy, Cache)] = [:]

    init(_ library: Library?, _ gitlab: GitLab, _ account: Account) { self.library = library; self.gitlab = gitlab; self.account = account; copies = library?.copies() ?? [] }

    public func copy(of project: String) -> Library.Copy? { copies.first { $0.project == project } }
    public func copy(of project: ProjectID) -> Library.Copy? { copies.first { $0.project == project.raw || $0.number.map(String.init) == project.raw } }

    /// `ref` nil: whichever is kept.
    public func archive(_ project: String, ref: String?) -> (Library.Copy, Archive)? {
        guard let copy = copy(of: project), ref == nil || ref == copy.ref || ref == copy.sha else { return nil }
        if let known = opened[project], known.0 == copy { return known }
        guard let archive = library?.open(copy) else { return nil }
        opened[project] = (copy, archive)
        return (copy, archive)
    }

    /// Where an answer may be, and under what name: everything here lies under the project's path, and a screen may know only its number.
    func answers(to key: String) -> (Cache, String)? {
        guard !copies.isEmpty, let word = Asked.project(in: key), let copy = copy(of: ProjectID(path: String(word))), let answers = answers(of: copy) else { return nil }
        return (answers, word == copy.project ? key : key.replacingCharacters(in: word.startIndex..<word.endIndex, with: copy.project))
    }

    private func answers(of copy: Library.Copy) -> Cache? {
        if let known = said[copy.project], known.0 == copy { return known.1 }
        guard let answers = library?.answers(copy) else { return nil }
        said[copy.project] = (copy, answers)
        return answers
    }

    // MARK: taking

    public func take(_ project: String, ref: String) async throws {
        guard let library, coming[project] == nil else { return }
        coming[project] = Way()
        defer { coming[project] = nil }
        let file = try await gitlab.file(Calls.archive(ProjectID(path: project), ref: ref))
        do { copies = try await Self.keep(library, file, project, ref) } catch { throw Failure.unreadable("\(error)") }
        opened[project] = nil
        guard let bag = library.bag() else { return }
        do {
            let suitcase = Suitcase(gitlab: gitlab, answers: bag.answers, account: account.id, project: project, paid: account.server.enterprise)
            let number = try await gitlab.get(Calls.project(suitcase.id)).id
            let (issues, reviews) = try await suitcase.fill { [weak self] in self?.coming[project] = Way(done: $0, all: $1) }
            copies = try library.pack(bag, into: project, number: number, issues: issues, reviews: reviews)
            said[project] = nil
        } catch { library.drop(bag); throw error }
    }
    @concurrent private static func keep(_ library: Library, _ file: URL, _ project: String, _ ref: String) async throws -> [Library.Copy] { try library.keep(file, project: project, ref: ref) }

    public func remove(_ copy: Library.Copy) { (opened[copy.project], said[copy.project]) = (nil, nil); copies = library?.remove(copy) ?? [] }
}

/// Asks for everything the pages of open issues and merge requests ask for, a few at a time.
nonisolated struct Suitcase: Sendable {
    var gitlab: GitLab
    var answers: Cache
    var account: UUID
    var project: String
    var paid: Bool
    var id: ProjectID { ProjectID(path: project) }

    private func keep(_ value: some Encodable & Sendable, as key: String) async { if let data = try? JSONEncoder().encode(value) { await answers.keep(data, as: key, of: account) } }

    @concurrent func fill(_ step: @escaping @MainActor @Sendable (Int, Int) -> Void) async throws -> (issues: Int, reviews: Int) {
        // a project may have either switched off
        let issues = try await ifThere { try await gitlab.page(Calls.issues(in: .project(id), IssueFilter()), size: Offline.mostIssues).items } ?? []
        let reviews = try await ifThere { try await briefs() } ?? []
        await keep(Slice(issues), as: Asked.issues(.project(id), "opened"))
        await keep(Slice(reviews), as: Asked.reviews(.project(id), "opened"))
        let labels = reviews.isEmpty ? [] : try await ifThere { try await gitlab.all(Calls.labels(id)) } ?? []

        let all = issues.count + reviews.count
        await step(0, all)
        try await withThrowingTaskGroup(of: Void.self) { group in
            var works = (issues.map { issue in { @Sendable in try await take(issue) } } + reviews.map { brief in { @Sendable in try await take(brief.iid, labels) } }).makeIterator()
            for _ in 0..<4 { if let work = works.next() { group.addTask { try await work() } } }
            var done = 0
            while try await group.next() != nil {
                done += 1
                await step(done, all)
                if let work = works.next() { group.addTask { try await work() } }
            }
        }
        return (issues.count, reviews.count)
    }

    private func briefs() async throws -> [Brief] {
        var found: [Brief] = [], after: String?
        repeat {
            let page = try await gitlab.mergeRequests(in: project, state: "opened", after: after)
            found += page.items
            after = page.next
        } while after != nil && found.count < Offline.mostReviews
        return Array(found.prefix(Offline.mostReviews))
    }

    private func take(_ issue: Issue) async throws {
        await keep(issue, as: Asked.issue(id, issue.iid))
        async let around = gitlab.around(id, project, issue.iid, paid: paid)
        try await talk(.issue(id, issue.iid))
        try await keep(around, as: Asked.around(id, issue.iid))
    }

    private func take(_ iid: Int, _ labels: [Label]) async throws {
        guard let whole = try await ifThere({ try await gitlab.whole(id, iid, labels: labels) }) else { return }
        await keep(whole, as: Asked.review(id, iid))
        async let commits = ifThere { try await gitlab.all(Calls.commits(id, mr: iid)) }
        async let changes = ifThere { try await gitlab.changes(id, iid) }
        try await talk(.mergeRequest(id, iid))
        if let commits = try await commits { await keep(commits, as: Asked.commits(id, iid)) }
        if let changes = try await changes { await keep(changes, as: Asked.changes(id, iid, whole.mr.sha)) }
    }

    private func talk(_ subject: Calls.Subject) async throws {
        if let said = try await ifThere({ try await gitlab.all(Calls.discussions(subject)) }) { await keep(said, as: Asked.talk(subject)) }
    }
}
