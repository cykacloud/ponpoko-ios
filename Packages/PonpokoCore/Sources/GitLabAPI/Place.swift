import Foundation

/// Somewhere in GitLab that a link can lead to. A screen opens another only by naming its place, and a web address turns
/// into the same thing, so links in comments, to-dos and messages open inside the app.
public enum Place: Sendable, Hashable, Codable {
    case project(ProjectID)
    /// One word after the host: a person or a group, the address doesn't say which.
    case owner(String)
    case group(String)
    case user(String)
    case mergeRequest(ProjectID, Int)
    /// One of the pages of a merge request: what it changes, its commits, its pipelines.
    case mergeRequestPart(ProjectID, Int, MergeRequestPart)
    case mergeRequests(ProjectID)
    /// Those on their way into a branch one after another; without one, into every branch that takes them so.
    case train(ProjectID, branch: String?)
    case issue(ProjectID, Int)
    case issues(ProjectID)
    /// Letters from people without an account: each has become an issue.
    case desk(ProjectID)
    case groupIssues(String)
    case groupMergeRequests(String)
    /// Without a number: all the boards, or the only one.
    case board(Space, Int?)
    case milestones(Space)
    /// By its number inside the project or the group, as in addresses.
    case milestone(Space, Int)
    case iterations(Space)
    /// By its number over the whole server: that is what stands in its address.
    case iteration(Space, Int)
    /// A page of a wiki; without one, all of them.
    case wiki(Space, String?)
    /// Without a project: the person's own.
    case snippets(ProjectID?)
    case snippet(ProjectID?, Int)
    case epics(String)
    case epic(String, Int)
    case pipeline(ProjectID, Int)
    case pipelines(ProjectID)
    case job(ProjectID, Int)
    case commit(ProjectID, String)
    case commits(ProjectID, ref: String?)
    case branches(ProjectID)
    case tags(ProjectID)
    /// What `to` has over `from`; a missing side is chosen on the page.
    case compare(ProjectID, from: String?, to: String?)
    /// Who wrote each line of a file.
    case blame(ProjectID, ref: String, path: String)
    case tree(ProjectID, ref: String?, path: String)
    case file(ProjectID, ref: String, path: String, line: Int?)
    case releases(ProjectID)
    /// By its tag.
    case release(ProjectID, String)
    case environments(ProjectID)
    case environment(ProjectID, Int)
    /// What breaks in the program itself while people use it.
    case faults(ProjectID)
    case fault(ProjectID, Int)
    case packages(Space)
    case package(ProjectID, Int)
    case images(Space)
    case image(ProjectID, Int)
    case members(Space)
    /// How a project or a group is set up; without a part, the list of them.
    case manage(Space, ManagePart?)
    case hook(Space, Int)
    case runner(Space, Int)
    /// What scanners have found. Without a project or a group there is nothing to look through.
    case vulnerabilities(Space)
    case vulnerability(ProjectID, Int)
    /// What the scanners said about one pipeline: by its number inside the project.
    case findings(ProjectID, Int)
    case dependencies(Space)
    /// The tests of one pipeline.
    case tests(ProjectID, Int)
    /// Numbers of a while: pipelines, merging, deployments.
    case analytics(Space)
    /// The whole GitLab, for those who run it; without a part, how it is doing.
    case admin(AdminPart?)
    /// Somebody as an administrator sees them.
    case account(String)
    /// The person's own keys and addresses.
    case own(OwnPart)
    /// What the person has done, day by day.
    case digest
    /// GitLab's own assistant, asked about one thing or about anything.
    case duo(Duo.Subject?)
    /// What of a project was taken along: only on this device.
    case taken(ProjectID)

    /// nil for another host and for pages the app has no screen for: those open in the browser.
    public init?(url: URL, on instance: Instance) {
        guard url.host()?.lowercased() == instance.url.host()?.lowercased(), url.port == instance.url.port else { return nil }
        var parts = url.pathComponents.filter { $0 != "/" }
        let base = instance.url.pathComponents.filter { $0 != "/" }
        guard parts.starts(with: base) else { return nil }
        parts.removeFirst(base.count)
        guard let first = parts.first else { return nil }
        if first == "groups", parts.count > 1 {
            let cut = parts.firstIndex(of: "-") ?? parts.count
            guard cut > 1 else { return nil }
            let group = parts[1..<cut].joined(separator: "/"), rest = Array(parts.dropFirst(cut + 1))
            guard let what = rest.first else { self = .group(group); return }
            switch what {
            case "issues" where rest.count == 1, "work_items" where rest.count == 1: self = .groupIssues(group)
            case "merge_requests" where rest.count == 1: self = .groupMergeRequests(group)
            case "epics" where rest.count == 1: self = .epics(group)
            // what a group has for itself in the new lists is an epic
            case "epics", "work_items": guard let n = Int(rest[1]) else { return nil }; self = .epic(group, n)
            default: guard let shared = Self.shared(.group(group), rest, url.fragment()) else { return nil }; self = shared
            }
            return
        }
        if first == "snippets" || first == "-" && parts.dropFirst().first == "snippets" {
            let rest = parts.drop { $0 == "-" }.dropFirst()
            guard let word = rest.first else { self = .snippets(nil); return }
            guard let n = Int(word), rest.count == 1 else { return nil }
            self = .snippet(nil, n)
            return
        }
        if let part = OwnPart(web: parts) { self = .own(part); return }
        if first == "users", parts.count == 2 { self = .user(parts[1]); return }
        if first == "admin" { guard let place = Self.admin(Array(parts.dropFirst())) else { return nil }; self = place; return }
        guard !Self.pages.contains(first) else { return nil }

        guard let dash = parts.firstIndex(of: "-") else {
            // two pages of a project have no dash before them
            if parts.count > 2, parts.last == "edit" { self = .manage(.project(ProjectID(path: parts.dropLast().joined(separator: "/"))), url.fragment() == "js-shared-permissions" ? .features : .general); return }
            if let cut = parts.firstIndex(of: "container_registry"), cut > 1 {
                let project = ProjectID(path: parts[..<cut].joined(separator: "/"))
                self = cut + 1 < parts.count ? Int(parts[cut + 1]).map { .image(project, $0) } ?? .images(.project(project)) : .images(.project(project))
                return
            }
            self = parts.count == 1 ? .owner(first) : .project(ProjectID(path: parts.joined(separator: "/")))
            return
        }
        let project = ProjectID(path: parts[..<dash].joined(separator: "/"))
        let rest = Array(parts[(dash + 1)...])
        guard dash > 1, let what = rest.first else { return nil }
        let number = rest.count > 1 ? Int(rest[1]) : nil
        switch what {
        case "merge_requests" where rest.count == 1: self = .mergeRequests(project)
        case "issues" where rest.count == 1: self = .issues(project)
        case "pipelines" where rest.count == 1: self = .pipelines(project)
        case "pipelines" where rest[1] == "charts": self = .analytics(.project(project))
        case "branches": self = .branches(project)
        case "tags" where rest.count == 1: self = .tags(project)
        case "compare" where rest.count == 1: self = .compare(project, from: nil, to: nil)
        case "compare":
            let sides = rest.dropFirst().joined(separator: "/").components(separatedBy: "...")
            guard sides.count == 2 else { return nil }
            self = .compare(project, from: sides[0], to: sides[1])
        case "blame" where rest.count > 2: self = .blame(project, ref: rest[1], path: rest.dropFirst(2).joined(separator: "/"))
        case "commits": self = .commits(project, ref: rest.count > 1 ? rest.dropFirst().joined(separator: "/") : nil)
        case "commit" where rest.count > 1: self = .commit(project, rest[1])
        case "tree" where rest.count > 1: self = .tree(project, ref: rest[1], path: rest.dropFirst(2).joined(separator: "/"))
        case "blob" where rest.count > 2, "raw" where rest.count > 2:
            let line = url.fragment()?.wholeMatch(of: /L(\d+)(-\d+)?/).flatMap { Int($0.1) }
            self = .file(project, ref: rest[1], path: rest.dropFirst(2).joined(separator: "/"), line: line)
        case "merge_requests":
            guard let number else { return nil }
            // `#note_12` under the changes is a comment, and those are read on the first page
            let part = rest.count > 2 && url.fragment()?.hasPrefix("note_") != true ? MergeRequestPart(rawValue: rest[2]).flatMap { $0 == .owners ? nil : $0 } : nil
            self = part.map { .mergeRequestPart(project, number, $0) } ?? .mergeRequest(project, number)
        case "issues" where rest[1] == "service_desk": self = .desk(project)
        case "issues", "work_items": guard let number else { return nil }; self = .issue(project, number)
        case "merge_trains": self = .train(project, branch: URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "target_branch" }?.value)
        case "error_tracking": self = number.map { .fault(project, $0) } ?? .faults(project)
        case "pipelines": guard let number else { return nil }; self = rest.last == "test_report" ? .tests(project, number) : .pipeline(project, number)
        case "jobs": guard let number else { return nil }; self = .job(project, number)
        case "releases" where rest.count == 1: self = .releases(project)
        // a tag may have slashes in its name; `/evidences` and `/downloads` after it are files
        case "releases" where !["permalink"].contains(rest[1]) && !rest.contains("downloads") && !rest.contains("evidences"): self = .release(project, rest.dropFirst().filter { $0 != "edit" }.joined(separator: "/"))
        case "environments" where rest.count == 1: self = .environments(project)
        case "environments": guard let number else { return nil }; self = .environment(project, number)
        case "packages" where rest.count > 1: guard let number else { return nil }; self = .package(project, number)
        case "container_registry" where rest.count > 1: guard let number else { return nil }; self = .image(project, number)
        case "pipeline_schedules": self = .manage(.project(project), .schedules)
        case "feature_flags": self = .manage(.project(project), .flags)
        case "terraform": self = .manage(.project(project), .terraform)
        case "pages": self = .manage(.project(project), .pages)
        case "snippets" where rest.count == 1: self = .snippets(project)
        case "snippets" where rest.count == 2: guard let number else { return nil }; self = .snippet(project, number)
        default: guard let shared = Self.shared(.project(project), rest, url.fragment()) else { return nil }; self = shared
        }
    }

    private static func admin(_ rest: [String]) -> Place? {
        let number = rest.count > 1 ? Int(rest[1]) : nil
        switch rest.first {
        case nil: return .admin(nil)
        case "users" where rest.count > 1: return rest[1] == "new" ? .admin(.users) : .account(rest[1])
        case "runners": return number.map { .runner(.instance, $0) } ?? .manage(.instance, .runners)
        case "hooks": return number.map { .hook(.instance, $0) } ?? .manage(.instance, .hooks)
        case "application_settings": return rest.dropFirst().first == "ci_cd" ? .manage(.instance, .variables) : rest.dropFirst().first == "appearance" ? .admin(.appearance) : .admin(.settings)
        case "background_jobs", "background_migrations", "sidekiq": return .admin(.background)
        case "broadcast_messages": return .admin(.announcements)
        case "audit_logs": return .admin(.audit)
        case let word?: return AdminPart(rawValue: word).map { .admin($0) }
        }
    }

    /// Pages that a project and a group both have.
    private static func shared(_ space: Space, _ rest: [String], _ fragment: String?) -> Place? {
        let number = rest.count > 1 ? Int(rest[1]) : nil
        let what = rest.first
        switch what {
        case "boards": return rest.count == 1 ? .board(space, nil) : number.map { .board(space, $0) }
        case "milestones": return rest.count == 1 ? .milestones(space) : number.map { .milestone(space, $0) }
        // a cadence is only a name over its iterations; `inherited` is one of a group, seen from its project
        case "iterations", "cadences": return rest.count == 1 || rest.count == 2 && what == "cadences" ? .iterations(space) : rest.last { Int($0) != nil }.flatMap { Int($0) }.map { .iteration(space, $0) } ?? .iterations(space)
        case "wikis":
            guard rest.count > 1, rest[1] != "pages" else { return .wiki(space, nil) }
            return ["uploads", "-"].contains(rest[1]) || rest.last == "history" ? nil : .wiki(space, rest.dropFirst().joined(separator: "/"))
        case "packages" where rest.count == 1: return .packages(space)
        case "container_registry" where rest.count == 1, "container_registries" where rest.count == 1: return .images(space)
        case "project_members", "group_members": return .members(space)
        case "security" where rest.count > 2 && rest[1] == "vulnerabilities": return space.project.flatMap { p in Int(rest[2]).map { .vulnerability(p, $0) } }
        case "security" where rest.count > 1 && ["vulnerabilities", "vulnerability_report", "dashboard"].contains(rest[1]): return .vulnerabilities(space)
        case "dependencies": return .dependencies(space)
        case "analytics", "value_stream_analytics", "contribution_analytics": return .analytics(space)
        case "graphs" where rest.last == "charts": return .analytics(space)
        case "hooks": return number.map { .hook(space, $0) } ?? .manage(space, .hooks)
        case "runners": return number.map { .runner(space, $0) } ?? .manage(space, .runners)
        case "edit": return .manage(space, fragment == "js-shared-permissions" ? .features : .general)
        case "settings":
            switch rest.count > 1 ? rest[1] : "" {
            // one page of the web is several screens here, and the part of it that is meant comes after `#`
            case "ci_cd": return .manage(space, ["js-general-pipeline-settings": .ci, "js-pipeline-triggers": .triggers, "js-runners-settings": .runners, "js-deploy-freeze-settings": .freezes, "js-protected-environments-settings": .environments][fragment ?? ""] ?? .variables)
            case "repository": return .manage(space, space.isGroup ? .deployTokens : ["js-protected-tags-settings": .tags, "js-deploy-tokens": .deployTokens, "js-deploy-keys-settings": .deployKeys, "js-push-remote-settings": .mirrors][fragment ?? ""] ?? .branches)
            case "access_tokens": return .manage(space, .accessTokens)
            case "merge_requests": return .manage(space, .merging)
            default: return .manage(space, nil)
            }
        default: return nil
        }
    }

    private static let pages: Set<String> = ["-", "admin", "api", "assets", "dashboard", "explore", "help", "import", "oauth", "profile", "projects", "public", "search", "uploads", "users", "groups", "v2", "robots.txt"]

    /// A branch may have slashes in its name, and an address doesn't say where it ends: the readings after the first one.
    public var otherReadings: [Place] {
        func splits(_ ref: String, _ path: String) -> [(String, String)] {
            let words = path.split(separator: "/").map(String.init)
            return (1..<max(2, min(words.count + 1, 6))).compactMap { n in
                n <= words.count ? (([ref] + words.prefix(n)).joined(separator: "/"), words.dropFirst(n).joined(separator: "/")) : nil
            }
        }
        return switch self {
        case let .file(p, ref, path, line): splits(ref, path).filter { !$0.1.isEmpty }.map { .file(p, ref: $0.0, path: $0.1, line: line) }
        case let .blame(p, ref, path): splits(ref, path).filter { !$0.1.isEmpty }.map { .blame(p, ref: $0.0, path: $0.1) }
        case let .tree(p, ref?, path): splits(ref, path).map { .tree(p, ref: $0.0, path: $0.1) }
        default: []
        }
    }
}

/// What there is to run in a GitLab of one's own. Variables, hooks and runners are the same screens as a project's.
public enum AdminPart: String, Sendable, Hashable, Codable, CaseIterable {
    case users, projects, groups, settings, appearance, announcements, applications, background, audit
    /// The page of the web with the same.
    public var address: String {
        switch self {
        case .settings: "application_settings/general"
        case .appearance: "application_settings/appearance"
        case .announcements: "broadcast_messages"
        case .background: "background_jobs"
        case .audit: "audit_logs"
        default: rawValue
        }
    }
}

/// The parts of what a project and a group are set up with.
public enum ManagePart: String, Sendable, Hashable, Codable, CaseIterable {
    case general, features, merging, ci, variables, schedules, triggers, runners, branches, tags, hooks, deployKeys, deployTokens, accessTokens, flags, terraform, pages, freezes, environments, mirrors
    /// The page of the web with the same.
    public func address(_ space: Space) -> String {
        if space == .instance { return self == .variables ? "application_settings/ci_cd" : rawValue }
        return switch self {
        case .general, .features: space.isGroup ? "-/edit" : "edit"
        case .merging: "-/settings/merge_requests"
        case .ci, .variables, .triggers, .freezes, .environments: "-/settings/ci_cd"
        case .runners: space.isGroup ? "-/runners" : "-/settings/ci_cd"
        case .schedules: "-/pipeline_schedules"
        case .branches, .tags, .deployKeys, .deployTokens, .mirrors: "-/settings/repository"
        case .hooks: "-/hooks"
        case .accessTokens: "-/settings/access_tokens"
        case .flags: "-/feature_flags"
        case .terraform: "-/terraform"
        case .pages: "-/pages"
        }
    }
}

public enum MergeRequestPart: String, Sendable, Hashable, Codable, CaseIterable { case changes = "diffs", commits, pipelines, conflicts, owners }

public extension Instance {
    /// GraphQL gives addresses of pictures from the root of the host, REST whole ones.
    func resolve(_ address: String?) -> URL? {
        guard let address, !address.isEmpty else { return nil }
        return URL(string: address, relativeTo: url)?.absoluteURL
    }

    /// The page of a project or anything under it.
    func page(_ project: ProjectID, _ rest: String = "") -> URL { url.appending(path: project.raw).appending(path: rest) }
    func page(_ space: Space, _ rest: String = "") -> URL { url.appending(path: space.isGroup ? "groups/" + space.raw : space == .instance ? "admin" : space.raw).appending(path: rest) }
}
