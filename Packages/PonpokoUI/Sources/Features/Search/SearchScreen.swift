import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// Search over the whole instance; a pasted link or `group/project!12` opens at once.
public struct SearchScreen: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    @Environment(\.commands) private var commands
    @State private var text = ""
    @State private var asked = ""
    @State private var scope = Scope.top
    @State private var projects = Pages<Project>()
    @State private var reviews = Pages<Brief>()
    @State private var issues = Pages<Issue>()
    @State private var people = Pages<User>()
    @State private var code = Pages<FoundCode>()
    @State private var top: Top?
    @State private var topFailure: Failure?
    @State private var mine = Loaded<[Project]>()
    @AppStorage("recent searches") private var recentText = ""

    enum Scope: Hashable { case top, projects, reviews, issues, code, people }

    public init() {}

    private var recent: [String] { recentText.split(separator: "\n").map(String.init) }
    private struct Key: Hashable { var text: String; var scope: Scope }

    public var body: some View {
        Feed {
            if let place = direct {
                Button { router.open(place) } label: { TileLabel(T.searchOpen(what: text), .arrowRight, .blue) }
            }
            let told = (commands?() ?? []).found(by: text).prefix(3)
            if !told.isEmpty { Section { ForEach(told) { c in Button(action: c.run) { TileLabel(c.title, c.icon, c.color) } } } header: { Text(T.menuCommands) } }
            if asked.isEmpty { suggestions } else {
                switch scope {
                case .top: best
                case .projects: results(projects) { ProjectRow($0) }
                case .reviews: results(reviews) { BriefRow($0) }
                case .issues: results(issues) { IssueRow($0) }
                case .people: results(people) { PersonRow(user: $0) }
                case .code: results(code) { FoundRow($0) }
                }
            }
        }
        .searchable(text: $text, prompt: T.searchPrompt)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .onSubmit(of: .search) { if let direct { router.open(direct) } else { asked = text; remember(text) } }
        .topBar {
            if !asked.isEmpty { Categories($scope, [.init(.top, T.commonAll, .search, .gray), .init(.projects, T.projectsTitle, .folders, .orange), .init(.reviews, T.reviewsTab, .gitPullRequest, .indigo), .init(.issues, T.issuesTitle, .circleDot, .green), .init(.code, T.commonCode, .code, .teal), .init(.people, T.searchPeople, .userFilled, .blue)]) }
        }
        .screen(T.searchTitle, large: true)
        .task(id: text) {
            let word = text.trimmingCharacters(in: .whitespaces)
            // GitLab looks for three letters at least
            guard word.count > 2 || word.isEmpty else { return }
            if !word.isEmpty { guard (try? await Task.sleep(for: .milliseconds(400))) != nil else { return } }
            asked = word
        }
        .task(id: Key(text: asked, scope: scope)) { await load() }
        .task { await mine.load("search projects", session) { try await $0.page(Calls.projects(.mine), 1, size: 6).items } }
    }

    private var direct: Place? { Place(typed: text, on: session.instance) }

    /// Before anything is typed: what was looked for, and where the person works.
    @ViewBuilder private var suggestions: some View {
        if !recent.isEmpty {
            Section {
                ForEach(recent, id: \.self) { r in Button { text = r; asked = r } label: { Label(r, .history).foregroundStyle(.primary, .secondary) } }
                    .onDelete { i in var list = recent; list.remove(atOffsets: i); recentText = list.joined(separator: "\n") }
            } header: { HStack { Text(T.searchRecent); Spacer(); Button(T.searchForget) { withAnimation { recentText = "" } }.font(.subheadline) } }
        }
        if !session.visits.isEmpty { Section { ForEach(session.visits.prefix(5)) { v in PlaceLink(v.place, web: v.place.address(on: session.instance)) { VisitLabel(visit: v) } } } header: { Text(T.menuRecent) } }
        if let projects = mine.value, !projects.isEmpty { Section { ForEach(projects) { ProjectRow($0) } } header: { Text(T.projectsTitle) } } else if recent.isEmpty, session.visits.isEmpty { Blank(.search, T.searchHint, T.searchHintText) }
    }

    @ViewBuilder private var best: some View {
        if let top {
            few(T.projectsTitle, .projects, top.projects) { ProjectRow($0) }
            few(T.reviewsTitle, .reviews, top.reviews) { BriefRow($0) }
            few(T.issuesTitle, .issues, top.issues) { IssueRow($0) }
            few(T.searchPeople, .people, top.people) { PersonRow(user: $0) }
            if top.isEmpty { Blank(.moodEmpty, T.searchNothing) }
        } else if let topFailure { Trouble(topFailure, retry: load) } else { ProgressView().frame(maxWidth: .infinity).padding(.vertical, 40).listRowSeparator(.hidden) }
    }
    @ViewBuilder private func few<Item: Identifiable, Row: View>(_ title: String, _ to: Scope, _ items: [Item], @ViewBuilder row: @escaping (Item) -> Row) -> some View {
        if !items.isEmpty {
            Section { ForEach(items.prefix(3), content: row) } header: {
                HStack { Text(title); Spacer(); if items.count > 3 { Button(T.searchMore) { withAnimation(.snappy) { scope = to } }.font(.subheadline) } }
            }
        }
    }

    @ViewBuilder private func results<Item: Codable & Sendable & Identifiable, Row: View>(_ pages: Pages<Item>, @ViewBuilder row: @escaping (Item) -> Row) -> some View where Item.ID: Sendable {
        ForEach(pages.items, content: row)
        if scope == .code, pages.items.isEmpty, pages.failure != nil, !pages.busy { Blank(.code, T.searchCodeOff, T.searchCodeOffText) } else {
            ListEnd(pages, retry: load) { Blank(.moodEmpty, T.searchNothing) }
        }
    }

    private func remember(_ word: String) {
        guard word.count > 2 else { return }
        recentText = ([word] + recent.filter { $0 != word }).prefix(8).joined(separator: "\n")
    }

    private func load() async {
        let word = asked
        guard !word.isEmpty else { return }
        switch scope {
        case .top: await findTop(word)
        case .projects: await find(projects) { try await Slice($0.page(Calls.projects(.all, search: word), $1)) }
        case .reviews: await find(reviews) { gitlab, n in let p: Page<MergeRequest> = try await gitlab.page(Calls.search(word, scope: "merge_requests"), n); return Slice(p.items.map(Brief.init), next: p.next.map(String.init)) }
        case .issues: await find(issues) { try await Slice($0.page(Calls.search(word, scope: "issues"), $1)) }
        case .people: await find(people) { try await Slice($0.page(Calls.search(word, scope: "users"), $1)) }
        case .code: await find(code) { try await Slice($0.page(Calls.search(word, scope: "blobs"), $1)) }
        }
        if !Task.isCancelled { remember(word) }
    }
    private func findTop(_ word: String) async {
        let gitlab = session.gitlab
        topFailure = nil
        do { top = try await Top.find(word, gitlab) } catch is CancellationError {} catch { top = nil; topFailure = error as? Failure }
    }
    private func find<Item: Codable & Sendable & Identifiable>(_ pages: Pages<Item>, _ ask: @escaping (GitLab, Int) async throws -> Slice<Item>) async where Item.ID: Sendable {
        pages.clear()
        await pages.load(nil, session) { try await ask($0, Int($1 ?? "1") ?? 1) }
    }
}

private struct PersonRow: View {
    var user: User
    var body: some View {
        PlaceLink(.user(user.username), web: user.webUrl.flatMap(URL.init(string:))) {
            NamedRow(user.name, "@" + user.username) { Avatar(user, size: 44) }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct VisitLabel: View {
    var visit: Visit
    var body: some View {
        HStack(spacing: 16) {
            IconTile(visit.place.icon, visit.place.color)
            VStack(alignment: .leading, spacing: 0) {
                Text(visit.title).foregroundStyle(.primary).lineLimit(1)
                if let about = visit.place.reference { Text(about).font(.subheadline).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
