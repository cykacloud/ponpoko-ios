import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

extension Hook {
    var host: String { URL(string: url)?.host() ?? url }
    var title: String { name.flatMap { $0.isEmpty ? nil : $0 } ?? host }
    var state: (String, Icon, Color) {
        switch alertStatus {
        case "disabled": (T.hookDisabled, .circleXFilled, Theme.bad)
        case "temporarily_disabled": (T.hookFailing, .alertTriangle, Theme.warn)
        default: (T.hookWorks, .circleCheckFilled, Theme.ok)
        }
    }
}

extension Hook.Event {
    var words: String {
        switch self {
        case .push: T.hookPush
        case .tagPush: T.hookTag
        case .mergeRequests: T.reviewsTitle
        case .issues: T.issuesTitle
        case .confidentialIssues: T.hookSecretIssues
        case .note: T.hookNotes
        case .confidentialNote: T.hookSecretNotes
        case .pipeline: T.pipelinesTitle
        case .job: T.hookJobs
        case .deployment: T.deploymentsTitle
        case .releases: T.releasesTitle
        case .wikiPage: T.wikiTitle
        case .featureFlag: T.flagsTitle
        case .emoji: T.hookEmoji
        case .milestone: T.milestonesTitle
        case .accessToken: T.hookTokens
        case .member: T.membersTitle
        case .subgroup: T.groupSubgroups
        case .project: T.projectsTitle
        case .vulnerability: T.hookVulnerability
        case .repositoryUpdate: T.hookUpdates
        }
    }
    static func all(_ space: Space) -> [Hook.Event] {
        switch space {
        case .instance: [.push, .tagPush, .mergeRequests, .repositoryUpdate]
        case .group: allCases.filter { $0 != .repositoryUpdate }
        case .project: allCases.filter { ![.member, .subgroup, .project, .repositoryUpdate].contains($0) }
        }
    }
}

struct HooksScreen: View {
    @Environment(Session.self) private var session
    @Environment(Router.self) private var router
    var space: Space
    @State private var pages = Pages<Hook>()
    @State private var making = false

    var body: some View {
        Grouped {
            Section {
                ForEach(pages.items) { h in
                    NavigationLink(value: Place.hook(space, h.id)) {
                        NamedRow(h.title, h.title == h.host ? T.hookEvents(count: h.events.count) : h.host) { IconTile(.hook, h.isBroken ? .red : .cyan) } trail: { if h.isBroken { Mark(h.state.0, h.state.1, h.state.2) } }
                    }
                    .accessibilityElement(children: .combine)
                }
                ListEnd(pages, retry: load) { Blank(.hook, T.hooksEmpty, T.hooksAbout) }
            } footer: { if !pages.items.isEmpty { Text(T.hooksAbout) } }
        }
        .refreshable { await load() }
        .screen(T.hooksTitle)
        .toolbar { if session.canWrite { ToolbarItem { Button { making = true } label: { Image(icon: .plus) }.accessibilityLabel(T.hookNew) } } }
        .sheet(isPresented: $making) { HookEditor(space: space, hook: nil) { router.open(.hook(space, $0.id)) } }
        .task(id: session.changes) { await load() }
    }

    private func load() async { let space = space; await pages.load(nil, session) { gitlab, _ in try await Slice(gitlab.all(Calls.hooks(in: space))) } }
}

/// A webhook: whether it gets through, and what was answered each time.
public struct HookScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    var id: Int
    @State private var hook = Pages<Hook>()
    @State private var deliveries = Pages<Hook.Delivery>()
    @State private var editing = false
    @State private var deleting = false
    @State private var reading: Hook.Delivery?

    public init(_ space: Space, _ id: Int) { self.space = space; self.id = id }
    /// The instance keeps no record of its own, and an older GitLab gives none.
    private var keeps: Bool { space != .instance && session.server.has(.hookEvents) }

    public var body: some View {
        Grouped(glow: hook.items.first.map(\.state.2)) {
            if let h = hook.items.first {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        StatePill(h.state.0, h.state.1, h.state.2)
                        Text(h.title).font(.title.weight(.bold)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        Text(h.url).font(Mono.footnote).foregroundStyle(.secondary).textSelection(.enabled).lineLimit(4)
                        if let about = h.description, !about.isEmpty { Text(about) }
                        if h.alertStatus == "temporarily_disabled", let until = h.disabledUntil { Meta(T.hookUntil(time: Ago.words(until)), .clock) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .pageHead()
                Section {
                    VStack(alignment: .leading, spacing: 8) { Text(T.hookTells); Flow { ForEach(Hook.Event.allCases.filter(h.events.contains), id: \.self) { Pill($0.words) } } }.padding(.vertical, 4)
                    if let mask = h.pushEventsBranchFilter, !mask.isEmpty { ValueRow(T.hookBranches, mask) }
                    if h.enableSslVerification == false { Mark(T.hookInsecure, .alertTriangle, Theme.warn) }
                }
                if keeps { Part(T.hookDeliveries) {
                    ForEach(deliveries.items) { d in
                        Button { reading = d } label: {
                            NamedRow(d.trigger.flatMap(Hook.Event.init(delivery:))?.words ?? d.trigger ?? "", [d.responseStatus.map { Int($0) == nil ? T.hookNoAnswer : "HTTP \($0)" }, d.executionDuration.map { T.hookSeconds(seconds: $0.formatted(.number.precision(.fractionLength(0...2)).locale(T.locale))) }].compactMap(\.self).joined(separator: " · ")) {
                                IconView(d.isFine ? .circleCheckFilled : .circleXFilled, size: 24).foregroundStyle(d.isFine ? Theme.ok : Theme.bad)
                            } trail: { if let date = d.createdAt { Text(Ago.words(date)).font(.subheadline).foregroundStyle(.secondary) } }
                        }
                        .foregroundStyle(.primary).accessibilityElement(children: .combine)
                    }
                    ListEnd(deliveries, retry: load) { Text(T.hookNoDeliveries).foregroundStyle(.secondary) }
                } }
            } else { ListEnd(hook, retry: load) { EmptyView() } }
        }
        .refreshable { await load() }
        .screen(T.hookTitle)
        .toolbar { if session.canWrite, let h = hook.items.first { ToolbarItem { menu(h) } } }
        .sheet(isPresented: $editing) { HookEditor(space: space, hook: hook.items.first) { _ in } }
        .sheet(item: $reading) { d in DeliverySheet(delivery: d) { await resend(d) } }
        .confirmationDialog(T.hookDeleteAsk, isPresented: $deleting, titleVisibility: .visible) { Button(T.commonDelete, role: .destructive) { Task { await delete() } } }
        .task(id: session.changes) { await load() }
    }

    private func menu(_ h: Hook) -> some View {
        Menu {
            Button { editing = true } label: { Label(T.commonEdit, .pencil) }
            if space == .instance { Button { Task { await test(.push) } } label: { Label(T.hookTest, .send) } } else {
                Menu { ForEach(Hook.Event.tested.filter(h.events.contains), id: \.self) { e in Button(e.words) { Task { await test(e) } } } } label: { Label(T.hookTest, .send) }
            }
            Button(role: .destructive) { deleting = true } label: { Label(T.hookDelete, .trash) }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    private func load() async {
        let (space, id) = (space, id)
        await hook.load(nil, session) { gitlab, _ in try await Slice([gitlab.get(Calls.hook(in: space, id))]) }
        if keeps { await deliveries.load(nil, session) { try await Slice($0.page(Calls.deliveries(in: space, hook: id), Int($1 ?? "1") ?? 1, size: 20)) } }
    }
    private func test(_ event: Hook.Event) async { if await work.act(T.hookTested, { try await session.gitlab.run(Calls.test(in: space, hook: id, event)) }) { session.changes += 1 } }
    private func resend(_ d: Hook.Delivery) async -> Bool {
        guard await work.act(T.hookResent, { try await session.gitlab.run(Calls.resend(in: space, hook: id, d.id)) }) else { return false }
        session.changes += 1
        return true
    }
    private func delete() async {
        guard await work.act(nil, { try await session.gitlab.run(Calls.delete(in: space, hook: id)) }) else { return }
        dismiss()
        session.changes += 1
    }
}

/// What was sent once, and what came back.
private struct DeliverySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    var delivery: Hook.Delivery
    var resend: () async -> Bool
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Grouped {
                Section {
                    if let status = delivery.responseStatus { LabeledContent(T.hookAnswer) { Mark(Int(status) == nil ? status : "HTTP \(status)", delivery.isFine ? .circleCheckFilled : .circleXFilled, delivery.isFine ? Theme.ok : Theme.bad) } }
                    if let date = delivery.createdAt { ValueRow(T.hookWhen, Ago.full(date)) }
                }
                if let body = delivery.responseBody, !body.isEmpty { code(T.hookCame, body, body.first == "{" ? "json" : "text") }
                if let sent = delivery.requestData.flatMap(Self.pretty) { code(T.hookSent, sent, "json") }
                if let heads = delivery.requestHeaders, !heads.isEmpty { code(T.hookHeaders, heads.sorted { $0.key < $1.key }.map { "\($0): \($1)" }.joined(separator: "\n"), "yaml") }
                if session.canWrite { Section { Button { busy = true; Task { if await resend() { dismiss() }; busy = false } } label: { HStack { Label(T.hookResend, .refresh); Spacer(); if busy { ProgressView() } } }.disabled(busy) } }
            }
            .screen(delivery.trigger.flatMap(Hook.Event.init(delivery:))?.words ?? delivery.trigger ?? "")
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
    }

    private func code(_ title: String, _ text: String, _ language: String) -> some View {
        Section { CodeSample(text, language: language).listRowInsets(.init()) } header: { HStack { Text(title); Spacer(); CopyButton(text) } }
    }
    private static func pretty(_ json: JSON) -> String? {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return (try? e.encode(json)).map { String(decoding: $0, as: UTF8.self) }
    }
}

private struct HookEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var space: Space
    var hook: Hook?
    var done: (Hook) -> Void
    @State private var url: String
    @State private var name: String
    @State private var about: String
    @State private var token = ""
    @State private var mask: String
    @State private var checks: Bool
    @State private var events: Set<Hook.Event>

    init(space: Space, hook: Hook?, done: @escaping (Hook) -> Void) {
        self.space = space
        self.hook = hook
        self.done = done
        _url = State(initialValue: hook?.url ?? "")
        _name = State(initialValue: hook?.name ?? "")
        _about = State(initialValue: hook?.description ?? "")
        _mask = State(initialValue: hook?.pushEventsBranchFilter ?? "")
        _checks = State(initialValue: hook?.enableSslVerification ?? true)
        _events = State(initialValue: hook?.events ?? [.push])
    }

    var body: some View {
        EditSheet(hook == nil ? T.hookNew : T.commonEdit, confirm: hook == nil ? T.commonCreate : T.commonSave, ready: url.asAddress != nil && !events.isEmpty,
                  removal: nil, save: save) {
            Section {
                CodeField(T.commonAddress, "https://", text: $url, lines: 1...3).keyboardType(.URL)
                TextField(T.hookName, text: $name)
                TextField(T.issueDescription, text: $about, axis: .vertical).lineLimit(1...4)
            }
            Section { CodeField(T.hookSecret, hook?.tokenPresent == true ? T.hookSecretSet : "", text: $token) } footer: { Text(T.hookSecretText) }
            Part(T.hookTells) {
                ForEach(Hook.Event.all(space), id: \.self) { e in
                    Toggle(e.words, isOn: Binding { events.contains(e) } set: { if $0 { events.insert(e) } else { events.remove(e) } })
                }
                if events.contains(.push) { CodeField(T.hookBranches, "release/*", text: $mask) }
            }
            Section { Switch(T.hookChecks, T.hookChecksText, $checks) }
        }
    }

    private func save() async -> Bool {
        var fields: [String: JSON] = ["url": .string(url.asAddress ?? url), "name": .string(name), "description": .string(about), "enable_ssl_verification": .bool(checks), "push_events_branch_filter": .string(mask), "branch_filter_strategy": .string(mask.isEmpty ? "all_branches" : "wildcard")]
        for e in Hook.Event.all(space) { fields[e.rawValue] = .bool(events.contains(e)) }
        if !token.isEmpty { fields["token"] = .string(token) }
        var one: Hook?
        guard await work.act(nil, { one = try await session.gitlab.get(hook.map { Calls.update(in: space, hook: $0.id, fields) } ?? Calls.createHook(in: space, fields)) }), let one else { return false }
        session.changes += 1
        done(one)
        return true
    }
}
