import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// Terraform's states: what it remembers having built.
struct StatesScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    @State private var states = Pages<TerraformState>()
    @State private var removing: TerraformState?

    var body: some View {
        Grouped {
            Section {
                ForEach(states.items) { s in
                    FileRow("\(s.name).tfstate") { [session] gitlab in
                        guard let url = session.instance.resolve(s.downloadPath) else { throw Failure.notFound }
                        return try await gitlab.file(at: url)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(s.name).font(Mono.body.weight(.medium)).lineLimit(1)
                            Flow(spacing: 10) {
                                if let n = s.serial { Meta(T.terraVersion(number: String(n)), .versions) }
                                if let date = s.updatedAt { Meta(Ago.words(date), .clock) }
                                if s.lockedAt != nil { Mark(s.lockedBy.map { T.terraLockedBy(name: $0.name) } ?? T.terraLocked, .lock, Theme.warn) }
                            }
                        }
                    }
                    .disabled(s.downloadPath == nil)
                    .contextMenu { actions(s) }
                    .swipeActions { actions(s) }
                }
                ListEnd(states, retry: load) { Blank(.blocks, T.statesEmpty, T.statesAbout) }
            } footer: { if !states.items.isEmpty { Text(T.statesHint) } }
        }
        .refreshable { await load() }
        .screen(T.statesTitle)
        .confirmationDialog(T.terraDeleteAsk(name: removing?.name ?? ""), isPresented: Binding { removing != nil } set: { if !$0 { removing = nil } }, titleVisibility: .visible, presenting: removing) { s in Button(T.commonDelete, role: .destructive) { Task { await act { try await $0.delete(s) } } } } message: { _ in Text(T.terraDeleteText) }
        .task(id: session.changes) { await load() }
    }

    @ViewBuilder private func actions(_ s: TerraformState) -> some View {
        if session.canWrite {
            Button { removing = s } label: { Label(T.commonDelete, .trash) }.tint(Theme.bad)
            Button { Task { await act { try await $0.lock(s, s.lockedAt == nil) } } } label: { Label(s.lockedAt == nil ? T.terraLock : T.terraUnlock, s.lockedAt == nil ? .lock : .lockOpen) }.tint(Theme.warn)
        }
    }

    // a state is full of secrets, and even its name isn't kept
    private func load() async { let project = project; await states.load(nil, session) { [session] gitlab, _ in try await Slice(gitlab.terraform(session.path(of: project))) } }
    private func act(_ what: @escaping (GitLab) async throws -> Void) async { if await work.act(nil, { try await what(session.gitlab) }) { session.changes += 1 } }
}

/// The site GitLab Pages shows for a project.
struct SiteScreen: View {
    nonisolated struct Whole: Codable, Sendable { var site: PagesSite?; var domains: [PagesSite.Domain] }
    @Environment(\.openURL) private var openURL
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    @State private var whole = Loaded<Whole>()
    @State private var removing = false

    var body: some View {
        Showing(whole, retry: load) { whole in
            if let site = whole.site {
                Grouped {
                    Section {
                        Button { if let url = URL(string: site.url) { openURL(url) } } label: {
                            HStack(spacing: 12) { NamedRow(site.url.replacing(/^https?:\/\//, with: ""), site.deployments?.first?.createdAt.map { T.sitePublished(time: Ago.words($0)) } ?? "") { IconTile(.browser, .blue) }; Image(icon: .externalLink).foregroundStyle(Theme.accent) }.contentShape(.rect)
                        }
                        .foregroundStyle(.primary).contextMenu { if let url = URL(string: site.url) { WebActions(url) } }
                    }
                    if !whole.domains.isEmpty {
                        Part(T.siteDomains) {
                            ForEach(whole.domains) { d in
                                NamedRow(d.domain, d.autoSslEnabled == true ? "Let's Encrypt" : "") { IconView(.world, size: 24).foregroundStyle(.secondary) } trail: { Mark(d.verified == false ? T.siteUnverified : T.siteVerified, d.verified == false ? .alertTriangle : .circleCheckFilled, d.verified == false ? Theme.warn : Theme.ok) }
                                    .accessibilityElement(children: .combine)
                            }
                        }
                    }
                    Section {
                        if let on = site.forceHttps { Switch(T.siteHTTPS, nil, Binding { on } set: { new in Task { await set(["pages_https_only": .bool(new)]) } }) }
                        if let on = site.isUniqueDomainEnabled { Switch(T.siteUnique, T.siteUniqueText, Binding { on } set: { new in Task { await set(["pages_unique_domain_enabled": .bool(new)]) } }) }
                    }
                    .disabled(!session.canWrite)
                    if let some = site.deployments?.filter({ $0.pathPrefix?.isEmpty == false }), !some.isEmpty {
                        Part(T.siteOthers) { ForEach(some, id: \.url) { d in Button { if let url = URL(string: d.url) { openURL(url) } } label: { NamedRow(d.pathPrefix ?? "", d.createdAt.map { Ago.words($0) } ?? "") { IconView(.browser, size: 24) } }.foregroundStyle(.primary) } }
                    }
                    if session.canWrite { Section { Button(T.siteRemove, role: .destructive) { removing = true }.confirmationDialog(T.siteRemoveAsk, isPresented: $removing, titleVisibility: .visible) { Button(T.siteRemove, role: .destructive) { Task { await remove() } } } message: { Text(T.siteRemoveText) } } }
                }
                .refreshable { await load() }
            } else { ScrollView { Blank(.browser, T.siteEmpty, T.siteEmptyText).padding(.top, 80) }.background { Backdrop() }.refreshable { await load() } }
        }
        .screen(T.sitesTitle)
        .task(id: session.changes) { await load() }
    }

    private func load() async {
        let project = project
        await whole.load("pages \(project.raw)", session) { gitlab in
            do {
                let site = try await gitlab.get(Calls.pages(project))
                return Whole(site: site, domains: (try? await gitlab.all(Calls.domains(project))) ?? [])
            } catch Failure.notFound { return Whole(site: nil, domains: []) }
        }
    }
    private func set(_ fields: [String: JSON]) async { if await work.act(nil, { _ = try await session.gitlab.get(Calls.update(project, pages: fields)) }) { session.changes += 1 } }
    private func remove() async { if await work.act(nil, { try await session.gitlab.run(Calls.unpublish(project)) }) { session.changes += 1 } }
}
