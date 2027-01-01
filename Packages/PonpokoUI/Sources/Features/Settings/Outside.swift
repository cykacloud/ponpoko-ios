import AppIntents
import Design
import GitLabAPI
import Glance
import Kit
import Rounds
import SwiftUI
import Texts
import Vault
import WidgetKit

// What the app does while it is closed: notifications, widgets, Siri, the system's search.

struct NoticeSettings: View {
    @Environment(Workspace.self) private var work
    @Environment(\.scenePhase) private var phase

    var body: some View {
        @Bindable var work = work
        let courier = work.courier, on = work.preferences.notifies
        Grouped {
            Section {
                Toggle(isOn: Binding { on } set: { new in Task { await turn(new) } }) { TileLabel(T.noticesTitle, .bell, .red) }
                if on, courier.allowed == false {
                    Button { if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) } } label: {
                        VStack(alignment: .leading, spacing: 4) { Label(T.noticesOff, .alertTriangle).foregroundStyle(Theme.warn); Text(T.noticesAllow).foregroundStyle(Theme.accent) }
                    }
                }
            } footer: { Text(T.noticesAbout) }
            if on {
                Part(T.noticesKinds, footer: T.noticesMainAbout) {
                    kind(.mentions, T.noticesMentions, .at, .orange)
                    kind(.reviews, T.noticesReviews, .eye, .indigo)
                    kind(.assigned, T.noticesAssigned, .userFilled, .green)
                    kind(.builds, T.noticesBuilds, .x, .red)
                    Toggle(isOn: $work.preferences.watchesMain) { TileLabel(T.noticesMain, .gitBranch, .pink) }
                    kind(.other, T.noticesOther, .bell, .gray)
                }
                QuietHours(quiet: $work.preferences.quiet, watchesMain: work.preferences.watchesMain)
                Section { TileLabel(T.focusTitle, .focus, .indigo, value: courier.memory.focus.flatMap { f in work.book.accounts.first { $0.id == f.account }?.user.name }) } footer: { Text(T.focusAbout) }
                Section {
                    Toggle(isOn: $work.preferences.badge) { TileLabel(T.noticesBadge, .badge, .red) }
                    ValueRow(T.noticesLooked, courier.memory.looked.map { Ago.words($0) } ?? T.noticesNever)
                }
                if !Push.shared.servers.isEmpty { Part(T.noticesPushes, footer: T.noticesPushesAbout) { ForEach(Push.shared.servers.sorted(), id: \.self) { server in Label(URL(string: server)?.host() ?? server, .server) } } }
            }
            Part(T.noticesFollowing, footer: T.noticesFollowingAbout) {
                // not an inline picker: with one in it the section cuts its own footer short
                ForEach(Preferences.Following.allCases, id: \.self) { way in
                    let mine = work.preferences.following == way
                    Button { Haptics.tap(); work.preferences.following = way } label: {
                        HStack { Text(way == .system ? T.noticesSystem : T.noticesOwn); Spacer(); if mine { Image(icon: .check).fontWeight(.semibold).foregroundStyle(Theme.accent) } }.contentShape(.rect)
                    }
                    .foregroundStyle(.primary).accessibilityAddTraits(mine ? .isSelected : [])
                }
                ForEach(courier.memory.followed) { run in
                    HStack(spacing: 12) {
                        StatusMark(Status(run.status), size: 24)
                        VStack(alignment: .leading, spacing: 0) { Text(run.name); Text(run.ref.map(Ref.short) ?? "#\(run.pipeline)").font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
                        Spacer(minLength: 8)
                        Button(T.followStop) { Haptics.tap(); withAnimation { courier.unfollow(run) } }.softButton(.small)
                    }
                }
            }
        }
        .animation(.default, value: on)
        .task(id: phase) { await courier.readPermission() }
        .onChange(of: work.preferences.badge) { Task { await courier.badge(work) } }
    }

    private func turn(_ on: Bool) async {
        work.preferences.notifies = on
        // the system asks once; after a no the row above says where to change it
        if on { _ = await work.courier.ask(); await Push.shared.settle(work) } else { await Push.shared.stop(work) }
        await work.courier.badge(work)
        work.courier.plan(work)
    }

    private func kind(_ kind: Todo.Kind, _ title: String, _ icon: Icon, _ color: Color) -> some View {
        Toggle(isOn: Binding { work.preferences.news.contains(kind) } set: { on in if on { work.preferences.news.append(kind) } else { work.preferences.news.removeAll { $0 == kind } } }) { TileLabel(title, icon, color) }
    }
}

/// When notifications make no sound, and which of them do all the same.
private struct QuietHours: View {
    @Binding var quiet: Quiet
    var watchesMain: Bool

    var body: some View {
        Section {
            Toggle(isOn: $quiet.on.animation()) { TileLabel(T.quietTitle, .moon, .indigo) }
            if quiet.on {
                time(T.quietFrom, $quiet.from)
                time(T.quietTo, $quiet.to)
                Toggle(T.quietWeekends, isOn: $quiet.weekends)
            }
        } footer: { Text(T.quietAbout) }
        if quiet.on {
            Part(T.quietPasses) {
                pass(.reviews, T.noticesReviews)
                pass(.mentions, T.noticesMentions)
                if watchesMain { pass(.main, T.noticesMain) }
                pass(.followed, T.quietFollowed)
            }
        }
    }

    private func time(_ title: String, _ minutes: Binding<Int>) -> some View {
        DatePicker(title, selection: Binding { Calendar.current.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0, of: .now) ?? .now } set: {
            let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
            minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }, displayedComponents: .hourAndMinute).environment(\.locale, T.locale)
    }
    private func pass(_ pass: Quiet.Pass, _ title: String) -> some View {
        Toggle(title, isOn: Binding { quiet.passes.contains(pass) } set: { on in if on { quiet.passes.append(pass) } else { quiet.passes.removeAll { $0 == pass } } })
    }
}

/// The widgets as they will stand on the home screen, with what is true now.
struct OutsideSettings: View {
    @Environment(Workspace.self) private var work
    @Environment(Session.self) private var session
    @State private var waiting: Waiting?
    @State private var reviews: Reviews?
    @State private var run: Run??
    @State private var days: Days?
    @State private var found: Found?
    @State private var caught: Found?

    var body: some View {
        @Bindable var work = work
        Grouped {
            if work.common == nil {
                Section { VStack(alignment: .leading, spacing: 4) { Label(T.outsideNoGroup, .alertTriangle).font(.headline).foregroundStyle(Theme.warn); Text(T.outsideNoGroupText).font(.subheadline).foregroundStyle(.secondary) } }
            }
            Section {
                VStack(spacing: 16) {
                    HStack(spacing: 16) {
                        card(.systemSmall, waiting) { InboxGlance($0) { _ in EmptyView() } }
                        card(.systemSmall, reviews) { ReviewsGlance($0, mine: false) }
                    }
                    card(.systemMedium, run) { RunGlance($0, now: .now) }
                    card(.systemMedium, days) { DaysGlance($0, now: .now) }
                    if let sieve = session.sieves.first { card(.systemMedium, caught) { AnswerGlance(sieve.name, filter: sieve.id, $0) } }
                    if let question = session.questions.first { card(.systemMedium, found) { AnswerGlance(question.name, id: question.id, $0) } }
                }
                .frame(maxWidth: .infinity)
                .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            } footer: { Text(T.outsideHow) }
            Section {
                Button { if let url = URL(string: "shortcuts://") { UIApplication.shared.open(url) } } label: {
                    HStack { TileLabel(T.outsideSiri, .shortcuts, .indigo); Image(icon: .externalLink).font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true) }
                }
                .foregroundStyle(.primary)
            } footer: { Text(T.outsideSiriAbout) }
            if work.drawers.serves(session.account) {
                let mine = work.drawers.all.filter { $0.account == session.id }
                Part(T.outsideFiles, footer: mine.isEmpty ? T.outsideFilesNone : T.outsideFilesAbout) {
                    ForEach(mine) { d in
                        NavigationLink(value: Place.project(ProjectID(path: d.path))) { VStack(alignment: .leading, spacing: 2) { Text(d.name); Text(d.path).font(.footnote).foregroundStyle(.secondary) } }
                            .swipeActions { Button(T.filesHide, role: .destructive) { work.drawers.take(d.project, of: session.id) } }
                    }
                    // the address of the system's Files
                    Button { if let url = URL(string: "shareddocuments://") { UIApplication.shared.open(url) } } label: {
                        HStack { TileLabel(T.outsideFilesOpen, .folder, .blue); Image(icon: .externalLink).font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true) }
                    }
                    .foregroundStyle(.primary)
                }
            }
            Section { Toggle(isOn: $work.preferences.searchable) { TileLabel(T.outsideSearch, .search, .gray) } } footer: { Text(T.outsideSearchAbout) }
        }
        .task { await load() }
        .onChange(of: work.preferences.searchable) { if !work.preferences.searchable { Finder.forgetAll() } }
    }

    private func load() async {
        let (gitlab, me, question) = (session.gitlab, session.me.id, session.questions.first)
        async let a = try? gitlab.waiting()
        async let b = try? gitlab.reviews()
        async let c = try? gitlab.run(in: nil, ref: nil)
        async let d = try? gitlab.days(of: me, 140, known: nil)
        waiting = await a
        reviews = await b
        run = await c
        days = await d
        if let sieve = session.sieves.first { caught = try? await gitlab.caught(by: sieve, me: session.me.username).found }
        if let question { found = try? await gitlab.get(Calls.glql(question.glql.block)) }
    }

    private func card<V: Sendable>(_ family: WidgetFamily, _ value: V?, @ViewBuilder _ content: (Sight<V>) -> some View) -> some View {
        return SwiftUI.Group {
            if let value { content(Sight(value, account: session.id, server: session.instance, accent: work.preferences.accent)) } else { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
        }
        .padding(16)
        .frame(maxWidth: family == .systemSmall ? 170 : 356).frame(height: 162)
        .background(Theme.surface, in: .rect(cornerRadius: 24, style: .continuous))
        // a picture of a widget: its links are for the home screen
        .buttonStyle(.plain).allowsHitTesting(false)
        .environment(\.drawnFamily, family)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}
