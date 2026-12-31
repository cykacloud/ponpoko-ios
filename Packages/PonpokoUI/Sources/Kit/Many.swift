import Design
import GitLabAPI
import SwiftUI
import Texts

/// What is ticked in a list while several of its rows are being chosen.
@Observable
public final class Picks {
    public var on = false { didSet { if !on { chosen = [] } } }
    public var chosen: Set<String> = []
    public init() {}

    /// The list's title: its own, or how many are chosen.
    public func title(_ own: String) -> String { !on ? own : chosen.isEmpty ? T.manyTitle : T.manyCount(count: chosen.count) }
}

public extension Issue { var thing: Thing { Thing(.issue, path, iid) } }
public extension Brief { var thing: Thing { Thing(.mergeRequest, project, iid) } }

public extension EnvironmentValues {
    /// A tap on a row ticks it and leads nowhere.
    @Entry var picking = false
}

/// A stream of things, edge to edge, as letters in Mail. With `picks` its rows can be chosen, several at once: a row says by
/// its tag what it is.
public struct Feed<Content: View>: View {
    var picks: Picks?
    var content: Content
    public init(_ picks: Picks? = nil, @ViewBuilder content: () -> Content) { self.picks = picks; self.content = content() }

    public var body: some View {
        let on = picks?.on == true
        // one and the same list with and without a choice: another one would start from its top
        List(selection: on ? picks.map { Bindable($0).chosen } : nil) { content.feedRows() }
            .feedList()
            .environment(\.editMode, .constant(on ? .active : .inactive))
            .environment(\.picking, on)
    }
}

public extension View {
    /// A row that can be chosen, and how it looks when it is.
    func pick(_ id: String, _ picks: Picks) -> some View {
        tag(id).listRowBackground(picks.on && picks.chosen.contains(id) ? Theme.accent.opacity(0.12) : nil)
    }
}

/// Starts it, from a list's bar.
public struct SelectButton: View {
    var picks: Picks
    public init(_ picks: Picks) { self.picks = picks }
    public var body: some View { Button { Haptics.tap(); withAnimation { picks.on = true } } label: { Image(icon: .checklist) }.accessibilityLabel(T.manySelect).opens("many") { picks.on = true } }
}

public extension View {
    /// The bars of a list while several rows are chosen: all of them or none, and what is done to them.
    func picks(_ picks: Picks, of all: [Thing], in session: Session) -> some View {
        modifier(Picking(picks: picks, all: all.map(\.id), things: all.filter { picks.chosen.contains($0.id) }, session: session, folded: false, extra: EmptyView()))
    }
    /// The same where a row is something else and has a deed of its own, which stands first; the rest is in a menu. `all` is
    /// what the list shows, `things` what stands behind the chosen rows.
    func picks(_ picks: Picks, of all: [String], things: [Thing], in session: Session, @ViewBuilder own: () -> some View) -> some View {
        modifier(Picking(picks: picks, all: all, things: things, session: session, folded: true, extra: own()))
    }
}

/// What is asked for, before it is known what exactly.
private enum Ask: String, Identifiable { case labels, people, milestone; var id: String { rawValue } }

/// A deed on its way to the preview, with the colours of its labels.
private struct Order: Identifiable { let id = UUID(); var deed: Deed; var things: [Thing]; var looks: [GitLabAPI.Label] = [] }

private struct Picking<Extra: View>: ViewModifier {
    @Environment(\.horizontalSizeClass) private var width
    @Environment(Workspace.self) private var work
    var picks: Picks
    var all: [String]
    /// Those of the chosen that can be changed: a to-do about a commit can't.
    var things: [Thing]
    var session: Session
    var folded: Bool
    var extra: Extra
    @State private var asking: Ask?
    /// Chosen, and shown when the sheet it was chosen in has gone.
    @State private var next: Order?
    @State private var order: Order?

    func body(content: Content) -> some View {
        content
            .toolbar {
                if picks.on {
                    let whole = !all.isEmpty && picks.chosen.count >= all.count
                    ToolbarItem { Button(whole ? T.manyNone : T.manyAll) { Haptics.tap(); picks.chosen = whole ? [] : Set(all) } }
                    ToolbarSpacer(.fixed)
                    ToolbarItem { Button(role: .close) { withAnimation { picks.on = false } }.keyboardShortcut(.cancelAction) }
                    ToolbarItemGroup(placement: .bottomBar) { bar }
                }
            }
            .toolbarVisibility(picks.on && width == .compact ? .hidden : .automatic, for: .tabBar)
            // the title needs the room, and whoever goes back in the middle loses what is chosen
            .navigationBarBackButtonHidden(picks.on)
            // a row that has gone from the list isn't chosen any more
            .onChange(of: all) { if picks.on { picks.chosen.formIntersection(all) } }
            .sheet(item: $asking, onDismiss: { order = next; next = nil }) { ask in chooser(ask).environment(session) }
            .sheet(item: $order) { o in
                ManySheet(order: o) { withAnimation { picks.on = false } }.environment(session)
            }
    }

    @ViewBuilder private var bar: some View {
        if folded {
            extra
            Menu { asks; Divider(); ends } label: { SwiftUI.Label(T.manyOthers, .pencil) }.disabled(things.isEmpty)
        } else {
            asks.disabled(things.isEmpty)
            Menu { ends } label: { SwiftUI.Label(T.manyState, .circleCheck) }.disabled(things.isEmpty)
        }
    }
    @ViewBuilder private var asks: some View {
        Button { asking = .labels } label: { SwiftUI.Label(T.mrLabels, .tag) }
        Button { asking = .people } label: { SwiftUI.Label(T.manyAssign, .user) }
        Button { asking = .milestone } label: { SwiftUI.Label(T.mrMilestone, .flag) }
    }
    @ViewBuilder private var ends: some View {
        Button { order = Order(deed: .close, things: things) } label: { SwiftUI.Label(T.manyClose, .circleCheck) }
        Button { order = Order(deed: .reopen, things: things) } label: { SwiftUI.Label(T.issueReopen, .arrowBackUp) }
    }

    @ViewBuilder private func chooser(_ ask: Ask) -> some View {
        let projects = things.map(\.project).once, about = projects.count > 1 ? T.manyShared : nil
        let set: (Deed, [GitLabAPI.Label]) -> Void = { next = Order(deed: $0, things: things, looks: $1) }
        switch ask {
        case .labels: LabelsForMany(things: things, projects: projects, about: about) { set($0, $1) }
        case .people:
            Choosing(T.manyAssign, extras: [.init(T.commonNobody, .x) { set(.assign(nil), []); return true }], about: about) { gitlab, word, _ in
                let me = session.me.id, found = try await gitlab.people(sharedBy: projects, search: word)
                return Page(items: found.filter { $0.id == me } + found.filter { $0.id != me })
            } choose: { set(.assign($0), []); return true } row: { u in NamedRow(u.name, "@" + u.username) { Avatar(u, size: 36) } }
        case .milestone:
            Choosing(T.mrMilestone, extras: [.init(T.milestoneNone, .x) { set(.milestone(nil), []); return true }], about: about) { gitlab, word, _ in
                Page(items: try await gitlab.milestones(sharedBy: projects, search: word))
            } choose: { set(.milestone($0), []); return true } row: { m in NamedRow(m.title, Day.span(m.startDate, m.dueDate) ?? "") { IconView(.flag, size: 24).foregroundStyle(.secondary) } }
        }
    }
}

// MARK: labels

/// Labels of several things: on all of them, on some, on none.
private struct LabelsForMany: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    var things: [Thing]
    var projects: [String]
    var about: String?
    var done: (Deed, [GitLabAPI.Label]) -> Void
    @State private var held: [Held]?
    @State private var labels: [GitLabAPI.Label] = []
    /// Given to all of them.
    @State private var given: Set<String> = []
    @State private var failure: Failure?
    /// What the person has decided: on every one, or on none.
    @State private var wanted: [String: Bool] = [:]
    @State private var search = ""

    var body: some View {
        NavigationStack {
            Grouped {
                if let held {
                    let shown = labels.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
                    if shown.isEmpty { Blank(.tag, T.searchNothing) } else {
                        Part(footer: about) { ForEach(shown, id: \.name) { l in row(l, held.having(l.name), of: held.count) } }
                    }
                } else if let failure { Trouble(failure, retry: load) } else { Skeleton() }
            }
            .finds($search)
            .screen(T.mrLabels)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) {
                    ConfirmButton(T.commonNext) {
                        let add = labels.map(\.name).filter { wanted[$0] == true }, remove = labels.map(\.name).filter { wanted[$0] == false }
                        done(.label(add: add, remove: remove), labels)
                        dismiss()
                    }
                    .disabled(wanted.isEmpty)
                }
            }
            .task { await load() }
        }
        .presentationDetents([.medium, .large])
    }

    private func row(_ l: GitLabAPI.Label, _ n: Int, of total: Int) -> some View {
        let on = wanted[l.name] ?? (n == total), some = wanted[l.name] == nil && n > 0 && n < total
        return Button { Haptics.tap(); wanted[l.name] = turned(l.name, n, total) } label: {
            HStack(spacing: 12) {
                Circle().fill(Color(css: l.color) ?? .gray).frame(width: 14, height: 14)
                VStack(alignment: .leading, spacing: 2) { Text(l.name); if some { Text(T.manySome(count: n, total: String(total))).font(.subheadline).foregroundStyle(.secondary) } }
                Spacer()
                if some { Image(icon: .partly).font(.title3).foregroundStyle(Theme.accent) } else { Tick(on) }
            }
            .contentShape(.rect)
        }
        .foregroundStyle(.primary).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
    }

    /// Round and round: as it was, on every one, on none. What is only on some of them and unknown to another project can
    /// be taken away and not given.
    private func turned(_ name: String, _ n: Int, _ total: Int) -> Bool? {
        let ways: [Bool?] = [nil] + (n < total && given.contains(name) ? [true] : []) + (n > 0 ? [false] : [])
        return ways[((ways.firstIndex(of: wanted[name]) ?? 0) + 1) % ways.count]
    }

    private func load() async {
        failure = nil
        do {
            async let now = session.gitlab.held(things)
            let shared = try await session.gitlab.labels(sharedBy: projects)
            let all = try await now
            given = Set(shared.map(\.name))
            let own = all.flatMap(\.labels).filter { !given.contains($0.name) }
            // what they have stands first: that is what is looked for when it is to be taken away
            let every = own.reduce(into: [GitLabAPI.Label]()) { list, l in if !list.contains(where: { $0.name == l.name }) { list.append(l) } } + shared
            labels = every.filter { all.having($0.name) > 0 } + every.filter { all.having($0.name) == 0 }
            held = all
        } catch is CancellationError {} catch { failure = error as? Failure ?? .unreadable("\(error)") }
    }
}

// MARK: the preview and how it goes

private struct ManySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var order: Order
    /// Something was changed, and the choice is over.
    var done: () -> Void
    @State private var held: [Held]?
    @State private var failure: Failure?
    /// How each one went; a nil inside is well.
    @State private var said: [String: Failure?] = [:]
    @State private var running = false
    @State private var stopping = false
    /// How many the server is asked about this time.
    @State private var going = 0
    @State private var before = 0

    var body: some View {
        NavigationStack {
            Grouped {
                if let held { rows(held) } else if let failure { Trouble(failure, retry: load) } else { Skeleton() }
            }
            .animation(.snappy, value: said.count)
            .screen(title)
            .toolbar { if !running { ToolbarItem(placement: .cancellationAction) { CloseButton() } } }
            .safeAreaBar(edge: .bottom) { foot.padding(.horizontal, 20).padding(.vertical, 12) }
            .interactiveDismissDisabled(running)
            .task { await load() }
        }
        .presentationDetents([.medium, .large])
        .onDisappear { if !said.isEmpty { session.changes += 1; done() } }
    }

    private var title: String {
        switch order.deed { case .label: T.mrLabels; case .assign: T.manyAssign; case .milestone: T.mrMilestone; case .close: T.manyClose; case .reopen: T.issueReopen }
    }

    /// Asked for and not yet through.
    private func waiting(_ held: [Held]) -> [Held] { order.deed.parted(held).touched.filter { said[$0.id] != .some(nil) } }

    @ViewBuilder private func rows(_ held: [Held]) -> some View {
        let (touched, left) = order.deed.parted(held), failed = touched.filter { said[$0.id].flatMap(\.self) != nil }
        let over = !running && !said.isEmpty, missed = over ? touched.filter { said[$0.id] == nil } : []
        if touched.isEmpty { Blank(.checks, T.manyNothing, T.manyNothingText) }
        if over, !failed.isEmpty { Part(T.manyFailed(count: failed.count)) { ForEach(failed) { row($0) { Text((said[$0.id].flatMap(\.self))?.words ?? "").foregroundStyle(Theme.bad) } } } }
        if !missed.isEmpty { Part(T.manyStopped(count: missed.count)) { ForEach(missed) { row($0, change) } } }
        let rest = over ? touched.filter { said[$0.id] == .some(nil) } : touched
        if !rest.isEmpty { Part(over ? T.manyDone(count: rest.count) : T.manyWill(count: rest.count), footer: held.count < order.things.count ? T.manyGone(count: order.things.count - held.count) : nil) { ForEach(rest) { row($0, change) } } }
        if !left.isEmpty, !over { Part(T.manyStay(count: left.count)) { ForEach(left) { h in row(h) { Text($0.state == "merged" ? T.manyMerged : T.manyAlready) }.opacity(0.6) } } }
    }

    private func row(_ h: Held, @ViewBuilder _ foot: (Held) -> some View) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(h.id).font(.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head)
                Text(h.title).lineLimit(2)
                foot(h).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if let answer = said[h.id] {
                Image(icon: answer == nil ? .circleCheckFilled : .circleXFilled).font(.title3).foregroundStyle(answer == nil ? Theme.ok : Theme.bad).transition(.scale.combined(with: .opacity))
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// From what to what.
    @ViewBuilder private func change(_ h: Held) -> some View {
        switch order.deed {
        case let .label(add, remove):
            let own = Set(h.labels.map(\.name))
            Flow(spacing: 8) {
                ForEach(add.filter { !own.contains($0) }, id: \.self) { chip($0, "+", Theme.ok) }
                ForEach(remove.filter(own.contains), id: \.self) { chip($0, "−", Theme.bad) }
            }
        case let .assign(user): turn(h.assignees.isEmpty ? T.commonNobody : h.assignees.map(\.name).joined(separator: ", "), user?.name ?? T.commonNobody)
        case let .milestone(m): turn(h.milestone?.title ?? T.milestoneNone, m?.title ?? T.milestoneNone)
        case .close: turn(T.stateOpen, T.stateClosed)
        case .reopen: turn(T.stateClosed, T.stateOpen)
        }
    }
    private func turn(_ from: String, _ to: String) -> some View { Text("\(Text(from).strikethrough()) → \(Text(to).foregroundStyle(.primary))").accessibilityLabel("\(from) → \(to)") }
    private func chip(_ name: String, _ sign: String, _ color: Color) -> some View {
        HStack(spacing: 4) { Text(sign).fontWeight(.semibold).foregroundStyle(color); LabelChip(order.looks.first { $0.name == name } ?? GitLabAPI.Label(name: name, color: "#8E8A9A")) }
    }

    @ViewBuilder private var foot: some View {
        let left = held.map(waiting) ?? [], over = !said.isEmpty
        if running {
            HStack(spacing: 16) {
                let n = said.count - before
                VStack(alignment: .leading, spacing: 6) { Text(T.manyGoing(done: String(n), total: String(going))).font(.subheadline).monospacedDigit(); ProgressView(value: Double(n), total: Double(max(going, 1))) }
                Button(T.manyStop) { stopping = true }.softButton(bad: true).disabled(stopping)
            }
        } else if !left.isEmpty {
            Button { Task { await go(left) } } label: { Text(over ? T.manyAgain : T.manyApply(count: left.count)).frame(maxWidth: .infinity) }.mainButton()
        } else if held != nil {
            Button { dismiss() } label: { Text(T.commonDone).frame(maxWidth: .infinity) }.mainButton()
        }
    }

    private func load() async {
        failure = nil
        do { held = try await session.gitlab.held(order.things) } catch is CancellationError {} catch { failure = error as? Failure ?? .unreadable("\(error)") }
    }

    private func go(_ some: [Held]) async {
        for h in some { said[h.id] = nil }
        (before, going, stopping, running) = (said.count, some.count, false, true)
        await session.gitlab.do(order.deed, to: some) { @MainActor id, failure in
            said[id] = .some(failure)
            return !stopping
        }
        running = false
        guard let held, waiting(held).isEmpty else { return Haptics.failed() }
        Haptics.done()
        work.notice = Notice(T.manyDone(count: said.count), .check, .good)
        dismiss()
    }
}
