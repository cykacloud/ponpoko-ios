import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// ⌘K: everything by typing. Arrows move, Return opens, Escape leaves.
public struct Palette: View {
    @Environment(Session.self) private var session
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.dynamicTypeSize) private var type
    @State private var text = ""
    @State private var top = Top()
    @State private var asking = false
    @State private var picked = 0
    @State private var height: CGFloat = 0
    var commands: [Command]
    /// The page the palette was called from: `!12` is of its project.
    var here: Place?
    var open: (Place) -> Void
    var close: () -> Void

    public init(_ commands: [Command], here: Place?, open: @escaping (Place) -> Void, close: @escaping () -> Void) { self.commands = commands; self.here = here; self.open = open; self.close = close }

    private struct Choice: Identifiable { var id: String; var title: String; var about: String?; var icon: Icon; var color: Color; var keys: String?; var run: () -> Void }
    private struct Shelf: Identifiable { var id: String; var choices: [Choice] }

    private var word: String { text.trimmingCharacters(in: .whitespaces) }

    private var shelves: [Shelf] {
        func command(_ c: Command) -> Choice { Choice(id: "command " + c.id, title: c.title, icon: c.icon, color: c.color, keys: c.keys, run: c.run) }
        func page(_ place: Place, _ title: String, _ about: String?) -> Choice { Choice(id: "\(place)", title: title, about: about, icon: place.icon, color: place.color) { open(place) } }
        let visits = session.visits.filter { $0.place != here }
        guard !word.isEmpty else {
            return [Shelf(id: T.menuRecent, choices: visits.prefix(6).map { page($0.place, $0.title, $0.place.reference) }), Shelf(id: T.menuCommands, choices: commands.map(command))].filter { !$0.choices.isEmpty }
        }
        let direct = Place(typed: word, on: session.instance, in: here?.space?.project)
        let known = visits.filter { $0.title.localizedStandardContains(word) || $0.place.reference?.localizedStandardContains(word) == true }.prefix(4)
        let seen = Set(known.map(\.place))
        var all: [Shelf] = []
        if let direct { all.append(Shelf(id: "", choices: [Choice(id: "direct", title: T.searchOpen(what: word), icon: .arrowRight, color: .blue) { open(direct) }])) }
        all += [
            Shelf(id: T.menuCommands, choices: commands.found(by: word).prefix(5).map(command)),
            Shelf(id: T.menuRecent, choices: known.map { page($0.place, $0.title, $0.place.reference) }),
        ]
        // what is known already isn't shown twice
        func fresh(_ name: String, _ choices: [Choice]) { let own = choices.filter { c in !seen.contains { "\($0)" == c.id } }; if !own.isEmpty { all.append(Shelf(id: name, choices: own)) } }
        fresh(T.projectsTitle, top.projects.map { page(.project(ProjectID(path: $0.pathWithNamespace)), $0.name, $0.pathWithNamespace) })
        fresh(T.reviewsTitle, top.reviews.map { page($0.place, $0.title, $0.place.reference) })
        fresh(T.issuesTitle, top.issues.map { page(.issue(ProjectID(path: $0.path), $0.iid), $0.title, $0.references?.full) })
        fresh(T.searchPeople, top.people.map { page(.user($0.username), $0.name, "@" + $0.username) })
        return all.filter { !$0.choices.isEmpty }
    }

    public var body: some View {
        let shelves = shelves, choices = shelves.flatMap(\.choices)
        ZStack(alignment: .top) {
            Color.black.opacity(0.15).ignoresSafeArea().onTapGesture(perform: close).accessibilityHidden(true)
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Image(icon: .search).font(.title3).foregroundStyle(.secondary).accessibilityHidden(true)
                    KeyField(prompt: T.menuPrompt, text: $text) { key in
                        switch key {
                        case .up: picked = max(picked - 1, 0)
                        case .down: picked = min(picked + 1, max(choices.count - 1, 0))
                        case .escape: close()
                        case .go: if choices.indices.contains(picked) { take(choices[picked]) }
                        }
                    }
                    if asking { ProgressView() }
                    Button(action: close) { Image(icon: .circleXFilled).font(.title3).foregroundStyle(.tertiary) }.buttonStyle(.plain).accessibilityLabel(T.commonCancel)
                }
                .padding(.horizontal, 20).padding(.vertical, 12)
                Divider()
                ScrollViewReader { reader in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(shelves) { shelf in
                                if !shelf.id.isEmpty { Text(shelf.id).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 4).accessibilityAddTraits(.isHeader) }
                                ForEach(shelf.choices) { c in row(c, on: choices.indices.contains(picked) && choices[picked].id == c.id) }
                            }
                            if shelves.isEmpty, !asking { Text(T.menuNothing).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 40) }
                        }
                        .padding(8)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                    }
                    .frame(maxHeight: min(max(height, 80), 480))
                    .onChange(of: picked) { if choices.indices.contains(picked) { reader.scrollTo(choices[picked].id) } }
                }
            }
            .frame(maxWidth: 640)
            .glassEffect(.regular, in: .rect(cornerRadius: 24))
            .clipShape(.rect(cornerRadius: 24))
            .padding(.horizontal, 16).padding(.top, 48)
            .accessibilityAddTraits(.isModal)
        }
        .onChange(of: text) { picked = 0 }
        .task(id: word) { await ask() }
        .transition(still ? .opacity : .opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
    }

    private func row(_ c: Choice, on: Bool) -> some View {
        Button { take(c) } label: {
            HStack(spacing: 12) {
                IconTile(c.icon, c.color)
                VStack(alignment: .leading, spacing: 0) {
                    Text(c.title).lineLimit(type.isAccessibilitySize ? 2 : 1)
                    if let about = c.about { Text(about).font(.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
                }
                Spacer(minLength: 8)
                if let keys = c.keys, !type.isAccessibilitySize { Text(keys).font(.subheadline).foregroundStyle(.secondary) }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(on ? Theme.accent.opacity(0.15) : .clear, in: .rect(cornerRadius: 12))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? .isSelected : [])
        .id(c.id)
    }

    private func take(_ c: Choice) { close(); c.run() }

    private func ask() async {
        guard word.count > 2 else { top = Top(); asking = false; return }
        asking = true
        guard (try? await Task.sleep(for: .milliseconds(250))) != nil else { return }
        let found = try? await Top.find(word, session.gitlab)
        guard !Task.isCancelled else { return }
        top = found ?? Top()
        asking = false
    }
}
