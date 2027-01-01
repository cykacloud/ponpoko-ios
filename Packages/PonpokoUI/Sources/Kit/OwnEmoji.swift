import Design
import GitLabAPI
import Markup
import Observation
import SwiftUI

/// Emoji a group has made for itself: pictures by their names. Asked once for each group somebody writes in.
@Observable public final class OwnEmoji {
    private var all: [String: [String: URL]] = [:]
    @ObservationIgnored private var asked: Set<String> = []
    @ObservationIgnored private let gitlab: GitLab
    init(_ gitlab: GitLab) { self.gitlab = gitlab }

    func url(_ name: String) -> URL? { all.values.lazy.compactMap { $0[name] }.first }
    /// Those with this in their names; all of them without it.
    func names(matching word: String) -> [String] { Set(all.values.flatMap(\.keys)).filter { word.isEmpty || $0.contains(word) }.sorted() }

    /// A person's own projects are in no group, and then there is nothing to ask.
    func look(in place: Whereabouts) async { await look(in: place.group ?? place.project.flatMap { $0.contains("/") ? $0.split(separator: "/").dropLast().joined(separator: "/") : nil }) }
    func look(in group: String?) async {
        guard let group, asked.insert(group).inserted else { return }
        guard let found = try? await gitlab.emoji(of: group) else { return }
        if !found.isEmpty { all[group] = found.compactMapValues { gitlab.instance.resolve($0) } }
    }
}

/// An emoji by its name, whoever made it.
struct EmojiSign: View {
    @Environment(Session.self) private var session
    var name: String
    var side: CGFloat
    @State private var image: UIImage?
    @State private var film: Film?
    init(_ name: String, side: CGFloat = 19) { self.name = name; self.side = side }

    var body: some View {
        let url = Emoji.named(name) == nil ? session.emoji.url(name) : nil
        SwiftUI.Group {
            if let sign = Emoji.named(name) { Text(sign) } else if let image, let film { FilmView(film: film, still: image, runs: Film.runsByItself).frame(width: side, height: side) } else if let image { Image(uiImage: image).resizable().scaledToFit().frame(width: side, height: side) } else { Text(":\(name):") }
        }
        .accessibilityLabel(name.replacing("_", with: " "))
        // larger than it stands, so that one that moves is kept whole
        .task(id: url) { if let url { image = await Pictures.shared.picture(url, side: 240, gitlab: session.gitlab); film = Pictures.shared.film(url) } }
    }
}
