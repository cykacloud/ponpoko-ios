import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

extension ManagePart {
    var title: String {
        switch self {
        case .general: T.manageGeneral
        case .features: T.manageFeatures
        case .merging: T.manageMerging
        case .ci: T.manageCi
        case .variables: T.variablesTitle
        case .schedules: T.schedulesTitle
        case .triggers: T.triggersTitle
        case .runners: T.runnersTitle
        case .branches: T.guardBranches
        case .tags: T.guardTags
        case .hooks: T.hooksTitle
        case .deployKeys: T.keysTitle
        case .deployTokens: T.deployTokensTitle
        case .accessTokens: T.accessTokensTitle
        case .flags: T.flagsTitle
        case .terraform: T.statesTitle
        case .pages: T.sitesTitle
        case .freezes: T.freezesTitle
        case .environments: T.placesTitle
        case .mirrors: T.mirrorsTitle
        }
    }
    var icon: Icon {
        switch self { case .general: .settings; case .features: .layoutGrid; case .merging: .gitMerge; case .ci: .rocket; case .variables: .codeBlock; case .schedules: .calendarDue; case .triggers: .bolt; case .runners: .runner; case .branches: .shieldCheck; case .tags: .tag; case .hooks: .hook; case .deployKeys: .key; case .deployTokens: .ticket; case .accessTokens: .keyCard; case .flags: .toggle; case .terraform: .blocks; case .pages: .browser; case .freezes: .snow; case .environments: .server; case .mirrors: .mirror }
    }
    var color: Color {
        switch self { case .general: .gray; case .features: .blue; case .merging: .purple; case .ci: .teal; case .variables: .indigo; case .schedules: .orange; case .triggers: .yellow; case .runners: .green; case .branches: .pink; case .tags: .brown; case .hooks: .cyan; case .deployKeys: .gray; case .deployTokens: .mint; case .accessTokens: .orange; case .flags: .green; case .terraform: .purple; case .pages: .blue; case .freezes: .cyan; case .environments: .green; case .mirrors: .mint }
    }
    /// The rights it takes, in a project and in a group.
    func least(_ space: Space) -> Int { if space.isGroup { return self == .runners ? 40 : 50 }; return [.schedules, .flags, .terraform].contains(self) ? 30 : 40 }
    static let ofGroup: Set<ManagePart> = [.general, .variables, .runners, .hooks, .deployTokens, .accessTokens]
}

/// How a project or a group is set up: the list of its parts, or one of them.
public struct ManageScreen: View {
    var space: Space
    var part: ManagePart?
    public init(_ space: Space, _ part: ManagePart?) { self.space = space; self.part = part }

    public var body: some View {
        switch (part, space.project) {
        case (nil, _): Hub(space: space)
        case (.general, _): GeneralScreen(space: space)
        case (.variables, _): VariablesScreen(space: space)
        case (.runners, _): RunnersScreen(space: space)
        case (.hooks, _): HooksScreen(space: space)
        case (.deployTokens, _): DeployTokensScreen(space: space)
        case (.accessTokens, _): AccessTokensScreen(space: space)
        case (.features, let id?): FeaturesScreen(project: id)
        case (.merging, let id?): MergingScreen(project: id)
        case (.ci, let id?): CIScreen(project: id)
        case (.schedules, let id?): SchedulesScreen(project: id)
        case (.triggers, let id?): TriggersScreen(project: id)
        case (.branches, let id?): GuardedBranchesScreen(project: id)
        case (.tags, let id?): GuardedTagsScreen(project: id)
        case (.deployKeys, let id?): DeployKeysScreen(project: id)
        case (.flags, let id?): FlagsScreen(project: id)
        case (.terraform, let id?): StatesScreen(project: id)
        case (.pages, let id?): SiteScreen(project: id)
        case (.freezes, let id?): FreezesScreen(project: id)
        case (.environments, let id?): GuardedEnvironmentsScreen(project: id)
        case (.mirrors, let id?): MirrorsScreen(project: id)
        default: Hub(space: space)
        }
    }
}

private struct Hub: View {
    nonisolated struct Whole: Codable, Sendable { var name: String; var path: String; var level: Int; var hidden: [ManagePart] }
    @Environment(Session.self) private var session
    var space: Space
    @State private var whole = Loaded<Whole>()

    var body: some View {
        Showing(whole, retry: load) { whole in
            Grouped {
                OldNote(from: self.whole.from, failure: self.whole.failure)
                part(whole, [.general, .features, .merging])
                part(whole, [.ci, .variables, .schedules, .triggers, .runners, .freezes], T.manageRuns)
                Part(T.manageAccess) {
                    DoorRow(T.membersTitle, .users, .blue, to: .members(space))
                    rows(whole, [.branches, .tags, .environments, .deployKeys, .deployTokens, .accessTokens])
                }
                part(whole, [.hooks, .mirrors, .flags, .terraform, .pages], T.manageTools)
            }
            .refreshable { await load() }
        }
        .screen(T.manageTitle)
        .navigationSubtitle(whole.value?.name ?? "")
        .toolbar { if let url = session.web(space, space.isGroup ? "-/edit" : "edit") { ToolbarItem { Menu { WebActions(url) } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } } }
        .task(id: session.changes) { await load() }
    }

    private func shown(_ whole: Whole, _ parts: [ManagePart]) -> [ManagePart] {
        parts.filter { (!space.isGroup || ManagePart.ofGroup.contains($0)) && whole.level >= $0.least(space) && !whole.hidden.contains($0) }
    }
    @ViewBuilder private func part(_ whole: Whole, _ parts: [ManagePart], _ title: String? = nil) -> some View { if !shown(whole, parts).isEmpty { Part(title) { rows(whole, parts) } } }
    private func rows(_ whole: Whole, _ parts: [ManagePart]) -> some View { ForEach(shown(whole, parts), id: \.self) { DoorRow($0.title, $0.icon, $0.color, to: .manage(space, $0)) } }

    private func load() async {
        let space = space
        await whole.load("manage \(space.key)", session) { gitlab in
            if let id = space.project {
                let p = try await gitlab.get(Calls.project(id))
                let level = (try? await gitlab.level(in: space, path: p.pathWithNamespace)) ?? p.permissions?.level ?? 0
                var hidden: [ManagePart] = []
                if p.mergeRequestsEnabled == false { hidden.append(.merging) }
                if p.jobsEnabled == false { hidden += [.ci, .variables, .schedules, .triggers, .runners, .freezes, .environments] }
                if !p.uses(\.featureFlagsAccessLevel) { hidden.append(.flags) }
                if !p.uses(\.infrastructureAccessLevel) { hidden.append(.terraform) }
                if !p.uses(\.pagesAccessLevel) { hidden.append(.pages) }
                // a paid tier's: the server is asked whether it has them
                if level >= 40, !hidden.contains(.environments), (try? await gitlab.page(Calls.protectedEnvironments(id), 1, size: 1)) == nil { hidden.append(.environments) }
                return Whole(name: p.name, path: p.pathWithNamespace, level: level, hidden: hidden)
            }
            let g = try await gitlab.get(Calls.settings(space))
            // webhooks and keys of a whole group come with a paid tier: the server is asked whether it has them
            async let hooks = try? gitlab.page(Calls.hooks(in: space), 1, size: 1)
            async let tokens = try? gitlab.page(Calls.accessTokens(in: space), 1, size: 1)
            async let level = try? gitlab.level(in: space, path: space.raw)
            var hidden: [ManagePart] = []
            if await hooks == nil { hidden.append(.hooks) }
            if await tokens == nil { hidden.append(.accessTokens) }
            return await Whole(name: g.text("name") ?? space.raw, path: space.raw, level: level ?? 0, hidden: hidden)
        }
    }
}
