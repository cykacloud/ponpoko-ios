import GitLabAPI
import Rounds
import Signs
import SwiftUI
import Texts
import WidgetKit

/// What waits for an answer. `done` draws the button that finishes a to-do: only the widget itself can hold one.
public struct InboxGlance<Done: View>: View {
    @Family private var family
    var sight: Sight<Waiting>
    var done: (Todo) -> Done
    public init(_ sight: Sight<Waiting>, @ViewBuilder done: @escaping (Todo) -> Done) { self.sight = sight; self.done = done }

    public var body: some View {
        if let waiting = sight.value {
            switch family {
            case .accessoryCircular: circle(waiting)
            case .accessoryRectangular: rectangle(waiting)
            case .accessoryInline: Label("\(T.inboxTitle): \(waiting.count)", .inboxFull)
            case .systemSmall: small(waiting)
            default: list(waiting)
            }
        } else { Word(sight.trouble ?? .offline) }
    }

    private func circle(_ w: Waiting) -> some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(icon: w.count == 0 ? .check : .inboxFull).font(.footnote.weight(.semibold)).widgetAccentable()
                Text(String(w.count)).font(.title2.weight(.semibold)).monospacedDigit().contentTransition(.numericText())
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(T.inboxTitle).accessibilityValue(String(w.count))
    }

    private func rectangle(_ w: Waiting) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) { Image(icon: .inboxFull); Text(T.inboxTitle); Spacer(minLength: 0); Text(String(w.count)).monospacedDigit() }.font(.headline).widgetAccentable()
            if w.todos.isEmpty { Text(T.widgetsInboxEmpty).foregroundStyle(.secondary) } else if sight.hidden { Text(T.widgetsHidden).foregroundStyle(.secondary) } else {
                ForEach(w.todos.prefix(2)) { Text($0.words).lineLimit(1).foregroundStyle(.secondary) }
            }
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func small(_ w: Waiting) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                IconDisc(.inboxFull, .blue, size: 32).widgetAccentable()
                Spacer(minLength: 0)
                Text(String(w.count)).font(.largeTitle.weight(.semibold)).monospacedDigit().contentTransition(.numericText())
            }
            Spacer(minLength: 8)
            Text(T.inboxTitle).font(.subheadline.weight(.semibold)).foregroundStyle(.blue).widgetAccentable()
            Text(w.todos.first.map { sight.hidden ? T.widgetsHidden : $0.words } ?? T.widgetsInboxEmpty).font(.footnote).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
        }
        .widgetURL(sight.section(.inbox))
        .accessibilityElement(children: .combine)
    }

    private func list(_ w: Waiting) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Head(title: T.inboxTitle, icon: .inboxFull, color: .blue, count: w.count, who: sight.who, old: sight.old)
            if w.todos.isEmpty { Word(T.widgetsInboxEmpty, .checks) } else if sight.hidden { Word(T.widgetsHidden, .lock) } else {
                Fitting(items: w.todos, most: Line<Face, EmptyView>.most(family), spacing: Line<Face, EmptyView>.gap(family)) { todo in
                    HStack(spacing: 12) {
                        Link(destination: sight.page(todo.targetUrl) ?? sight.section(.inbox)) {
                            Line(title: todo.words, text: [todo.author?.name, todo.phrase.lowercasedFirst].compactMap(\.self).joined(separator: ": ")) { side in
                                Face(name: todo.author?.name ?? "", data: todo.author?.avatarUrl.flatMap { sight.faces[$0] }, size: side)
                            } trail: { EmptyView() }
                        }
                        done(todo)
                    }
                }
            }
        }
        .widgetURL(sight.section(.inbox))
    }
}

private extension Todo { var words: String { target?.title ?? body?.split(whereSeparator: \.isNewline).first.map(String.init) ?? phrase } }

private extension String {
    /// After a colon a phrase goes on in small letters; a name in it keeps its own.
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}
