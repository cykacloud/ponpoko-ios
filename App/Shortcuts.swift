import AppIntents
import Design
import Glance
import GitLabAPI
import Kit
import Rounds
import SwiftUI
import Texts
import Vault

// What Siri, Shortcuts and the Action button can do. They run in the app itself, without its windows.

/// Why an action didn't work, in words Siri says.
private struct Refusal: Error, CustomLocalizedStringResourceConvertible {
    var words: String
    init(_ words: String) { self.words = words }
    var localizedStringResource: LocalizedStringResource { "\(words)" }
}

@MainActor private func ask<A>(_ account: UUID?, _ work: (Account, GitLab) async throws -> A) async throws -> A {
    let known = Here.accounts()
    guard let owner = known.all.first(where: { $0.id == account }) ?? known.open else { throw Refusal(T.widgetsNobody) }
    guard let gitlab = Here.gitlab(owner) else { throw Refusal(T.errorSignedOutText) }
    do { return try await work(owner, gitlab) } catch let failure as Failure { throw Refusal(failure.words) }
}

struct CheckInbox: AppIntent {
    static let title: LocalizedStringResource = "intent.waits"
    static let description = IntentDescription("intent.waits.about")
    static let authenticationPolicy = IntentAuthenticationPolicy.requiresAuthentication
    @Parameter(title: "entity.account") var account: AccountEntity?

    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<[String]> & ProvidesDialog & ShowsSnippetView {
        let waiting = try await ask(account?.id) { try await $1.waiting() }
        let hidden = Workspace.shared.preferences.hides, titles = hidden ? [] : waiting.todos.map { $0.target?.title ?? $0.phrase }
        let words = waiting.count == 0 ? T.siriNone : ([T.siriWaiting(count: waiting.count)] + titles.prefix(3)).joined(separator: ". ")
        return .result(value: titles, dialog: "\(words)", view: Lines(todos: hidden ? [] : waiting.todos))
    }

    private struct Lines: View {
        var todos: [Todo]
        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(todos.prefix(4)) { todo in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(todo.target?.title ?? todo.phrase).font(.subheadline.weight(.semibold)).lineLimit(2)
                        Text([todo.author?.name, todo.phrase].compactMap(\.self).joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(16)
        }
    }
}

struct RunStatus: AppIntent {
    static let title: LocalizedStringResource = "intent.status"
    static let authenticationPolicy = IntentAuthenticationPolicy.requiresAuthentication
    static var parameterSummary: some ParameterSummary { Summary("intent.status.summary \(\.$project)") { \.$branch } }
    @Parameter(title: "entity.project") var project: ProjectEntity?
    @Parameter(title: "setup.branch") var branch: String?
    init() {}

    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog & ShowsSnippetView {
        let (account, run) = try await ask(project?.account) { ($0, try await $1.run(in: project?.path, ref: branch)) }
        guard let run else { throw Refusal(T.widgetsRunNone) }
        let pipeline = run.flow.pipeline, status = Status(pipeline.status)
        let time = run.flow.going ? pipeline.startedAt.map { Ago.length(Date.now.timeIntervalSince($0)) } : (pipeline.finishedAt ?? pipeline.updatedAt).map { Ago.words($0) }
        let words = T.siriRun(project: run.name, status: status.word.lowercased(), time: time ?? "")
        return .result(value: pipeline.status, dialog: "\(words)", view: card(run, account))
    }

    @MainActor private func card(_ run: Run, _ account: Account) -> some View {
        let item = Followed(account: account.id, run: run)
        return RunCard(RunActivity(item, address: Door.section(.pipelines, account: account.id).url, hidden: false), .init(run.flow, typical: run.typical), stale: false) { EmptyView() }
    }
}

struct StartRun: AppIntent {
    static let title: LocalizedStringResource = "intent.run"
    static let authenticationPolicy = IntentAuthenticationPolicy.requiresAuthentication
    static var parameterSummary: some ParameterSummary { Summary("intent.run.summary \(\.$project) \(\.$branch)") }
    @Parameter(title: "entity.project", requestValueDialog: "param.project.ask") var project: ProjectEntity
    @Parameter(title: "setup.branch") var branch: String?

    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<URL?> & ProvidesDialog {
        let id = ProjectID(path: project.path)
        let ref = try await ask(project.account) { _, gitlab in
            if let branch = branch?.trimmingCharacters(in: .whitespaces), !branch.isEmpty { return branch }
            return try await gitlab.get(Calls.project(id)).defaultBranch ?? "main"
        }
        // it costs somebody's runners, and Siri mishears
        try await requestConfirmation(dialog: "\(T.siriStartAsk(branch: ref, project: project.name))")
        let pipeline = try await ask(project.account) { try await $1.get(Calls.run(id, ref: ref)) }
        return .result(value: pipeline.webUrl.flatMap(URL.init), dialog: "\(T.siriStarted(project: project.name))")
    }
}

/// Starts a card on the lock screen, which the system allows an action of this kind only.
struct FollowRun: LiveActivityIntent {
    static let title: LocalizedStringResource = "intent.follow"
    static let authenticationPolicy = IntentAuthenticationPolicy.requiresAuthentication
    static var parameterSummary: some ParameterSummary { Summary("intent.follow.summary \(\.$project)") }
    @Parameter(title: "entity.project") var project: ProjectEntity?

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let (account, run) = try await ask(project?.account) { ($0, try await $1.run(in: project?.path, ref: nil)) }
        guard let run, run.flow.going else { throw Refusal(run == nil ? T.widgetsRunNone : T.followOver) }
        await Workspace.shared.courier.follow(run, account, .shared)
        return .result(dialog: "\(T.followStarted)")
    }
}

struct MakeIssue: AppIntent {
    static let title: LocalizedStringResource = "intent.make"
    static let authenticationPolicy = IntentAuthenticationPolicy.requiresAuthentication
    static var parameterSummary: some ParameterSummary { Summary("intent.make.summary \(\.$name) \(\.$project)") { \.$text } }
    @Parameter(title: "param.name", requestValueDialog: "param.name.ask") var name: String
    @Parameter(title: "entity.project", requestValueDialog: "param.project.ask") var project: ProjectEntity
    @Parameter(title: "param.text", inputOptions: String.IntentInputOptions(multiline: true)) var text: String?

    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<URL?> & ProvidesDialog {
        let issue = try await ask(project.account) { try await $1.get(Calls.createIssue(ProjectID(path: project.path), title: name, description: text ?? "", [:])) }
        Workspace.shared.session?.changes += 1
        return .result(value: URL(string: issue.webUrl), dialog: "\(T.siriMade(reference: "#\(issue.iid)", title: issue.title))")
    }
}

struct OpenProject: OpenIntent {
    static let title: LocalizedStringResource = "intent.project"
    static var parameterSummary: some ParameterSummary { Summary("intent.project.summary \(\.$target)") }
    @Parameter(title: "entity.project", requestValueDialog: "param.project.ask") var target: ProjectEntity
    @MainActor func perform() async throws -> some IntentResult {
        guard let account = Here.accounts().all.first(where: { $0.id == target.account }) else { throw Refusal(T.widgetsNobody) }
        Here.enter(.page(account.instance.page(ProjectID(path: target.path)), account: account.id))
        return .result()
    }
}

struct Phrases: AppShortcutsProvider {
    static let shortcutTileColor = ShortcutTileColor.orange
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: CheckInbox(), phrases: ["What's waiting in \(.applicationName)", "Check \(.applicationName)"], shortTitle: "section.inbox", systemImageName: "tray.fill")
        AppShortcut(intent: RunStatus(), phrases: ["Pipeline status in \(.applicationName)", "How is \(\.$project) in \(.applicationName)"], shortTitle: "setup.run", systemImageName: "flowchart")
        AppShortcut(intent: FollowRun(), phrases: ["Follow a pipeline in \(.applicationName)"], shortTitle: "intent.follow", systemImageName: "dot.radiowaves.left.and.right")
        AppShortcut(intent: StartRun(), phrases: ["Run a pipeline in \(.applicationName)"], shortTitle: "intent.run", systemImageName: "play.circle.fill")
        AppShortcut(intent: MakeIssue(), phrases: ["Create an issue in \(.applicationName)"], shortTitle: "intent.make", systemImageName: "square.and.pencil")
        AppShortcut(intent: OpenSection(), phrases: ["Open \(\.$section) in \(.applicationName)"], shortTitle: "intent.open", systemImageName: "square.grid.2x2")
    }
}
