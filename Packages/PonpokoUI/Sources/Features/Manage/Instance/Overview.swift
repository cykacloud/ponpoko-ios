import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

extension AdminPart {
    var title: String {
        switch self {
        case .users: T.adminUsers
        case .projects: T.projectsTitle
        case .groups: T.adminGroups
        case .settings: T.adminSettings
        case .appearance: T.adminAppearance
        case .announcements: T.adminAnnouncements
        case .applications: T.adminApplications
        case .background: T.adminBackground
        case .audit: T.adminAudit
        }
    }
    var icon: Icon {
        switch self { case .users: .users; case .projects: .folders; case .groups: .usersGroup; case .settings: .settings; case .appearance: .palette; case .announcements: .megaphone; case .applications: .apps; case .background: .gauge; case .audit: .journal }
    }
    var color: Color {
        switch self { case .users: .blue; case .projects: .orange; case .groups: .indigo; case .settings: .gray; case .appearance: .pink; case .announcements: .yellow; case .applications: .teal; case .background: .green; case .audit: .brown }
    }
}

/// The whole GitLab, for those who run it: how it is, or one of its parts.
public struct AdminScreen: View {
    var part: AdminPart?
    public init(_ part: AdminPart? = nil) { self.part = part }
    public var body: some View {
        switch part {
        case nil: Overview()
        case .users: ResidentsScreen()
        case .projects: EveryProjectScreen()
        case .groups: EveryGroupScreen()
        case .settings: InstanceSettings()
        case .appearance: AppearanceScreen()
        case .announcements: AnnouncementsScreen()
        case .applications: ClientsScreen()
        case .background: BackgroundScreen()
        case .audit: AuditScreen()
        }
    }
}

private struct Overview: View {
    nonisolated struct Whole: Codable, Sendable {
        var counts: Counts
        var workshop: Workshop?
        var license: License?
        /// Migrations that have stopped, and those still going.
        var stuck: Int
        var going: Int
        var waiting: Int
        var audited: Bool
    }
    @Environment(Session.self) private var session
    @State private var whole = Loaded<Whole>()

    var body: some View {
        SwiftUI.Group {
            if whole.value == nil, case .forbidden = whole.failure { ScrollView { Closed(retry: load).padding(.top, 48) }.background { Backdrop() } } else {
                Showing(whole, retry: load) { page($0) }
            }
        }
        .screen(T.adminTitle)
        .toolbar { ToolbarItem { Menu { WebActions(session.instance.page(.instance)) } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } }
        .keeping(every: 60, id: session.changes, load)
    }

    private func page(_ w: Whole) -> some View {
        Grouped(glow: .indigo) {
            Section {
                PageTop(session.instance.name) { IconTile(.gears, .indigo, size: 72) } under: {
                    Text("GitLab \(session.server.version.description)").font(.subheadline).foregroundStyle(.secondary)
                    if let l = w.license, let plan = l.plan {
                        Text(l.expiresAt.map { T.adminPlan(day: $0.formatted(.dateTime.day().month().year().locale(T.locale)), plan: plan.capitalized) } ?? plan.capitalized).font(.subheadline).foregroundStyle(l.expired == true ? AnyShapeStyle(Theme.bad) : AnyShapeStyle(.secondary))
                    }
                }
            }
            .pageHead()
            OldNote(from: whole.from, failure: whole.failure)
            attention(w)
            Section { Numbers(counts: w.counts) }
            Section { rows([.users, .projects, .groups]) }
            Section { rows([.settings, .appearance, .announcements, .applications]) }
            Part(T.adminForAll, footer: T.adminForAllText) {
                DoorRow(T.variablesTitle, .codeBlock, .indigo, to: .manage(.instance, .variables))
                DoorRow(T.runnersTitle, .runner, .green, to: .manage(.instance, .runners))
                DoorRow(T.hooksTitle, .hook, .cyan, to: .manage(.instance, .hooks))
            }
            Section {
                rows([.background])
                if w.audited { rows([.audit]) }
            }
        }
        .refreshable { await load() }
    }

    private func rows(_ parts: [AdminPart]) -> some View { ForEach(parts, id: \.self) { DoorRow($0.title, $0.icon, $0.color, to: .admin($0)) } }

    /// Only what somebody has to do something about.
    @ViewBuilder private func attention(_ w: Whole) -> some View {
        let down = w.workshop?.isDown == true, late = w.workshop.map { $0.latency > 300 } ?? false
        if w.waiting > 0 || down || late || w.stuck > 0 || w.license?.expired == true {
            Section {
                if w.waiting > 0 { NavigationLink(value: Place.admin(.users)) { TileLabel(T.adminWaiting(count: w.waiting), .personCheck, .orange) } }
                if down { NavigationLink(value: Place.admin(.background)) { TileLabel(T.adminDown, .alertTriangle, .red) } } else if late { NavigationLink(value: Place.admin(.background)) { TileLabel(T.adminLate, .hourglass, .orange) } }
                if w.stuck > 0 { NavigationLink(value: Place.admin(.background)) { TileLabel(T.adminStuck(count: w.stuck), .playerPause, .orange) } }
                if w.license?.expired == true { TileLabel(T.adminExpired, .ticket, .red) }
            }
        }
    }

    private func load() async {
        await whole.load("admin", session) { gitlab in
            async let workshop = try? gitlab.get(Calls.workshop)
            async let migrations = try? gitlab.page(Calls.migrations, 1, size: 100).items
            async let license = try? gitlab.get(Calls.license)
            async let others = try? gitlab.page(Calls.residents(.waiting), 1, size: 100).items
            async let audit = try? gitlab.page(Calls.audit, 1, size: 1)
            // this one decides: without the right to it there is nothing to show
            let counts = try await gitlab.get(Calls.counts), all = await migrations ?? []
            return await Whole(counts: counts, workshop: workshop, license: license ?? nil, stuck: all.count { ["paused", "failed"].contains($0.status) }, going: all.count { !$0.isOver }, waiting: (others ?? []).count { $0.standing == .waiting }, audited: audit != nil)
        }
    }
}

/// How much there is of everything, as the summary of Health.
private struct Numbers: View {
    @Environment(\.dynamicTypeSize) private var type
    var counts: Counts
    var body: some View {
        let all = [(counts.activeUsers, T.adminPeople), (counts.projects, T.projectsTitle), (counts.groups, T.adminGroups), (counts.issues, T.issuesTitle), (counts.mergeRequests, T.reviewsTitle), (counts.notes, T.adminNotes)]
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .topLeading), count: type.isAccessibilitySize ? 1 : 3), alignment: .leading, spacing: 16) {
            ForEach(all, id: \.1) { n, name in
                VStack(alignment: .leading, spacing: 0) {
                    Text(n.formatted(.number.notation(n > 99_999 ? .compactName : .automatic).locale(T.locale))).font(.title3.weight(.semibold)).monospacedDigit().contentTransition(.numericText())
                    Text(name).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 4)
    }
}

/// The instance asks its administrators for the password once more, and a token has to be allowed to do without it.
private struct Closed: View {
    @Environment(Session.self) private var session
    var retry: () async -> Void
    var body: some View {
        Blank(.lock, T.adminClosed, session.server.scopes == nil ? T.adminClosedOAuth : T.adminClosedText) {
            VStack(spacing: 12) {
                if session.server.scopes != nil, let url = URL(string: session.instance.origin + "/-/user_settings/personal_access_tokens?name=Ponpoko&scopes=api,admin_mode") { Link(destination: url) { Label(T.adminNewToken, .key) }.mainButton(.regular) }
                Button { Task { await retry() } } label: { Label(T.commonRetry, .refresh) }.softButton()
            }
        }
    }
}
