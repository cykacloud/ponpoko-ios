import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// Every project of the instance, whoever's it is: what takes the most room stands first.
struct EveryProjectScreen: View {
    private struct Key: Hashable { var asked: String; var order: String; var changes: Int }
    @Environment(Session.self) private var session
    @State private var pages = Pages<Project>()
    @State private var search = ""
    @State private var asked = ""
    @State private var order = "storage_size"

    var body: some View {
        Grouped {
            Section {
                ForEach(pages.items) { p in
                    PlaceLink(.project(ProjectID(path: p.pathWithNamespace)), web: URL(string: p.webUrl)) {
                        NamedRow(p.name, p.namespace?.fullPath ?? p.pathWithNamespace) { Avatar(p.name, p.avatarUrl, size: 40, square: true) } trail: { Size(p.statistics?.storageSize, p.visibility, p.lastActivityAt) }
                    }
                    .accessibilityElement(children: .combine)
                }
                ListEnd(pages, retry: load) { Blank(.folders, asked.isEmpty ? T.projectsEmpty : T.searchNothing) }
            }
        }
        .refreshable { await load() }
        .looks(for: $search, prompt: T.adminProjectsSearch, $asked)
        .screen(T.projectsTitle)
        .toolbar {
            ToolbarItem {
                Menu {
                    Picker(T.filterOrder, selection: $order) { Text(T.adminBySize).tag("storage_size"); Text(T.adminByActivity).tag("last_activity_at"); Text(T.adminByAge).tag("id") }
                } label: { Image(icon: .filter) }.accessibilityLabel(T.filterOrder)
            }
        }
        .task(id: Key(asked: asked, order: order, changes: session.changes)) { await load() }
    }

    private func load() async { let (asked, order) = (asked, order); await pages.load(nil, session) { try await Slice($0.page(Calls.everyProject(asked, by: order), Int($1 ?? "1") ?? 1)) } }
}

struct EveryGroupScreen: View {
    private struct Key: Hashable { var asked: String; var changes: Int }
    @Environment(Session.self) private var session
    @State private var pages = Pages<GitLabAPI.Group>()
    @State private var search = ""
    @State private var asked = ""

    var body: some View {
        Grouped {
            Section {
                ForEach(pages.items) { g in
                    PlaceLink(.group(g.fullPath), web: URL(string: g.webUrl)) {
                        NamedRow(g.name, g.fullPath) { Avatar(g.name, g.avatarUrl, size: 40, square: true) } trail: { Size(g.statistics?.storageSize, g.visibility, nil) }
                    }
                    .accessibilityElement(children: .combine)
                }
                ListEnd(pages, retry: load) { Blank(.usersGroup, asked.isEmpty ? T.adminNoGroups : T.searchNothing) }
            }
        }
        .refreshable { await load() }
        .looks(for: $search, prompt: T.adminGroupsSearch, $asked)
        .screen(T.adminGroups)
        .task(id: Key(asked: asked, changes: session.changes)) { await load() }
    }

    private func load() async { let asked = asked; await pages.load(nil, session) { try await Slice($0.page(Calls.everyGroup(asked), Int($1 ?? "1") ?? 1)) } }
}

/// How much room it takes, and since when nobody has touched it.
private struct Size: View {
    var size: Int?
    var reach: String?
    var date: Date?
    init(_ size: Int?, _ reach: String?, _ date: Date?) { self.size = size; self.reach = reach; self.date = date }
    var body: some View {
        Trail {
            HStack(spacing: 4) {
                if reach == "private" { Image(icon: .lock).imageScale(.small).accessibilityLabel(T.projectPrivate) }
                if let size { Text(bytes(size)).monospacedDigit() }
            }
            .font(.subheadline)
            if let date { Text(Ago.words(date)).font(.footnote) }
        }
        .foregroundStyle(.secondary).lineLimit(1)
    }
}

// MARK: behind the pages

/// What the server does by itself: its queues, who works on them, and the long rewritings after an update.
struct BackgroundScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var workshop = Loaded<Workshop>()
    @State private var migrations = Pages<Migration>()

    var body: some View {
        Showing(workshop, retry: load) { w in
            Grouped {
                OldNote(from: workshop.from, failure: workshop.failure)
                if w.isDown { Section { TileLabel(T.adminDown, .alertTriangle, .red) } footer: { Text(T.adminDownText) } }
                Part(T.backgroundQueues) {
                    ForEach((w.queues ?? [:]).sorted { $0.key < $1.key }, id: \.key) { name, q in
                        NamedRow(name, q.backlog == 0 ? T.backgroundEmpty : T.backgroundWaiting(count: q.backlog)) { IconTile(.list, (q.latency ?? 0) > 300 ? .orange : .green) } trail: { if let late = q.latency, late >= 1 { Text(Ago.length(late)).font(.subheadline).monospacedDigit().foregroundStyle(late > 300 ? Theme.warn.ink : .secondary) } }
                            .accessibilityElement(children: .combine)
                    }
                }
                if let all = w.processes, !all.isEmpty {
                    Part(T.backgroundWorkers) {
                        ForEach(all) { p in
                            let busy = p.busy ?? 0, most = max(p.concurrency ?? 1, 1)
                            NamedRow(p.hostname, p.startedAt.map { T.backgroundSince(time: Ago.words($0)) } ?? "") {
                                Gauge(value: Double(min(busy, most)), in: 0...Double(most)) { EmptyView() } currentValueLabel: { Text(String(busy)).monospacedDigit() }.gaugeStyle(.accessoryCircularCapacity).scaleEffect(0.7).frame(width: 40, height: 40).tint(busy >= most ? Theme.warn : Theme.ok)
                            } trail: { Text(T.backgroundBusy(busy: String(busy), of: String(most))).font(.subheadline).foregroundStyle(.secondary) }
                                .accessibilityElement(children: .combine)
                        }
                    }
                }
                if let j = w.jobs {
                    Section {
                        ValueRow(T.backgroundDone, j.processed.formatted(.number.locale(T.locale)))
                        ValueRow(T.backgroundFailed, j.failed.formatted(.number.locale(T.locale)))
                        if let dead = j.dead { ValueRow(T.backgroundDead, dead.formatted(.number.locale(T.locale))) }
                    } footer: { Text(T.backgroundDeadText) }
                }
                if !migrations.items.isEmpty { Part(T.backgroundMigrations, footer: T.backgroundMigrationsText) { ForEach(migrations.items) { m in MigrationRow(migration: m) { await turn(m) } } } }
            }
            .refreshable { await load() }
        }
        .screen(T.adminBackground)
        .toolbar { ToolbarItem { Menu { WebActions(session.instance.page(.instance, "background_jobs")) } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } }
        .keeping(every: 15, id: session.changes, load)
    }

    private func load() async {
        async let a: Void = workshop.load("admin background", session) { try await $0.get(Calls.workshop) }
        async let b: Void = migrations.load("admin migrations", session) { gitlab, _ in
            // what is over matters to nobody; those that have stopped are first
            let all = try await gitlab.page(Calls.migrations, 1, size: 100).items.filter { !$0.isOver }
            return Slice(all.filter { $0.status != "active" } + all.filter { $0.status == "active" })
        }
        _ = await (a, b)
    }
    private func turn(_ m: Migration) async {
        guard await work.act(nil, { try await session.gitlab.run(m.status == "active" ? Calls.pause(migration: m.id) : Calls.resume(migration: m.id)) }) else { return }
        await load()
    }
}

private struct MigrationRow: View {
    @Environment(Session.self) private var session
    var migration: Migration
    var turn: () async -> Void
    var body: some View {
        let m = migration, going = m.status == "active"
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(m.jobClassName).font(.body).lineLimit(2)
                HStack(spacing: 8) {
                    if let table = m.tableName { Text(table).font(Mono.footnote).foregroundStyle(.secondary).lineLimit(1) }
                    if !going { Mark(m.status == "paused" ? T.migrationPaused : m.status == "failed" ? T.migrationFailed : m.status, .alertTriangle, m.status == "failed" ? Theme.bad : Theme.warn) }
                }
                if let part = m.progress { ProgressView(value: min(max(part, 0), 100), total: 100).tint(going ? Theme.accent : Theme.warn); Text((part / 100).formatted(.percent.precision(.fractionLength(0...1)).locale(T.locale))).font(.footnote).monospacedDigit().foregroundStyle(.secondary) }
            }
            if session.canWrite { Button { Task { await turn() } } label: { Image(icon: going ? .playerPause : .playerPlay).font(.title2).foregroundStyle(Theme.accent).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(going ? T.migrationPause : T.migrationResume) }
        }
        .padding(.vertical, 4)
    }
}

/// The journal of who did what.
struct AuditScreen: View {
    @Environment(Session.self) private var session
    @State private var pages = Pages<AuditEvent>()
    var body: some View {
        Feed {
            ForEach(pages.items) { e in
                FeedRow(e.details?.customMessage ?? e.eventName ?? "", over: e.details?.entityPath ?? e.entityType ?? "", date: e.createdAt, text: [e.details?.authorName, e.details?.targetDetails, e.details?.ipAddress].compactMap(\.self).joined(separator: " · ")) { Avatar(e.details?.authorName ?? "?", nil, size: 36) }
                    .accessibilityElement(children: .combine)
            }
            ListEnd(pages, retry: load) { Blank(.journal, T.auditNone) }
        }
        .refreshable { await load() }
        .screen(T.adminAudit)
        .task { await load() }
    }
    private func load() async { await pages.load(nil, session) { try await Slice($0.page(Calls.audit, Int($1 ?? "1") ?? 1)) } }
}
