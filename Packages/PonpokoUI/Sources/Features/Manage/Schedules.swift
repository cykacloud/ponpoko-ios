import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

extension Cron {
    private static func time(_ hour: Int, _ minute: Int) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .gmt
        let date = c.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: hour, minute: minute)) ?? .now
        return date.formatted(Date.FormatStyle(locale: T.locale, timeZone: .gmt).hour().minute())
    }
    static func day(_ n: Int, short: Bool = true) -> String {
        let f = DateFormatter()
        f.locale = T.locale
        return ((short ? f.shortStandaloneWeekdaySymbols : f.standaloneWeekdaySymbols) ?? [])[n]
    }
    var words: String {
        switch self {
        case let .hourly(minute): T.cronHourly(minute: String(format: ":%02d", minute))
        case let .daily(hour, minute): T.cronDaily(time: Self.time(hour, minute))
        case let .weekly(days, hour, minute):
            days == [1, 2, 3, 4, 5] ? T.cronWorkdays(time: Self.time(hour, minute)) : T.cronWeekly(days: (days.sorted { ($0 + 6) % 7 < ($1 + 6) % 7 }).map { Self.day($0) }.joined(separator: ", "), time: Self.time(hour, minute))
        case let .monthly(day, hour, minute): T.cronMonthly(day: String(day), time: Self.time(hour, minute))
        }
    }
    static func words(_ text: String) -> String { Cron(text)?.words ?? text }
}

struct SchedulesScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var body: some View {
        Things(title: T.schedulesTitle, icon: .calendarDue, empty: T.schedulesEmpty, about: T.schedulesAbout, adds: T.scheduleNew,
               removal: .init(ask: { T.scheduleDeleteAsk(name: $0.description ?? "") }) { Calls.delete(project, schedule: $0.id) },
               ask: { try await $0.all(Calls.schedules(project)) }) { row($0) } sheet: { ScheduleEditor(project: project, schedule: $0) }
    }

    private func row(_ s: Schedule) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconTile(.calendarDue, s.active ? .orange : .gray)
            VStack(alignment: .leading, spacing: 4) {
                Text(s.description.flatMap { $0.isEmpty ? nil : $0 } ?? s.branch).font(.body).lineLimit(2)
                Text(Cron.words(s.cron)).font(.subheadline).foregroundStyle(.secondary)
                Flow(spacing: 10) {
                    Meta(s.branch, .gitBranch)
                    if s.active { if let next = s.nextRunAt { Meta(T.scheduleNext(time: Ago.words(next)), .clock) } } else { Mark(T.scheduleOff, .playerPause, Color.gray) }
                    if let name = s.owner?.name { Meta(name, .user) }
                }
            }
        }
        .accessibilityElement(children: .combine)
        .swipeActions(edge: .leading) { if session.canWrite { Button { Task { await play(s) } } label: { Label(T.scheduleRun, .playerPlay) }.tint(Theme.ok) } }
        .contextMenu { if session.canWrite { Button { Task { await play(s) } } label: { Label(T.scheduleRun, .playerPlay) } } }
    }
    private func play(_ s: Schedule) async { await work.act(T.pipelineStarted) { try await session.gitlab.run(Calls.play(project, schedule: s.id)) } }
}

private struct ScheduleEditor: View {
    enum Pace: Hashable, CaseIterable { case hour, day, week, month, own }
    struct Pair: Identifiable, Equatable { let id = UUID(); var key = ""; var value = ""; var known = false }
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var schedule: Schedule?
    @State private var about: String
    @State private var ref: String
    @State private var pace: Pace
    @State private var time: Date
    @State private var days: Set<Int>
    @State private var day: Int
    @State private var cron: String
    @State private var zone: String
    @State private var active: Bool
    @State private var variables: [Pair] = []
    @State private var before: [Variable] = []
    @State private var whole: Schedule?
    @State private var picking: Field?
    private enum Field: String, Identifiable { case branch, zone; var id: String { rawValue } }

    init(project: ProjectID, schedule: Schedule?) {
        self.project = project
        self.schedule = schedule
        _about = State(initialValue: schedule?.description ?? "")
        _ref = State(initialValue: schedule?.branch ?? "")
        _cron = State(initialValue: schedule?.cron ?? "0 4 * * *")
        _zone = State(initialValue: schedule?.cronTimezone ?? TimeZone.current.identifier)
        _active = State(initialValue: schedule?.active ?? true)
        var (pace, hour, minute, days, day) = (Pace.day, 4, 0, Set([1]), 1)
        switch Cron(schedule?.cron ?? "0 4 * * *") {
        case let .hourly(m): (pace, minute) = (.hour, m)
        case let .daily(h, m): (hour, minute) = (h, m)
        case let .weekly(d, h, m): (pace, days, hour, minute) = (.week, d, h, m)
        case let .monthly(d, h, m): (pace, day, hour, minute) = (.month, d, h, m)
        case nil: pace = .own
        }
        _pace = State(initialValue: pace)
        _time = State(initialValue: Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: hour, minute: minute)) ?? .now)
        _days = State(initialValue: days)
        _day = State(initialValue: day)
    }

    private var text: String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: time), h = c.hour ?? 0, m = c.minute ?? 0
        return switch pace {
        case .hour: Cron.hourly(minute: m).text
        case .day: Cron.daily(hour: h, minute: m).text
        case .week: Cron.weekly(days: days, hour: h, minute: m).text
        case .month: Cron.monthly(day: day, hour: h, minute: m).text
        case .own: cron
        }
    }
    /// Only its owner changes one; anybody who may run pipelines can take it over.
    private var foreign: Bool { (whole ?? schedule)?.owner.map { $0.id != session.me.id } ?? false }

    var body: some View {
        EditSheet(schedule == nil ? T.scheduleNew : T.commonEdit, confirm: schedule == nil ? T.commonCreate : T.commonSave, ready: !about.isEmpty && !ref.isEmpty && !foreign && (pace != .own || cron.split(separator: " ").count == 5),
                  removal: schedule.map { s in .init(ask: T.scheduleDeleteAsk(name: s.description ?? ""), nil, work, session) { Calls.delete(project, schedule: s.id) } }, save: save) {
            if foreign { Section { Button(T.scheduleOwn) { Task { await own() } } } footer: { Text(T.scheduleOwnText(name: schedule?.owner?.name ?? "")) } }
            SwiftUI.Group {
                Section {
                    TextField(T.scheduleName, text: $about).font(.headline)
                    Button { picking = .branch } label: { TileLabel(T.pipelineBranch, .gitBranch, .pink, value: ref.isEmpty ? T.mrChoose : ref).contentShape(.rect) }.foregroundStyle(.primary)
                    Switch(T.scheduleOn, nil, $active)
                }
                timing
                Part(T.pipelineVariables) {
                    ForEach($variables) { $v in
                        VStack(spacing: 8) {
                            TextField(T.variableKey, text: $v.key).font(Mono.body.weight(.medium)).disabled(v.known)
                            Divider()
                            TextField(T.pipelineValue, text: $v.value, axis: .vertical).font(Mono.body).lineLimit(1...4)
                        }
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    }
                    .onDelete { variables.remove(atOffsets: $0) }
                    Button { variables.append(Pair()) } label: { Label(T.pipelineAddVariable, .plus) }
                }
            }
            .disabled(foreign)
            if let s = schedule {
                Section {
                    Button { Task { await work.act(T.pipelineStarted) { try await session.gitlab.run(Calls.play(project, schedule: s.id)) } } } label: { Label(T.scheduleRun, .playerPlay) }
                    if let last = whole?.lastPipeline { LabeledContent(T.scheduleLast) { HStack(spacing: 8) { Text(Status(last.status).word); StatusMark(Status(last.status)) } } }
                }
            }
        }
        .sheet(item: $picking) { field in
            switch field {
            case .branch: BranchPicker(T.pipelineBranch, project: project, chosen: ref, withTags: true) { ref = $0 }
            case .zone: ZonePicker(chosen: zone) { zone = $0 }
            }
        }
        .task {
            if let schedule { whole = try? await session.gitlab.get(Calls.schedule(project, schedule.id)); before = whole?.variables ?? []; variables = before.map { Pair(key: $0.key, value: $0.value ?? "", known: true) } } else if ref.isEmpty {
                ref = (try? await session.gitlab.get(Calls.project(project)).defaultBranch) ?? ""
            }
        }
    }

    private var timing: some View {
        Section {
            Picker(T.schedulePace, selection: $pace) { Text(T.paceHour).tag(Pace.hour); Text(T.paceDay).tag(Pace.day); Text(T.paceWeek).tag(Pace.week); Text(T.paceMonth).tag(Pace.month); Text(T.paceOwn).tag(Pace.own) }
            switch pace {
            case .own: CodeField("cron", "0 4 * * 1-5", text: $cron)
            case .hour: Stepper(value: Binding { Calendar.current.component(.minute, from: time) } set: { time = Calendar.current.date(bySettingHour: 0, minute: $0, second: 0, of: time) ?? time }, in: 0...55, step: 5) { Text(T.paceMinute(minute: String(format: ":%02d", Calendar.current.component(.minute, from: time)))).monospacedDigit() }
            default:
                if pace == .week { WeekRow(days: $days) }
                if pace == .month { Picker(T.paceDate, selection: $day) { ForEach(1...31, id: \.self) { Text(String($0)).tag($0) } } }
                DatePicker(T.paceTime, selection: $time, displayedComponents: .hourAndMinute).environment(\.locale, T.locale)
            }
            Button { picking = .zone } label: { LabeledContent(T.scheduleZone, value: zone.replacing("_", with: " ")).contentShape(.rect) }.foregroundStyle(.primary)
        } footer: { Text(pace == .own ? T.paceOwnText : pace == .month && day > 28 ? T.paceShortMonth : Cron.words(text)) }
    }

    private func own() async {
        guard let schedule, await work.act(nil, { _ = try await session.gitlab.get(Calls.own(project, schedule: schedule.id)) }) else { return }
        session.changes += 1
        whole = try? await session.gitlab.get(Calls.schedule(project, schedule.id))
        before = whole?.variables ?? []
        variables = before.map { Pair(key: $0.key, value: $0.value ?? "", known: true) }
    }

    private func save() async -> Bool {
        let fields: [String: JSON] = ["description": .string(about), "ref": .string(ref), "cron": .string(text), "cron_timezone": .string(zone), "active": .bool(active)]
        let ok = await work.act(nil) {
            let gitlab = session.gitlab
            let one = try await gitlab.get(schedule.map { Calls.update(project, schedule: $0.id, fields) } ?? Calls.createSchedule(project, fields))
            for old in before where !variables.contains(where: { $0.key == old.key }) { try await gitlab.run(Calls.delete(project, schedule: one.id, variable: old.key)) }
            for v in variables where !v.key.isEmpty {
                let old = before.first { $0.key == v.key }
                if old?.value != v.value { try await gitlab.run(Calls.set(project, schedule: one.id, variable: Variable(key: v.key, value: v.value), new: old == nil)) }
            }
        }
        if ok { session.changes += 1 }
        return ok
    }
}

/// The seven days in a line, from the one a week starts with here.
private struct WeekRow: View {
    @Binding var days: Set<Int>
    var body: some View {
        let first = Calendar.current.firstWeekday - 1
        HStack(spacing: 4) {
            ForEach((0..<7).map { ($0 + first) % 7 }, id: \.self) { n in
                let on = days.contains(n)
                Button { if on { if days.count > 1 { days.remove(n) } } else { days.insert(n) }; Haptics.tap() } label: {
                    Text(Cron.day(n)).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
                        .foregroundStyle(on ? AnyShapeStyle(.white) : AnyShapeStyle(.primary)).frame(maxWidth: .infinity, minHeight: 36)
                        .background(on ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Theme.surface2), in: .capsule)
                }
                .buttonStyle(.plain).accessibilityLabel(Cron.day(n, short: false)).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

private struct ZonePicker: View {
    @Environment(\.dismiss) private var dismiss
    var chosen: String
    var choose: (String) -> Void
    @State private var search = ""
    private static let all = ["UTC"] + TimeZone.knownTimeZoneIdentifiers
    var body: some View {
        NavigationStack {
            Grouped {
                let shown = (search.isEmpty ? [chosen] + Self.all.filter { $0 != chosen } : Self.all.filter { $0.replacing("_", with: " ").localizedCaseInsensitiveContains(search) })
                ForEach(shown, id: \.self) { name in
                    Button { choose(name); dismiss() } label: {
                        HStack {
                            Text(name.replacing("_", with: " "))
                            Spacer()
                            if let zone = TimeZone(identifier: name) { Text(zone.localizedName(for: .shortGeneric, locale: T.locale) ?? "").font(.subheadline).foregroundStyle(.secondary) }
                            if name == chosen { Image(icon: .check).fontWeight(.semibold).foregroundStyle(Theme.accent) }
                        }
                        .contentShape(.rect)
                    }
                    .foregroundStyle(.primary)
                }
            }
            .finds($search)
            .screen(T.scheduleZone)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
    }
}

// MARK: triggers

struct TriggersScreen: View {
    var project: ProjectID
    var body: some View {
        Things(title: T.triggersTitle, icon: .bolt, empty: T.triggersEmpty, about: T.triggersAbout, adds: T.triggerNew, opens: false,
               removal: .init(ask: { T.triggerDeleteAsk(name: $0.description ?? "") }, text: T.triggerDeleteText) { Calls.delete(project, trigger: $0.id) },
               ask: { try await $0.all(Calls.triggers(project)) }) { t in
            NamedRow(t.description ?? "", [String(t.token.prefix(4)) + "…", t.lastUsed.map { T.tokenUsed(time: Ago.words($0)) } ?? T.tokenUnused].joined(separator: " · ")) { IconTile(.bolt, .yellow) }.accessibilityElement(children: .combine)
        } sheet: { _ in TriggerEditor(project: project) }
    }
}

private struct TriggerEditor: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    @State private var about = ""
    @State private var secret: Secret?

    var body: some View {
        EditSheet(T.triggerNew, confirm: T.commonCreate, ready: !about.isEmpty, secret: secret, save: save) {
            Section { TextField(T.issueDescription, text: $about) } footer: { Text(T.triggerHint) }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() async -> Bool {
        var made: Trigger?
        guard await work.act(nil, { made = try await session.gitlab.get(Calls.createTrigger(project, about)) }), let made else { return false }
        session.changes += 1
        let id = (try? await session.gitlab.get(Calls.project(project)).id).map(String.init) ?? project.raw
        let address = session.instance.url.appending(path: "api/v4/projects/\(id)/trigger/pipeline").absoluteString
        secret = Secret(.init(T.tokenWord, made.token), .init("curl", "curl -X POST -F token=\(made.token) -F ref=main \(address)"))
        return false
    }
}
