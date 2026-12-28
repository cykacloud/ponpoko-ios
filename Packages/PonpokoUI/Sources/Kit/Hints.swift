import Design
import GitLabAPI
import Observation
import SwiftUI
import Texts

/// Something that finishes what is being written: a command, somebody's name, a label.
struct Hint: Identifiable {
    enum Sign { case person(User), dot(Color), icon(Icon), none }
    var id: String
    var title: String
    var more: String = ""
    var about: String = ""
    var sign = Sign.none
    /// What goes into the text in place of what there is.
    var text: String
}

/// Looks for hints: commands are known at once, the rest is asked of the server a moment after the last letter.
@Observable final class Hinter {
    private(set) var hints: [Hint] = []
    /// The one the arrows of a hardware keyboard have come to.
    private(set) var picked: Int?
    private(set) var actions: [QuickAction] = []
    @ObservationIgnored private var statuses: [WorkStatus] = []
    @ObservationIgnored private var kind: Unfinished.Kind?

    /// The commands of what is talked about; without a talk a text has none.
    func learn(_ talk: Talk?, _ session: Session) async {
        guard let talk, actions.isEmpty, session.canWrite, let path = try? await talk.home() else { return }
        actions = await session.gitlab.quickActions(talk.subject, path: path)
        if actions.contains(where: { $0.takes == .status }), case let .issue(_, iid) = talk.subject { statuses = (try? await session.gitlab.standing(path, iid))?.statuses ?? [] }
    }

    func look(for begun: Unfinished?, in place: Whereabouts, _ talk: Talk?, _ session: Session) async {
        guard let begun, let space = place.project.map({ Space.project(ProjectID(path: $0)) }) ?? place.group.map(Space.group) else { return show([]) }
        let word = begun.word.lowercased()
        func has(_ all: String...) -> Bool { word.isEmpty || all.contains { $0.localizedStandardContains(word) } }
        // until the server answers, what is already here and still fits
        show(kind == begun.kind ? hints.filter { has($0.title, $0.more) } : [])
        kind = begun.kind
        switch begun.kind {
        case .command: show(commands(word))
        case .status: show(statuses.filter { has($0.name) && $0.name.lowercased() != word.trimmingCharacters(in: .init(charactersIn: "\"")) }.map { .init(id: $0.id, title: $0.name, sign: .dot(Color(css: $0.color ?? "") ?? Theme.text3), text: "\"\($0.name)\"") })
        case .person:
            // those already in the talk are who one answers
            let near = (talk?.people ?? []).filter { has($0.name, $0.username) }
            if !near.isEmpty { show(near.map(person)) }
            await ask(word) {
                let found = try await session.gitlab.page(Calls.members(in: space, search: begun.word.isEmpty ? nil : begun.word), 1, size: 12).items
                return near.map(self.person) + found.filter { u in !near.contains { $0.username == u.username } }.map(self.person)
            }
        case .label:
            await ask(word) {
                try await session.gitlab.page(Calls.labels(in: space).with(["search": begun.word.isEmpty ? nil : begun.word]), 1, size: 12).items.filter { has($0.name) }.map { .init(id: $0.name, title: $0.name, about: $0.description ?? "", sign: .dot(Color(css: $0.color) ?? Theme.text3), text: Unfinished.quoted("~", $0.name) + " ") }
            }
        case .milestone:
            await ask(word) {
                try await session.gitlab.page(Calls.milestones(in: space, search: begun.word.isEmpty ? nil : begun.word), 1, size: 12).items.map { .init(id: String($0.id), title: $0.title, about: Day.span($0.startDate, $0.dueDate) ?? "", sign: .icon(.flag), text: Unfinished.quoted("%", $0.title) + " ") }
            }
        case .iteration:
            await ask(word) {
                let path = try await session.way(to: space)
                return try await session.gitlab.iterations(in: space, path: path, state: "opened").items.filter { has($0.name, $0.cadence?.title ?? "") }.map { .init(id: String($0.id), title: $0.name, about: $0.cadence?.title ?? "", sign: .icon(.iteration), text: "*iteration:\($0.id)") }
            }
        }
    }

    /// The arrows go round the list.
    func step(_ by: Int) { if !hints.isEmpty { picked = picked.map { ($0 + by + hints.count) % hints.count } ?? (by > 0 ? 0 : hints.count - 1) } }

    private func ask(_ word: String, _ question: () async throws -> [Hint]) async {
        if !word.isEmpty { guard (try? await Task.sleep(for: .milliseconds(200))) != nil else { return } }
        let found = try? await question()
        if !Task.isCancelled { show(found ?? []) }
    }

    private func show(_ new: [Hint]) { picked = nil; hints = new }
    private func person(_ u: User) -> Hint { .init(id: "@" + u.username, title: u.name, more: "@" + u.username, sign: .person(u), text: "@\(u.username) ") }

    /// What people reach for most stands first, the rest as the server has it.
    private static let first = ["assign", "label", "close", "reopen", "status", "milestone", "request_review", "approve", "merge", "iteration", "due", "spend"]
    private func commands(_ word: String) -> [Hint] {
        func rank(_ a: QuickAction) -> Int? {
            if word.isEmpty { return Self.first.firstIndex(of: a.name) ?? Self.first.count }
            if a.name.hasPrefix(word) { return 0 }
            if a.aliases.contains(where: { $0.hasPrefix(word) }) { return 1 }
            return word.count > 1 && (a.name.contains(word) || T.command(a.name)?.localizedStandardContains(word) == true) ? 2 : nil
        }
        let found = actions.enumerated().compactMap { n, a in rank(a).map { (a, $0, n) } }.sorted { ($0.1, $0.2) < ($1.1, $1.2) }.map(\.0)
        // written to its end, and nothing goes after it
        if found.first?.name == word, found[0].takesNothing { return [] }
        return found.map { a in .init(id: a.name, title: "/" + a.name, more: a.params.joined(separator: " "), about: T.command(a.name) ?? a.about ?? "", text: "/" + a.name + (a.takesNothing ? "" : " ")) }
    }
}

/// The hints over the keyboard, three of them seen at a time, two when letters are large: the text has to be seen as well.
struct HintList: View {
    var hinter: Hinter
    var take: (Hint) -> Void
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .subheadline) private var row: CGFloat = 48

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(hinter.hints.enumerated()), id: \.element.id) { n, hint in
                        Button { take(hint) } label: { line(hint).background(n == hinter.picked ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 12)) }.buttonStyle(.plain).id(hint.id)
                    }
                }
                .padding(4)
            }
            .onChange(of: hinter.picked) { if let n = hinter.picked, hinter.hints.indices.contains(n) { reader.scrollTo(hinter.hints[n].id) } }
        }
        .frame(height: min(CGFloat(hinter.hints.count), type.isAccessibilitySize ? 2.4 : 3.4) * row + 8)
        .scrollBounceBehavior(.basedOnSize)
        .clipShape(.rect(cornerRadius: 20))
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .padding(.horizontal, 16)
        .accessibilityElement(children: .contain).accessibilityLabel(T.commandHints)
    }

    private func line(_ hint: Hint) -> some View {
        HStack(spacing: 12) {
            switch hint.sign {
            case let .person(u): Avatar(u, size: 28)
            case let .dot(color): Circle().fill(color).frame(width: 12, height: 12).frame(width: 20)
            case let .icon(icon): Image(icon: icon).foregroundStyle(.secondary).frame(width: 20)
            case .none: EmptyView()
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(hint.title).font(.subheadline.weight(.medium)).foregroundStyle(.primary).layoutPriority(1)
                    if !hint.more.isEmpty { Text(hint.more).font(.footnote).foregroundStyle(.secondary) }
                }
                if !hint.about.isEmpty { Text(hint.about).font(.footnote).foregroundStyle(.secondary) }
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).frame(height: row).contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
