import AppIntents
import Foundation
import GitLabAPI
import Rounds
import Vault

/// The app and its widgets are asked the same things by the system, and each answers with what it has: the app from its
/// open windows, a widget from the common folder.
@MainActor enum Here {
    static var accounts: () -> (all: [Account], open: Account?) = { Outpost().map { ($0.book.accounts, $0.book.open) } ?? ([], nil) }
    static var gitlab: (Account) -> GitLab? = { Outpost()?.gitlab($0) }
    static var questions: (UUID) -> [Question] = { Outpost()?.questions(of: $0) ?? [] }
    static var sieves: (UUID) -> [Sieve] = { Outpost()?.sieves(of: $0) ?? [] }
    /// Only the app can go somewhere, and only it follows pipelines.
    static var enter: (Door) -> Void = { _ in }
    static var refresh: (Int) async -> Void = { _ in }
    static var unfollow: (Int) -> Void = { _ in }
}

// MARK: what widgets and shortcuts choose from

struct AccountEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "entity.account")
    static let defaultQuery = Accounts()
    let id: UUID
    let name: String
    let server: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)", subtitle: "\(server)") }

    init(_ a: Account) { id = a.id; name = a.user.name; server = a.instance.name }

    struct Accounts: EntityQuery {
        func entities(for ids: [UUID]) async -> [AccountEntity] { await suggestedEntities().filter { ids.contains($0.id) } }
        func suggestedEntities() async -> [AccountEntity] { await MainActor.run { Here.accounts().all.map(AccountEntity.init) } }
    }
}

struct ProjectEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "entity.project")
    static let defaultQuery = Projects()
    /// The account and the path.
    let id: String
    let name: String
    var account: UUID? { id.split(separator: " ").first.flatMap { UUID(uuidString: String($0)) } }
    var path: String { id.split(separator: " ", maxSplits: 1).last.map(String.init) ?? "" }
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)", subtitle: "\(path)") }

    init(_ path: String, name: String, of account: UUID) { id = "\(account.uuidString) \(path)"; self.name = name }

    struct Projects: EntityStringQuery {
        func entities(for ids: [String]) async -> [ProjectEntity] {
            // chosen once, a project is shown by its path: nothing is asked of a server for that
            ids.compactMap { id in
                let parts = id.split(separator: " ", maxSplits: 1).map(String.init)
                guard parts.count == 2, let account = UUID(uuidString: parts[0]) else { return nil }
                return ProjectEntity(parts[1], name: parts[1].split(separator: "/").last.map(String.init) ?? parts[1], of: account)
            }
        }
        func entities(matching text: String) async -> [ProjectEntity] { await find(text) }
        func suggestedEntities() async -> [ProjectEntity] { await find(nil) }

        private func find(_ text: String?) async -> [ProjectEntity] {
            var found: [ProjectEntity] = []
            for (account, gitlab) in await MainActor.run(body: { Here.accounts().all.map { ($0, Here.gitlab($0)) } }) {
                if let gitlab {
                    let page = try? await gitlab.page(Calls.projects(.mine, search: text), 1, size: 20)
                    found += (page?.items ?? []).map { ProjectEntity($0.pathWithNamespace, name: $0.name, of: account.id) }
                } else if account.demo, let kept = Outpost()?.glimpses.kept(.projects, of: account.id, as: [String].self) {
                    found += kept.value.filter { text == nil || $0.localizedCaseInsensitiveContains(text!) }.map { ProjectEntity($0, name: $0.split(separator: "/").last.map(String.init) ?? $0, of: account.id) }
                }
            }
            return found
        }
    }
}

struct QuestionEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "entity.question")
    static let defaultQuery = Questions()
    let id: UUID
    let name: String
    let account: UUID
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    struct Questions: EntityQuery {
        func entities(for ids: [UUID]) async -> [QuestionEntity] { await suggestedEntities().filter { ids.contains($0.id) } }
        func suggestedEntities() async -> [QuestionEntity] { await MainActor.run { Here.accounts().all.flatMap { a in Here.questions(a.id).map { QuestionEntity(id: $0.id, name: $0.name, account: a.id) } } } }
        func defaultResult() async -> QuestionEntity? { await suggestedEntities().first }
    }
}

struct SieveEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "entity.filter")
    static let defaultQuery = Sieves()
    let id: UUID
    let name: String
    let account: UUID
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    struct Sieves: EntityQuery {
        func entities(for ids: [UUID]) async -> [SieveEntity] { await suggestedEntities().filter { ids.contains($0.id) } }
        func suggestedEntities() async -> [SieveEntity] { await MainActor.run { Here.accounts().all.flatMap { a in Here.sieves(a.id).map { SieveEntity(id: $0.id, name: $0.name, account: a.id) } } } }
        func defaultResult() async -> SieveEntity? { await suggestedEntities().first }
    }
}

// MARK: buttons outside the app

/// The round button next to a to-do.
struct FinishTodo: AppIntent {
    static let title: LocalizedStringResource = "intent.done"
    static let isDiscoverable = false
    static let authenticationPolicy = IntentAuthenticationPolicy.requiresLocalDeviceAuthentication
    @Parameter(title: "entity.account") var account: String
    @Parameter(title: "intent.done") var todo: Int

    init() {}
    init(_ todo: Int, of account: UUID) { self.todo = todo; self.account = account.uuidString }

    @MainActor func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: account), let owner = Here.accounts().all.first(where: { $0.id == id }) else { return .result() }
        if let gitlab = Here.gitlab(owner) { try await gitlab.run(Calls.done(todo: todo)) }
        // the row goes at once, whatever the next look brings
        if let glimpses = Outpost()?.glimpses, let kept = glimpses.kept(.inbox, of: id, as: Waiting.self) {
            glimpses.keep(Waiting(count: max(0, kept.value.count - 1), todos: kept.value.todos.filter { $0.id != todo }), .inbox, of: id)
        }
        return .result()
    }
}

struct RefreshRun: LiveActivityIntent {
    static let title: LocalizedStringResource = "intent.refresh"
    static let isDiscoverable = false
    @Parameter(title: "setup.run") var pipeline: Int
    init() {}
    init(_ pipeline: Int) { self.pipeline = pipeline }
    @MainActor func perform() async -> some IntentResult { await Here.refresh(pipeline); return .result() }
}

// MARK: ways into the app

enum AppSection: String, AppEnum {
    case home, inbox, reviews, issues, projects, pipelines, search
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "entity.section")
    static let caseDisplayRepresentations: [AppSection: DisplayRepresentation] = [
        .home: DisplayRepresentation(title: "section.home", image: .init(systemName: "house.fill")),
        .inbox: DisplayRepresentation(title: "section.inbox", image: .init(systemName: "tray.fill")),
        .reviews: DisplayRepresentation(title: "section.reviews", image: .init(systemName: "arrow.triangle.merge")),
        .issues: DisplayRepresentation(title: "section.issues", image: .init(systemName: "smallcircle.filled.circle")),
        .projects: DisplayRepresentation(title: "section.projects", image: .init(systemName: "square.stack.3d.up.fill")),
        .pipelines: DisplayRepresentation(title: "section.pipelines", image: .init(systemName: "flowchart.fill")),
        .search: DisplayRepresentation(title: "section.search", image: .init(systemName: "magnifyingglass")),
    ]
    var door: Door { self == .search ? .search : .section(Preferences.Place(rawValue: rawValue) ?? .home, account: nil) }
}

struct OpenSection: AppIntent {
    static let title: LocalizedStringResource = "intent.open"
    static let openAppWhenRun = true
    static var parameterSummary: some ParameterSummary { Summary("intent.open.summary \(\.$section)") }
    @Parameter(title: "entity.section", default: .inbox) var section: AppSection
    init() {}
    init(_ section: AppSection) { self.section = section }
    @MainActor func perform() async -> some IntentResult { Here.enter(section.door); return .result() }
}

struct StartIssue: AppIntent {
    static let title: LocalizedStringResource = "intent.new"
    static let openAppWhenRun = true
    @MainActor func perform() async -> some IntentResult { Here.enter(.newIssue); return .result() }
}
