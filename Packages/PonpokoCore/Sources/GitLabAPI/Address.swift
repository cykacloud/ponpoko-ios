import Foundation

public extension Place {
    /// The page of the web with the same. nil when the project is known only by its number: an address needs its path.
    func address(on instance: Instance) -> URL? {
        func page(_ p: ProjectID, _ rest: String = "", _ fragment: String? = nil) -> URL? {
            guard Int(p.raw) == nil, !p.raw.isEmpty else { return nil }
            return Self.with(fragment, rest.isEmpty ? instance.url.appending(path: p.raw) : instance.page(p, rest))
        }
        func page(_ s: Space, _ rest: String) -> URL? { if let p = s.project { page(p, rest) } else { instance.page(s, rest) } }
        return switch self {
        case let .project(p): page(p)
        case let .owner(name), let .user(name): instance.url.appending(path: name)
        case let .group(path): instance.url.appending(path: "groups/" + path)
        case let .mergeRequest(p, iid): page(p, "-/merge_requests/\(iid)")
        // the web shows them on the page itself
        case let .mergeRequestPart(p, iid, .owners): page(p, "-/merge_requests/\(iid)")
        case let .mergeRequestPart(p, iid, part): page(p, "-/merge_requests/\(iid)/\(part.rawValue)")
        case let .mergeRequests(p): page(p, "-/merge_requests")
        case let .train(p, branch): branch.flatMap { b in page(p, "-/merge_trains").map { $0.appending(queryItems: [URLQueryItem(name: "target_branch", value: b)]) } } ?? page(p, "-/merge_trains")
        case let .issue(p, iid): page(p, "-/issues/\(iid)")
        case let .desk(p): page(p, "-/issues/service_desk")
        case let .faults(p): page(p, "-/error_tracking")
        case let .fault(p, id): page(p, "-/error_tracking/\(id)/details")
        case let .issues(p): page(p, "-/issues")
        case let .groupIssues(g): instance.page(.group(g), "-/issues")
        case let .groupMergeRequests(g): instance.page(.group(g), "-/merge_requests")
        case let .board(s, id): page(s, id.map { "-/boards/\($0)" } ?? "-/boards")
        case let .milestones(s): page(s, "-/milestones")
        case let .milestone(s, iid): page(s, "-/milestones/\(iid)")
        case let .iterations(s): page(s, "-/cadences")
        case let .iteration(s, id): page(s, "-/iterations/\(id)")
        case let .wiki(s, slug): page(s, slug.map { "-/wikis/" + $0 } ?? "-/wikis")
        case let .snippets(p): if let p { page(p, "-/snippets") } else { instance.url.appending(path: "dashboard/snippets") }
        case let .snippet(p, id): if let p { page(p, "-/snippets/\(id)") } else { instance.url.appending(path: "-/snippets/\(id)") }
        case let .epics(g): instance.page(.group(g), "-/epics")
        case let .epic(g, iid): instance.page(.group(g), "-/epics/\(iid)")
        case let .pipeline(p, id): page(p, "-/pipelines/\(id)")
        case let .tests(p, id): page(p, "-/pipelines/\(id)/test_report")
        case let .pipelines(p): page(p, "-/pipelines")
        case let .job(p, id): page(p, "-/jobs/\(id)")
        case let .commit(p, sha): page(p, "-/commit/" + sha)
        case let .commits(p, ref): page(p, "-/commits" + (ref.map { "/" + $0 } ?? ""))
        case let .branches(p): page(p, "-/branches")
        case let .tags(p): page(p, "-/tags")
        case let .compare(p, from, to): page(p, "-/compare" + (from.flatMap { f in to.map { "/\(f)...\($0)" } } ?? ""))
        case let .blame(p, ref, path): page(p, "-/blame/\(ref)/\(path)")
        case let .tree(p, ref, path): page(p, "-/tree/\(ref ?? "HEAD")" + (path.isEmpty ? "" : "/" + path))
        case let .file(p, ref, path, line): page(p, "-/blob/\(ref)/\(path)", line.map { "L\($0)" })
        case let .releases(p): page(p, "-/releases")
        case let .release(p, tag): page(p, "-/releases/" + tag)
        case let .environments(p): page(p, "-/environments")
        case let .environment(p, id): page(p, "-/environments/\(id)")
        case let .packages(s): page(s, "-/packages")
        case let .package(p, id): page(p, "-/packages/\(id)")
        case let .images(s): page(s, s.isGroup ? "-/container_registries" : "container_registry")
        case let .image(p, id): page(p, "container_registry/\(id)")
        case let .members(s): page(s, s.isGroup ? "-/group_members" : "-/project_members")
        case let .manage(s, part): page(s, part?.address(s) ?? (s.isGroup ? "-/edit" : "edit"))
        case let .hook(s, id): page(s, s == .instance ? "hooks/\(id)/edit" : "-/hooks/\(id)/edit")
        case let .runner(s, id): page(s, s == .instance ? "runners/\(id)" : "-/runners/\(id)")
        case let .vulnerabilities(s): page(s, s.isGroup ? "-/security/vulnerabilities" : "-/security/vulnerability_report")
        case let .vulnerability(p, id): page(p, "-/security/vulnerabilities/\(id)")
        case let .dependencies(s): page(s, "-/dependencies")
        case let .analytics(s): page(s, s.isGroup ? "-/analytics/dashboards" : "-/pipelines/charts")
        case let .admin(part): instance.page(.instance, part?.address ?? "")
        case let .account(name): instance.page(.instance, "users/" + name)
        case let .own(part): instance.url.appending(path: part.address)
        // the web counts pipelines over the whole server, and this place holds a project's own number
        case .duo, .digest, .findings, .taken: nil
        }
    }

    private static func with(_ fragment: String?, _ url: URL) -> URL {
        guard let fragment, var c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        c.fragment = fragment
        return c.url ?? url
    }

    /// Whose it is.
    var space: Space? {
        switch self {
        case let .project(p), let .taken(p), let .mergeRequest(p, _), let .mergeRequestPart(p, _, _), let .mergeRequests(p), let .train(p, _), let .issue(p, _), let .issues(p), let .desk(p), let .faults(p), let .fault(p, _), let .pipeline(p, _), let .pipelines(p), let .job(p, _), let .commit(p, _), let .commits(p, _), let .branches(p), let .tags(p), let .compare(p, _, _), let .blame(p, _, _), let .tree(p, _, _), let .file(p, _, _, _), let .releases(p), let .release(p, _), let .environments(p), let .environment(p, _), let .package(p, _), let .image(p, _), let .vulnerability(p, _), let .findings(p, _), let .tests(p, _): .project(p)
        case let .snippets(p), let .snippet(p, _): p.map(Space.project)
        case let .group(g), let .groupIssues(g), let .groupMergeRequests(g), let .epics(g), let .epic(g, _): .group(g)
        case let .board(s, _), let .milestones(s), let .milestone(s, _), let .iterations(s), let .iteration(s, _), let .wiki(s, _), let .packages(s), let .images(s), let .members(s), let .manage(s, _), let .hook(s, _), let .runner(s, _), let .vulnerabilities(s), let .dependencies(s), let .analytics(s): s
        case .admin, .account: .instance
        case .owner, .user, .own, .digest, .duo: nil
        }
    }
}
