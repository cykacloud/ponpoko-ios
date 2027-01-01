import Design
import GitLabAPI
import Rounds
import SwiftUI
import Texts

/// Something the app can be told to do by name: in the palette, in search, in the menus of an iPad.
public struct Command: Identifiable {
    /// In plain English: it is looked for by these words too, whatever the app's language.
    public var id: String
    public var title: String
    public var icon: Icon
    public var color: Color
    /// The keys as a menu writes them.
    public var keys: String?
    public var run: () -> Void
    public init(_ id: String, _ title: String, _ icon: Icon, _ color: Color, keys: String? = nil, run: @escaping () -> Void) { self.id = id; self.title = title; self.icon = icon; self.color = color; self.keys = keys; self.run = run }
}

public extension [Command] {
    /// Every word typed begins some word of the command; those that begin with it come first.
    func found(by text: String) -> [Command] {
        let typed = Self.words(text)
        guard !typed.isEmpty else { return [] }
        let hits = filter { c in let own = Self.words(c.title + " " + c.id); return typed.allSatisfy { t in own.contains { $0.hasPrefix(t) } } }
        let first = hits.filter { Self.words($0.title).first?.hasPrefix(typed[0]) == true }
        return first + hits.filter { h in !first.contains { $0.id == h.id } }
    }
    private static func words(_ s: String) -> [String] { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).split { !$0.isLetter && !$0.isNumber }.map(String.init) }
}

/// What can be done from anywhere. Made when it is asked for: it depends on what is open.
public struct Told {
    var list: () -> [Command]
    public init(_ list: @escaping () -> [Command]) { self.list = list }
    public func callAsFunction() -> [Command] { list() }
}

public extension EnvironmentValues { @Entry var commands: Told? }

/// A page that was open, to come back to.
public nonisolated struct Visit: Codable, Sendable, Hashable, Identifiable {
    public var place: Place
    public var title: String
    public var id: Place { place }
}

public extension Place {
    /// What it is, for a row that names it.
    var icon: Icon {
        switch self {
        case .project: .folderFilled
        case .group, .owner: .usersGroup
        case .user, .account: .userFilled
        case .mergeRequest, .mergeRequestPart, .mergeRequests, .groupMergeRequests: .gitPullRequest
        case .issue, .issues, .groupIssues: .circleDot
        case .epic, .epics: .epic
        case .pipeline, .pipelines, .job, .findings: .rocket
        case .wiki: .wiki
        case .snippet, .snippets: .snippet
        case .board: .board
        case .milestone, .milestones: .flag
        case .train: .train
        case .desk: .desk
        case .fault, .faults: .bugReport
        case .iteration, .iterations: .iteration
        case .file, .blame, .tree: .fileCode
        case .commit, .commits, .compare: .gitCommit
        case .own(.keys): .key
        case .own(.gpg): .shieldLock
        case .own(.emails): .at
        case .digest: .stand
        default: .file
        }
    }
    var color: Color {
        switch self {
        case .project: .orange
        case .group, .owner: .brown
        case .mergeRequest, .mergeRequestPart, .mergeRequests, .groupMergeRequests: .indigo
        case .issue, .issues, .groupIssues: .green
        case .epic, .epics, .snippet, .snippets: .purple
        case .pipeline, .pipelines, .job, .findings: .teal
        case .wiki: .cyan
        case .milestone, .milestones: .red
        default: .blue
        }
    }
    /// As GitLab writes it in a text: `hoshi/planetarium!214`.
    var reference: String? {
        let home = space.flatMap { Int($0.raw) == nil ? $0.raw : nil }
        return switch self {
        case let .mergeRequest(_, n), let .mergeRequestPart(_, n, _): (home ?? "") + "!\(n)"
        case let .issue(_, n): (home ?? "") + "#\(n)"
        case let .epic(_, n): (home ?? "") + "&\(n)"
        case let .user(name): "@" + name
        default: home
        }
    }
}

public extension Session {
    static let mostVisits = 24
    /// The pages opened last, the newest first.
    var visits: [Visit] { grounds.visits ?? [] }
    func visit(_ place: Place, _ title: String) { grounds.visits = Array(([Visit(place: place, title: title)] + visits.filter { $0.place != place }).prefix(Self.mostVisits)) }
}

public extension View {
    /// Remembers this page for the way back; without a name it isn't known yet.
    func visited(_ place: Place, _ title: String?) -> some View { modifier(Visited(place: place, title: title)) }
}

private struct Visited: ViewModifier {
    @Environment(Session.self) private var session
    var place: Place
    var title: String?
    func body(content: Content) -> some View { content.onAppear(perform: keep).onChange(of: title, keep) }
    private func keep() { if let title, !title.isEmpty { session.visit(place, title) } }
}

/// Says which page is open: for the menus, and for a Mac nearby, whose Dock offers the same page in its browser.
struct Standing: ViewModifier {
    @Environment(Session.self) private var session
    var router: Router
    var place: Place?
    func body(content: Content) -> some View {
        let page = session.account.demo ? nil : place?.address(on: session.instance)
        content.onAppear { router.here = place }
            .userActivity(Door.activity, isActive: page != nil) { $0.webpageURL = page; $0.isEligibleForHandoff = true }
    }
}
