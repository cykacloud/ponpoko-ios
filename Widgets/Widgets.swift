import AppIntents
import GitLabAPI
import Glance
import Rounds
import Signs
import SwiftUI
import Texts
import Vault
import WidgetKit

@main
struct PonpokoWidgets: WidgetBundle {
    var body: some Widget {
        InboxWidget()
        RunWidget()
        ReviewsWidget()
        DaysWidget()
        FilterWidget()
        QuestionWidget()
        RunLive()
        InboxControl()
        NewIssueControl()
        SearchControl()
    }
}

private let shapes: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular]

struct InboxWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "inbox", intent: InboxSetup.self, provider: Provider<InboxSetup, Waiting>(sample: Samples.waiting) { $0.account?.id } ask: { _, outpost, account in
            (await outpost.look(.inbox, account) { try await $0.waiting() }, nil)
        } people: { $0.todos.prefix(7).map(\.author) }) { m in
            InboxGlance(m.sight) { todo in
                if let account = m.sight.account {
                    Button(intent: FinishTodo(todo.id, of: account)) { Image(icon: .circle).font(.title3).foregroundStyle(.tertiary) }.buttonStyle(.plain).accessibilityLabel(T.widgetsMarkDone)
                }
            }
            .ground()
        }
        .configurationDisplayName(T.inboxTitle).description(T.widgetsInboxAbout)
        .supportedFamilies(shapes + [.accessoryInline])
    }
}

struct RunWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "run", intent: RunSetup.self, provider: Provider<RunSetup, Run?>(sample: Samples.run) { $0.project?.account } ask: { setup, outpost, account in
            let project = setup.project?.path, branch = setup.branch?.trimmingCharacters(in: .whitespaces), ref = branch?.isEmpty == false ? branch : nil
            return (await outpost.look(.run(project: project, ref: ref), account) { try await $0.run(in: project, ref: ref) }, nil)
        } life: { $0??.flow.going == true ? 5 * 60 : 30 * 60 }) { m in RunGlance(m.sight, now: m.date).ground() }
            .configurationDisplayName(T.widgetsRunTitle).description(T.widgetsRunAbout)
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct ReviewsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "reviews", intent: ReviewsSetup.self, provider: Provider<ReviewsSetup, Reviews>(sample: Samples.reviews) { $0.account?.id } ask: { _, outpost, account in
            (await outpost.look(.reviews, account) { try await $0.reviews() }, nil)
        } people: { $0.toReview.prefix(7).map(\.author) }) { m in ReviewsGlance(m.sight, mine: m.setup.which == .mine).ground() }
            .configurationDisplayName(T.reviewsTitle).description(T.widgetsReviewsAbout)
            .supportedFamilies(shapes)
    }
}

struct DaysWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "days", intent: DaysSetup.self, provider: Provider<DaysSetup, Days>(sample: Samples.days) { $0.account?.id } ask: { _, outpost, account in
            let known = outpost.glimpses.kept(.days, of: account.id, as: Days.self)?.value
            return (await outpost.look(.days, account) { try await $0.days(of: account.user.id, 140, known: known, most: 40) }, nil)
        } life: { days in (days?.counts.count ?? 0) < 140 ? 15 * 60 : 60 * 60 }) { m in DaysGlance(m.sight, now: m.date).ground() }
            .configurationDisplayName(T.widgetsDaysTitle).description(T.widgetsDaysAbout)
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct FilterWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "filter", intent: SieveSetup.self, provider: Provider<SieveSetup, Found>(sample: Samples.found) { $0.filter?.account } ask: { setup, outpost, account in
            let known = outpost.sieves(of: account.id)
            guard let sieve = setup.filter.map({ f in known.first { $0.id == f.id } }) ?? known.first else { return ((nil, nil, nil), setup.filter == nil ? .chooseFilter : .missing) }
            return (await outpost.look(.filter(sieve.id), account) { try await $0.caught(by: sieve, me: account.user.username).found }, nil)
        }) { m in AnswerGlance(m.setup.filter?.name ?? T.widgetsFilterTitle, filter: m.setup.filter?.id, m.sight).ground() }
            .configurationDisplayName(T.widgetsFilterTitle).description(T.widgetsFilterAbout)
            .supportedFamilies(shapes)
    }
}

struct QuestionWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "question", intent: QuestionSetup.self, provider: Provider<QuestionSetup, Found>(sample: Samples.found) { $0.question?.account } ask: { setup, outpost, account in
            let known = outpost.questions(of: account.id)
            guard let question = setup.question.map({ q in known.first { $0.id == q.id } }) ?? known.first else { return ((nil, nil, nil), setup.question == nil ? .choose : .missing) }
            return (await outpost.look(.question(question.id), account) { try await $0.get(Calls.glql(question.glql.block)) }, nil)
        }) { m in AnswerGlance(m.setup.question?.name ?? T.widgetsQuestionTitle, id: m.setup.question?.id, m.sight).ground() }
            .configurationDisplayName(T.widgetsQuestionTitle).description(T.widgetsQuestionAbout)
            .supportedFamilies(shapes)
    }
}

/// Made up, for the system's gallery.
enum Samples {
    private static func read<T: Decodable>(_ text: String) -> T { try! GitLab.read(T.self, from: Data(text.utf8)) }
    private static func person(_ id: Int, _ name: String) -> String { #"{"id":\#(id),"username":"\#(name.lowercased())","name":"\#(name)"}"# }
    private static func todo(_ id: Int, _ who: String, _ action: String, _ title: String) -> String {
        #"{"id":\#(id),"action_name":"\#(action)","target_type":"MergeRequest","target_url":"https://gitlab.example","state":"pending","created_at":"2026-12-26T10:00:00Z","author":\#(person(id, who)),"target":{"title":"\#(title)"}}"#
    }
    static let waiting = Waiting(count: 4, todos: [
        read(todo(1, "Mika", "review_requested", "Draw the sky in tiles")), read(todo(2, "Juno", "mentioned", "Moon phases are upside down")),
        read(todo(3, "Taro", "build_failed", "Follow the space station")), read(todo(4, "Ines", "assigned", "Red light in settings")),
    ])
    private static func job(_ id: Int, _ status: String) -> Flow.Step { read(#"{"id":\#(id),"name":"job","status":"\#(status)","allow_failure":false,"playable":false,"retryable":false,"cancelable":false}"#) }
    static let run: Run? = {
        let start = Date.now.addingTimeInterval(-190).formatted(.iso8601)
        let pipeline: Pipeline = read(#"{"id":1,"status":"running","ref":"main","sha":"a","created_at":"\#(start)","started_at":"\#(start)"}"#)
        let stages = [Flow.Stage(name: "build", status: "success", jobs: [job(1, "success")]), .init(name: "test", status: "running", jobs: [job(2, "success"), job(3, "running")]), .init(name: "deploy", status: "created", jobs: [job(4, "created")])]
        return Run(project: "hoshi/planetarium", name: "planetarium", flow: Flow(pipeline: pipeline, stages: stages, downstream: [], cancelable: true, retryable: false), typical: 300)
    }()
    private static func brief(_ iid: Int, _ who: String, _ title: String, _ pipeline: String) -> String {
        #"{"project":"hoshi/planetarium","iid":\#(iid),"title":"\#(title)","draft":false,"state":"opened","web_url":"https://gitlab.example","author":\#(person(iid, who)),"reviewers":[],"created_at":"\#(Date.now.addingTimeInterval(-Double(iid) * 60).formatted(.iso8601))","source":"a","target":"main","comments":2,"conflicts":false,"approved":\#(iid % 2 == 0),"pipeline":"\#(pipeline)","labels":[]}"#
    }
    static let reviews: Reviews = {
        let list = #"[\#(brief(214, "Mika", "Draw the sky in tiles", "success")),\#(brief(215, "Taro", "Follow the space station", "failed")),\#(brief(76, "Ines", "Saturn's rings seen edge-on", "running"))]"#
        return read(#"{"to_review":\#(list),"assigned":[],"created":\#(list)}"#)
    }()
    static let days = Days(counts: Dictionary(uniqueKeysWithValues: Days.last(150).enumerated().map { i, day in (day, i % 7 > 4 ? 0 : (i &* 7919) % 11) }))
    static let found: Found = read(##"{"data":{"count":7,"nodes":[{"id":"1","title":"Moon phases are upside down","reference":"#31","state":"OPEN"},{"id":"2","title":"Names overlap when zoomed out","reference":"#28","state":"OPEN"},{"id":"3","title":"Red light in settings","reference":"#24","state":"closed"}]},"fields":[]}"##)
}
