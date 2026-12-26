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
    @State private var text = ""
    @State private var asked = ""
    @State private var scope = Scope.projects
    @State private var projects = Pages<Project>()
    @State private var reviews = Pages<Brief>()
    @State private var issues = Pages<Issue>()
    @State private var people = Pages<User>()
    @State private var code = Pages<FoundCode>()
    @AppStorage("recent searches") private var recentText = ""

    enum Scope: Hashable { case projects, reviews, issues, code, people }

    public init() {}

    private var recent: [String] { recentText.split(separator: "\n").map(String.init) }
    private struct Key: Hashable { var text: String; var scope: Scope }

    public var body: some View {
        GlassList {
            if let place = direct {
                Button { router.open(place) } label: { HStack(spacing: 12) { IconTile(.arrowRight); Text(T.searchOpen(what: text)).foregroundStyle(Theme.text).lineLimit(1) } }
            }
            if asked.isEmpty { suggestions } else {
                switch scope {
                case .projects: results(projects) { ProjectRow($0) }
                case .reviews: results(reviews) { BriefRow($0) }
                case .issues: results(issues) { IssueRow($0) }
                case .people: results(people) { PersonRow(user: $0) }
                case .code: results(code) { CodeRow(found: $0) }
                }
            }
        }
        .searchable(text: $text, prompt: T.searchPrompt)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .onSubmit(of: .search) { if let direct { router.open(direct) } else { asked = text; remember(text) } }
        .topBar {
            if !asked.isEmpty { Chips($scope, [.init(.projects, T.projectsTitle), .init(.reviews, T.reviewsTitle), .init(.issues, T.issuesTitle), .init(.code, T.commonCode), .init(.people, T.searchPeople)]) }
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
    }

    private var direct: Place? {
        let word = text.trimmingCharacters(in: .whitespaces)
        if let url = URL(string: word), url.scheme?.hasPrefix("http") == true { return Place(url: url, on: session.instance) }
        guard let m = word.wholeMatch(of: /([\w.\-]+(?:\/[\w.\-]+)+)([!#])(\d+)/), let n = Int(m.3) else { return nil }
        return m.2 == "!" ? .mergeRequest(ProjectID(path: String(m.1)), n) : .issue(ProjectID(path: String(m.1)), n)
    }

    @ViewBuilder private var suggestions: some View {
        if recent.isEmpty {
            Blank(.search, T.searchHint, T.searchHintText)
        } else {
            Part(T.searchRecent) {
                ForEach(recent, id: \.self) { r in Button { text = r; asked = r } label: { Label(r, .history).foregroundStyle(Theme.text) } }
                    .onDelete { i in var list = recent; list.remove(atOffsets: i); recentText = list.joined(separator: "\n") }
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
        case .projects: await find(projects) { try await Slice($0.page(Calls.projects(.all, search: word), $1)) }
        case .reviews: await find(reviews) { gitlab, n in let p: Page<MergeRequest> = try await gitlab.page(Calls.search(word, scope: "merge_requests"), n); return Slice(p.items.map(Brief.init), next: p.next.map(String.init)) }
        case .issues: await find(issues) { try await Slice($0.page(Calls.search(word, scope: "issues"), $1)) }
        case .people: await find(people) { try await Slice($0.page(Calls.search(word, scope: "users"), $1)) }
        case .code: await find(code) { try await Slice($0.page(Calls.search(word, scope: "blobs"), $1)) }
        }
        if !Task.isCancelled { remember(word) }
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
            HStack(spacing: 12) { Avatar(user, size: 38); VStack(alignment: .leading, spacing: 2) { Text(user.name).font(Onest.body.weight(.medium)).foregroundStyle(Theme.text); Text("@" + user.username).font(Onest.caption).foregroundStyle(Theme.text2) } }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct CodeRow: View {
    var found: FoundCode
    var body: some View {
        NavigationLink(value: Place.file(ProjectID(found.projectId ?? 0), ref: found.ref ?? "HEAD", path: found.path, line: found.startline)) {
            VStack(alignment: .leading, spacing: 6) {
                Meta(found.path, .fileCode)
                Text(found.data.trimmingCharacters(in: .newlines)).font(Mono.caption).foregroundStyle(Theme.text).lineLimit(5)
            }
            .padding(.vertical, 2)
        }
    }
}
