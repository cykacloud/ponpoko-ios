import Design
import SwiftUI
import Texts
import Vault

public extension Preferences.Place {
    var title: String {
        switch self { case .home: T.homeTitle; case .inbox: T.inboxTitle; case .reviews: T.reviewsTab; case .issues: T.issuesTitle; case .projects: T.projectsTitle; case .pipelines: T.pipelinesTab; case .activity: T.homeActivity; case .snippets: T.snippetsTitle; case .duo: "GitLab Duo"; case .admin: T.adminTitle; case .profile: T.profileTitle; case .settings: T.settingsTitle }
    }
    /// A list whose rows are pages: on a wide screen they stand beside it.
    var isList: Bool { switch self { case .inbox, .reviews, .issues, .projects, .pipelines, .snippets: true; default: false } }
    var icon: Icon {
        switch self { case .home: .home; case .inbox: .inbox; case .reviews: .gitPullRequest; case .issues: .circleDot; case .projects: .folders; case .pipelines: .rocket; case .activity: .activity; case .snippets: .snippet; case .duo: .duo; case .admin: .gears; case .profile: .userFilled; case .settings: .settings }
    }
    var color: Color {
        switch self { case .home: .blue; case .inbox: .blue; case .reviews: .indigo; case .issues: .green; case .projects: .orange; case .pipelines: .teal; case .activity: .pink; case .snippets: .purple; case .duo: .purple; case .admin: .indigo; case .profile: .indigo; case .settings: .gray }
    }
}

public extension Session {
    /// The sections there are for this person: running the instance is for its administrators, and Duo for those GitLab gives it to.
    var offers: [Preferences.Place] { Preferences.Place.allCases.filter { switch $0 { case .admin: runs; case .duo: server.duo == true; default: true } } }
    /// This person runs the instance.
    var runs: Bool { me.isAdmin == true || server.admin == true }
}

public extension Preferences.Card {
    var title: String { switch self { case .attention: T.homeAttention; case .reviews: T.reviewsToReview; case .mine: T.homeMine; case .issues: T.issuesTitle; case .pipelines: T.pipelinesTitle; case .projects: T.projectsTitle; case .activity: T.homeActivity; case .places: T.homePlaces; case .questions: T.questionsTitle; case .filters: T.filtersTitle } }
    var icon: Icon { switch self { case .attention: .layoutGrid; case .reviews: .eye; case .mine: .gitPullRequest; case .issues: .circleDot; case .pipelines: .rocket; case .projects: .folders; case .activity: .activity; case .places: .list; case .questions: .question; case .filters: .filter } }
    var color: Color { switch self { case .attention: .blue; case .reviews: .indigo; case .mine: .purple; case .issues: .green; case .pipelines: .teal; case .projects: .orange; case .activity: .pink; case .places: .gray; case .questions: .cyan; case .filters: .blue } }
}

/// Two lists, what is shown and what isn't: rows move, leave and come back, as in the system's Control Centre settings.
public struct Arranging<Item: Hashable, Extra: View>: View {
    var shownTitle: String
    var hiddenTitle: String
    var note: String?
    var all: [Item]
    var most: Int
    var least: Int
    @Binding var shown: [Item]
    var look: (Item) -> (String, Icon, Color)
    var extra: Extra

    public init(_ shownTitle: String, _ hiddenTitle: String, note: String? = nil, all: [Item], most: Int = .max, least: Int = 0, shown: Binding<[Item]>, look: @escaping (Item) -> (String, Icon, Color), @ViewBuilder extra: () -> Extra = { EmptyView() }) {
        self.shownTitle = shownTitle
        self.hiddenTitle = hiddenTitle
        self.note = note
        self.all = all
        self.most = most
        self.least = least
        _shown = shown
        self.look = look
        self.extra = extra()
    }

    public var body: some View {
        let hidden = all.filter { !shown.contains($0) }
        Grouped {
            Part(shownTitle, footer: note) {
                ForEach(shown, id: \.self) { item in row(item) }
                    .onMove { shown.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { if shown.count - $0.count >= least { shown.remove(atOffsets: $0) } }
                    .deleteDisabled(shown.count <= least)
            }
            extra
            if !hidden.isEmpty {
                Part(hiddenTitle) {
                    ForEach(hidden, id: \.self) { item in
                        Button { Haptics.tap(); withAnimation { shown.append(item) } } label: {
                            HStack(spacing: 16) { Image(icon: .plusFilled).font(.title3).foregroundStyle(.white, .green).symbolRenderingMode(.palette); row(item) }
                        }
                        .disabled(shown.count >= most)
                        .opacity(shown.count >= most ? 0.4 : 1)
                    }
                }
            }
        }
        .environment(\.editMode, .constant(.active))
    }

    private func row(_ item: Item) -> some View { let l = look(item); return TileLabel(l.0, l.1, l.2) }
}

/// Which cards stand on the home screen and in what order.
public struct ArrangeCards: View {
    @Environment(Workspace.self) private var work
    @Environment(Session.self) private var session
    @State private var asking = false
    @State private var filtering = false
    public init() {}
    public var body: some View {
        @Bindable var work = work
        let all = Preferences.Card.allCases.filter { $0 != .questions || session.server.has(.glql) }
        Arranging(T.homeShown, T.homeHidden, all: all, shown: Binding { work.preferences.cards.filter(all.contains) } set: { work.preferences.cards = $0 }) { ($0.title, $0.icon, $0.color) }
            .screen(T.homeArrange)
            .safeAreaBar(edge: .bottom) {
                HStack(spacing: 12) {
                    Button { filtering = true } label: { Label(T.filtersNew, .plus) }.softButton()
                    if session.server.has(.glql) { Button { asking = true } label: { Label(T.questionsNew, .plus) }.softButton() }
                }
                .padding(.vertical, 8)
            }
            .sheet(isPresented: $filtering) { SieveEditor() }
            .sheet(isPresented: $asking) { QuestionEditor() }
    }
}
