import GitLabAPI
import Signs
import SwiftUI
import Texts

@main struct WatchApp: App {
    @State private var band = Band.shared
    var body: some Scene {
        WindowGroup { Home().id(band.turn).environment(band).tint(Theme.accent).environment(\.locale, T.locale) }
    }
}

/// Where each thing stands, one tap away: to-dos, what waits for a review, pipelines.
struct Home: View {
    @Environment(Band.self) private var band
    @Environment(\.scenePhase) private var phase
    @State private var way = NavigationPath(Launch.way)
    @State private var waits: Int?
    @State private var asks: Int?

    var body: some View {
        NavigationStack(path: $way) {
            SwiftUI.Group {
                if let account = band.account {
                    List {
                        door(.inbox, T.inboxTitle, .inboxFull, .blue, waits)
                        door(.reviews, T.reviewsToReview, .gitMerge, .purple, asks)
                        door(.pipelines, T.pipelinesTitle, .rocket, .teal, nil)
                        if band.roster.accounts.count > 1 {
                            NavigationLink(value: Page.accounts) { VStack(alignment: .leading) { Text(account.user.name); Text(account.instance.name).font(.footnote).foregroundStyle(.secondary) } }
                        }
                    }
                } else {
                    Word(.user, T.watchSignIn, T.watchSignInText)
                }
            }
            .navigationTitle("Ponpoko")
            .task(id: "\(phase) \(way.count) \(band.account?.id.uuidString ?? "")") { if phase == .active, way.isEmpty { await count() } }
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .inbox: Inbox()
                case .reviews: Reviews()
                case .pipelines: Pipelines()
                case .accounts: Accounts()
                case let .errand(e): ErrandPage(errand: e)
                case let .review(project, iid): ReviewPage(project: ProjectID(path: project), iid: iid)
                case let .pipeline(beat): PipelinePage(beat: beat)
                }
            }
        }
    }

    private func door(_ page: Page, _ title: String, _ icon: Signs.Icon, _ color: Color, _ count: Int?) -> some View {
        NavigationLink(value: page) {
            HStack(spacing: 10) {
                IconTile(icon, color, size: 28)
                Text(title).lineLimit(2)
                Spacer(minLength: 0)
                if let count, count > 0 { Text(String(count)).monospacedDigit().foregroundStyle(.secondary).contentTransition(.numericText()) }
            }
        }
    }

    /// The same that the lists will show, so they open full.
    private func count() async {
        guard let account = band.account else { return }
        waits = band.glimpses.kept(.inbox, of: account.id, as: [Wrist.Errand].self)?.value.count
        asks = band.glimpses.kept(.reviews, of: account.id, as: [Brief].self)?.value.count
        async let errands = band.fresh(.inbox) { try await $0.page(Calls.errands(), 1, size: 40).items }.value
        async let briefs = band.fresh(.reviews) { try await $0.reviews().toReview }.value
        let (a, b) = await (errands, briefs)
        withAnimation { if let a { waits = a.count }; if let b { asks = b.count } }
    }
}

enum Page: Hashable { case inbox, reviews, pipelines, accounts, errand(Wrist.Errand), review(String, Int), pipeline(Wrist.Beat) }

struct Accounts: View {
    @Environment(Band.self) private var band
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        List(band.roster.accounts) { a in
            Button { band.chosen = a.id; dismiss() } label: {
                HStack {
                    VStack(alignment: .leading) { Text(a.user.name); Text(a.instance.name).font(.footnote).foregroundStyle(.secondary) }
                    Spacer()
                    if a.id == band.account?.id { Image(icon: .check).foregroundStyle(Theme.accent) }
                }
            }
            .accessibilityAddTraits(a.id == band.account?.id ? .isSelected : [])
        }
        .navigationTitle(T.watchAccount)
    }
}

/// Arguments for pictures: a page to stand on, without a finger.
enum Launch {
    static var way: [Page] {
        #if DEBUG
        let all = ProcessInfo.processInfo.arguments
        guard let i = all.firstIndex(of: "-page"), all.indices.contains(i + 1) else { return [] }
        switch all[i + 1] {
        case "inbox": return [.inbox]
        case "reviews": return [.reviews]
        case "pipelines": return [.pipelines]
        case "review": return [.reviews, .review("hoshi/planetarium", 214)]
        case "pipeline": return [.pipelines, .pipeline(Wrist.Beat(id: "gid://gitlab/Ci::Pipeline/9215", project: "hoshi/planetarium", name: "Planetarium", status: "failed", ref: "main", at: .now))]
        default: return []
        }
        #else
        []
        #endif
    }
}
