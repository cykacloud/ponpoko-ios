import Foundation
import GitLabAPI
import Texts

/// What a person has done in a while, sorted the way it is told to others.
public struct Digest: Codable, Sendable, Hashable {
    public enum Part: String, Codable, Sendable, CaseIterable { case merged, reviewed, opened, closed, commits, tags, talked }

    public enum Span: String, Sendable, CaseIterable {
        case today, before, week

        /// `before` is the last working day and all that came after it: on a Monday it begins with Friday.
        public func dates(_ now: Date = .now, _ calendar: Calendar = .current) -> DateInterval {
            let today = calendar.startOfDay(for: now)
            func back(_ days: Int, from day: Date) -> Date { calendar.startOfDay(for: calendar.date(byAdding: .day, value: -days, to: day) ?? day) }
            switch self {
            case .today: return DateInterval(start: today, end: max(now, today))
            case .before:
                var day = back(1, from: today)
                if !calendar.isDateInWeekend(today) { for _ in 0..<6 where calendar.isDateInWeekend(day) { day = back(1, from: day) } }
                return DateInterval(start: day, end: today)
            case .week: return DateInterval(start: back(6, from: today), end: max(now, today))
            }
        }
    }

    public struct Item: Codable, Sendable, Hashable, Identifiable {
        public var part: Part
        public var project: Int
        public var thing: Thing.Kind?
        public var iid: Int?
        /// A name, a branch or a tag.
        public var title: String
        /// Commits, or remarks.
        public var count: Int
        public var at: Date
        public var id: String { "\(part.rawValue) \(project) \(thing?.rawValue ?? "") \(iid.map(String.init) ?? title)" }
    }

    public var items: [Item]
    /// Where the projects are, by their numbers.
    public var paths: [Int: String]
    public init(items: [Item] = [], paths: [Int: String] = [:]) { self.items = items; self.paths = paths }

    public func items(_ part: Part) -> [Item] { items.filter { $0.part == part } }

    /// Events say each step by itself. Here a thing is named once, by the furthest it has come: what was opened and merged
    /// is merged, and remarks on what was approved belong to the review.
    public static func gather(_ events: [Event], merged: [MergeRequest] = [], in span: DateInterval) -> [Item] {
        var all: [String: Item] = [:]
        func add(_ item: Item) {
            if let old = all[item.id] { all[item.id]!.count = old.count + item.count; all[item.id]!.at = max(old.at, item.at) } else { all[item.id] = item }
        }
        for e in events where e.createdAt >= span.start && e.createdAt < span.end {
            guard let project = e.projectId else { continue }
            if let push = e.pushData {
                guard let ref = push.ref, e.actionName != "deleted" else { continue }
                if push.refType == "tag" { add(Item(part: .tags, project: project, title: ref, count: 1, at: e.createdAt)); continue }
                // what the merge button leaves is told of as a merge
                guard let n = push.commitCount, n > 0, push.commitTitle?.hasPrefix("Merge branch ") != true else { continue }
                add(Item(part: .commits, project: project, title: ref, count: n, at: e.createdAt))
                continue
            }
            // a remark has a number of its own, and names what it is about
            let type = e.note?.noteableType ?? e.targetType, iid = e.note?.noteableIid ?? e.targetIid
            let thing: Thing.Kind? = switch type { case "MergeRequest": .mergeRequest; case "Issue", "WorkItem", "Task", "Incident": .issue; default: nil }
            guard let thing, let iid else { continue }
            let part: Part? = switch e.actionName {
            case "accepted", "merged": .merged
            case "approved": .reviewed
            case "opened", "created": .opened
            case "closed": .closed
            case "commented on": .talked
            default: nil
            }
            if let part { add(Item(part: part, project: project, thing: thing, iid: iid, title: e.targetTitle ?? "", count: 1, at: e.createdAt)) }
        }
        // somebody else may have pressed the button
        for m in merged { if let at = m.mergedAt, at >= span.start, at < span.end { let item = Item(part: .merged, project: m.projectId, thing: .mergeRequest, iid: m.iid, title: m.title, count: 1, at: at); if all[item.id] == nil { add(item) } } }
        let order: [Part] = [.merged, .closed, .reviewed, .opened, .talked]
        var best: [String: Item] = [:]
        for item in all.values where item.thing != nil {
            let key = "\(item.project) \(item.thing!.rawValue) \(item.iid!)"
            if let old = best[key], order.firstIndex(of: old.part)! <= order.firstIndex(of: item.part)! { continue }
            best[key] = item
        }
        return (all.values.filter { $0.thing == nil } + best.values).sorted { ($0.at, $0.id) > ($1.at, $1.id) }
    }
}

public extension Digest.Part {
    var title: String {
        switch self { case .merged: T.digestMerged; case .reviewed: T.digestReviewed; case .opened: T.digestOpened; case .closed: T.digestClosed; case .commits: T.digestCommits; case .tags: T.digestTags; case .talked: T.digestTalked }
    }
}

public extension Digest {
    func path(_ item: Item) -> String { paths[item.project] ?? "" }
    /// `planetarium!214`: enough among colleagues.
    func reference(_ item: Item) -> String {
        let name = path(item).split(separator: "/").last.map(String.init) ?? ""
        return item.iid.map { name + (item.thing == .mergeRequest ? "!" : "#") + String($0) } ?? name
    }
    func place(_ item: Item) -> Place? {
        let project = ProjectID(path: paths[item.project] ?? String(item.project))
        return switch (item.part, item.thing, item.iid) {
        case let (_, .mergeRequest?, iid?): .mergeRequest(project, iid)
        case let (_, .issue?, iid?): .issue(project, iid)
        case (.tags, _, _): .tags(project)
        case (.commits, _, _): .commits(project, ref: item.title)
        default: nil
        }
    }

    /// For a chat or a stand-up: a heading and a list under each part.
    func text(_ heading: String, markdown: Bool, on instance: Instance) -> String {
        var parts = [markdown ? "**\(heading)**" : heading]
        for part in Part.allCases {
            let own = items(part)
            guard !own.isEmpty else { continue }
            let lines = own.map { item in
                let name = reference(item), link = place(item)?.address(on: instance)
                let source = markdown ? link.map { "[\(name)](\($0.absoluteString))" } ?? name : name
                // a branch is code, a title is words, and neither may start a list or a heading of its own
                return switch part {
                case .commits: "\(source): \(T.digestPushed(count: item.count, branch: markdown ? "`\(item.title)`" : item.title))"
                case .tags: "\(source): \(markdown ? "`\(item.title)`" : item.title)"
                default: markdown ? "\(Self.plain(item.title)) (\(source))" : "\(item.title) (\(source))"
                }
            }
            parts.append((markdown ? "_\(part.title)_" : part.title) + "\n" + lines.map { (markdown ? "- " : "• ") + $0 }.joined(separator: "\n"))
        }
        return parts.joined(separator: "\n\n")
    }
    private static func plain(_ text: String) -> String { text.replacing(/[\\`*_\[\]<>#|~]/) { "\\" + $0.output } }
}

public extension GitLab {
    /// The server knows days by its own clock and leaves out both ends of a span: it is asked for more, and what is of
    /// the person's own days is taken from that.
    @concurrent func digest(of user: Int, in span: DateInterval) async throws -> Digest {
        let from = Days.beside(Days.text(span.start), -2), to = Days.beside(Days.text(span.end), 2)
        async let events = all(Calls.events(of: user, between: from, and: to))
        async let own = try? all(Endpoint<[MergeRequest]>(.get, ["merge_requests"], query: ["scope": "created_by_me", "state": "merged", "updated_after": span.start.formatted(.iso8601)]), most: 300)
        var digest = Digest(items: Digest.gather(try await events, merged: await own ?? [], in: span))
        digest.paths = await paths(of: Set(digest.items.map(\.project)))
        return digest
    }

    /// The paths of projects by their numbers; one that isn't found is left out.
    @concurrent func paths(of ids: Set<Int>) async -> [Int: String] {
        guard !ids.isEmpty else { return [:] }
        struct Answer: Decodable, Sendable { var projects: Nodes?; struct Nodes: Decodable, Sendable { var nodes: [One?] }; struct One: Decodable, Sendable { var id: String; var fullPath: String } }
        let asked = ids.sorted().prefix(100).map { JSON.string("gid://gitlab/Project/\($0)") }
        guard let found = try? await graphQL("query Names($ids: [ID!]) { projects(ids: $ids, first: 100) { nodes { id fullPath } } }", ["ids": .list(asked)], as: Answer.self) else { return [:] }
        return Dictionary((found.projects?.nodes ?? []).compactMap { p in p.flatMap { p in p.id.split(separator: "/").last.flatMap { Int($0) }.map { ($0, p.fullPath) } } }) { a, _ in a }
    }
}
