import AppIntents
import WidgetKit

// What a person chooses when they hold a widget.

struct InboxSetup: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "setup.inbox"
    @Parameter(title: "entity.account") var account: AccountEntity?
}

struct RunSetup: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "setup.run"
    @Parameter(title: "entity.project") var project: ProjectEntity?
    @Parameter(title: "setup.branch") var branch: String?
}

struct ReviewsSetup: WidgetConfigurationIntent {
    enum Which: String, AppEnum {
        case toReview, mine
        static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "setup.which")
        static let caseDisplayRepresentations: [Which: DisplayRepresentation] = [.toReview: "setup.toReview", .mine: "setup.mine"]
    }
    static let title: LocalizedStringResource = "setup.reviews"
    @Parameter(title: "setup.which", default: .toReview) var which: Which
    @Parameter(title: "entity.account") var account: AccountEntity?
}

struct DaysSetup: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "setup.days"
    @Parameter(title: "entity.account") var account: AccountEntity?
}

struct SieveSetup: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "setup.filter"
    @Parameter(title: "entity.filter") var filter: SieveEntity?
}

struct QuestionSetup: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "setup.question"
    @Parameter(title: "entity.question") var question: QuestionEntity?
}
