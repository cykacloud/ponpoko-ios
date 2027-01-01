import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// An end of a freeze: a day of the week, a day of the year, or a line of cron that is neither.
private enum Edge: Hashable {
    case week(Int, Int, Int), year(month: Int, day: Int, Int, Int), own(String)

    init(_ text: String) {
        if case let .weekly(days, h, m) = Cron(text), days.count == 1, let day = days.first { self = .week(day, h, m); return }
        let n = text.split(whereSeparator: \.isWhitespace).map { Int($0) }
        if n.count == 5, text.hasSuffix(" *"), let m = n[0], let h = n[1], let day = n[2], let month = n[3], (1...12).contains(month), (1...31).contains(day) { self = .year(month: month, day: day, h, m); return }
        self = .own(text)
    }
    var text: String { switch self { case let .week(d, h, m): "\(m) \(h) * * \(d)"; case let .year(month, day, h, m): "\(m) \(h) \(day) \(month) *"; case let .own(text): text } }

    /// "Fri 18:00", "20 Dec 00:00"
    var words: String {
        func date(_ c: DateComponents) -> Date { var all = Calendar(identifier: .gregorian); all.timeZone = .gmt; return all.date(from: c) ?? .now }
        let style = Date.FormatStyle(locale: T.locale, timeZone: .gmt)
        switch self {
        // the 4th of January 2026 is a Sunday
        case let .week(d, h, m): return date(DateComponents(year: 2026, month: 1, day: 4 + d, hour: h, minute: m)).formatted(style.weekday(.abbreviated).hour().minute())
        case let .year(month, day, h, m): return date(DateComponents(year: 2026, month: month, day: day, hour: h, minute: m)).formatted(style.day().month(.abbreviated).hour().minute())
        case let .own(text): return text
        }
    }
}

/// When a project isn't put to work: on Friday evening, over the holidays.
struct FreezesScreen: View {
    var project: ProjectID
    var body: some View {
        Things(title: T.freezesTitle, icon: .snow, empty: T.freezesEmpty, about: T.freezesAbout, adds: T.freezeNew,
               removal: .init(ask: { _ in T.freezeDeleteAsk }) { Calls.delete(project, freeze: $0.id) },
               ask: { try await $0.all(Calls.freezes(project)) }) { f in
            let end = f.end()
            HStack(alignment: .top, spacing: 12) {
                IconTile(.snow, end == nil ? .gray : .cyan)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(Edge(f.freezeStart).words) – \(Edge(f.freezeEnd).words)")
                    Flow(spacing: 10) {
                        if let end { Mark(T.freezeNow(time: Ago.exact(end)), .snow, .cyan) } else if let next = f.start() { Meta(T.freezeNext(time: Ago.exact(next)), .clock) }
                        Meta((f.cronTimezone ?? "UTC").replacing("_", with: " "), .world)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        } sheet: { FreezeEditor(project: project, freeze: $0) }
    }
}

private struct FreezeEditor: View {
    private enum Pace: Hashable { case week, year, own }
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var freeze: Freeze?
    @State private var pace: Pace
    @State private var days: [Int]
    /// For a week the hour alone is taken out of these, for a year the day as well.
    @State private var times: [Date]
    @State private var lines: [String]
    @State private var zone: String
    @State private var picksZone = false

    init(project: ProjectID, freeze: Freeze?) {
        self.project = project
        self.freeze = freeze
        let texts = [freeze?.freezeStart ?? "0 18 * * 5", freeze?.freezeEnd ?? "0 8 * * 1"], ends = texts.map(Edge.init)
        func at(_ month: Int, _ day: Int, _ h: Int, _ m: Int) -> Date { Calendar.current.date(from: DateComponents(year: Calendar.current.component(.year, from: .now), month: month, day: day, hour: h, minute: m)) ?? .now }
        var (days, times, paces) = ([5, 1], [at(12, 20, 18, 0), at(12, 31, 8, 0)], [Pace]())
        for (i, end) in ends.enumerated() {
            switch end {
            case let .week(d, h, m): days[i] = d; times[i] = at(i == 0 ? 12 : 12, i == 0 ? 20 : 31, h, m); paces.append(.week)
            case let .year(month, day, h, m): times[i] = at(month, day, h, m); paces.append(.year)
            case .own: paces.append(.own)
            }
        }
        _days = State(initialValue: days)
        _times = State(initialValue: times)
        _pace = State(initialValue: paces[0] == paces[1] ? paces[0] : .own)
        _lines = State(initialValue: texts)
        _zone = State(initialValue: freeze?.cronTimezone ?? TimeZone.current.identifier)
    }

    private func text(_ i: Int) -> String {
        let c = Calendar.current.dateComponents([.month, .day, .hour, .minute], from: times[i])
        return switch pace {
        case .week: Edge.week(days[i], c.hour ?? 0, c.minute ?? 0).text
        case .year: Edge.year(month: c.month ?? 1, day: c.day ?? 1, c.hour ?? 0, c.minute ?? 0).text
        case .own: lines[i]
        }
    }

    var body: some View {
        EditSheet(freeze == nil ? T.freezeNew : T.commonEdit, confirm: freeze == nil ? T.commonCreate : T.commonSave, ready: Ticks(text(0)) != nil && Ticks(text(1)) != nil && text(0) != text(1),
                  removal: freeze.map { f in .init(ask: T.freezeDeleteAsk, nil, work, session) { Calls.delete(project, freeze: f.id) } }, save: save) {
            Section { Picker(T.schedulePace, selection: $pace) { Text(T.paceWeek).tag(Pace.week); Text(T.paceYear).tag(Pace.year); Text(T.paceOwn).tag(Pace.own) } }
            edge(T.freezeStarts, 0)
            edge(T.freezeEnds, 1)
            Section { Button { picksZone = true } label: { LabeledContent(T.scheduleZone, value: zone.replacing("_", with: " ")).contentShape(.rect) }.foregroundStyle(.primary) } footer: { Text(T.freezesAbout) }
        }
        .sheet(isPresented: $picksZone) { ZonePicker(chosen: zone) { zone = $0 } }
    }

    private func edge(_ title: String, _ i: Int) -> some View {
        Part(title) {
            switch pace {
            case .own: CodeField("cron", "0 18 * * 5", text: $lines[i])
            case .year: DatePicker(T.paceDate, selection: $times[i], displayedComponents: [.date, .hourAndMinute]).environment(\.locale, T.locale)
            case .week:
                let first = Calendar.current.firstWeekday - 1
                Picker(T.paceDate, selection: $days[i]) { ForEach((0..<7).map { ($0 + first) % 7 }, id: \.self) { Text(Cron.day($0, short: false)).tag($0) } }
                DatePicker(T.paceTime, selection: $times[i], displayedComponents: .hourAndMinute).environment(\.locale, T.locale)
            }
        }
    }

    private func save() async -> Bool {
        let (start, end) = (text(0), text(1))
        guard await work.act(nil, { _ = try await session.gitlab.get(Calls.freeze(project, freeze?.id, from: start, to: end, zone: zone)) }) else { return false }
        session.changes += 1
        return true
    }
}

// MARK: who may deploy

/// Environments only some people deploy to, and only after others have agreed.
struct GuardedEnvironmentsScreen: View {
    var project: ProjectID
    var body: some View {
        Things(title: T.placesTitle, icon: .server, empty: T.placesEmpty, about: T.placesAbout, adds: T.placeNew,
               removal: .init(ask: { T.guardRemoveAsk(name: $0.name) }, text: T.placeRemoveText, word: T.guardRemove) { Calls.unprotect(project, environment: $0.name) },
               ask: { try await $0.all(Calls.protectedEnvironments(project)) }) { e in
            VStack(alignment: .leading, spacing: 4) {
                Text(e.name).font(Mono.body.weight(.medium)).lineLimit(1)
                Text(T.placeDeploys(who: e.who)).font(.subheadline).foregroundStyle(.secondary)
                if let judges = e.judges { Text(T.placeAgrees(who: judges)).font(.subheadline).foregroundStyle(.secondary) }
            }
            .accessibilityElement(children: .combine)
        } sheet: { EnvironmentGuard(project: project, guarded: $0) }
    }
}

private struct EnvironmentGuard: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var guarded: ProtectedEnvironment?
    @State private var name: String
    @State private var deploy: Int
    @State private var approve: Int
    @State private var approvals: Int
    @State private var known: [String] = []

    init(project: ProjectID, guarded: ProtectedEnvironment?) {
        self.project = project
        self.guarded = guarded
        let rule = guarded?.approvalRules?.first { !$0.isNamed }
        _name = State(initialValue: guarded?.name ?? "")
        _deploy = State(initialValue: guarded?.deployAccessLevels?.first { !$0.isNamed }?.accessLevel ?? 40)
        _approve = State(initialValue: rule?.accessLevel ?? 40)
        _approvals = State(initialValue: rule?.requiredApprovals ?? 0)
    }

    var body: some View {
        EditSheet(guarded == nil ? T.placeNew : name, confirm: guarded == nil ? T.guardAdd : T.commonSave, ready: !name.isEmpty,
                  removal: guarded.map { e in .init(T.guardRemove, ask: T.guardRemoveAsk(name: e.name), T.placeRemoveText, work, session) { Calls.unprotect(project, environment: e.name) } }, save: save) {
            if guarded == nil {
                Section {
                    CodeField(T.environmentName, "production", text: $name)
                    if !known.isEmpty { Menu { ForEach(known, id: \.self) { one in Button(one) { name = one } } } label: { Label(T.placePick, .server).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) } }
                }
            }
            Section { LevelPicker(T.placeWhoDeploys, $deploy, of: [30, 40], words: Rank.many) }
            Section {
                Stepper(value: $approvals.animation(.snappy), in: 0...5) { LabeledContent(T.placeNeeds, value: String(approvals)) }
                if approvals > 0 { LevelPicker(T.placeWhoAgrees, $approve, of: [30, 40], words: Rank.many) }
            } footer: { Text(T.placeNeedsText) }
        }
        .presentationDetents([.medium, .large])
        .task { if guarded == nil, let path = try? await session.path(of: project) { known = (try? await session.gitlab.environments(path).items.map(\.name)) ?? [] } }
    }

    private func save() async -> Bool {
        guard await work.act(nil, { _ = try await session.gitlab.get(Calls.protect(project, environment: name, guarded, deploy: deploy, approve: approve, approvals: approvals)) }) else { return false }
        session.changes += 1
        return true
    }
}
