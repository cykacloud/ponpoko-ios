// Made by tools/common.py from common/server.json and common/actions.json. Don't edit it here.
public extension Server {
    enum Feature: String, Sendable, CaseIterable {
        /// A review written as drafts and sent at once.
        case draftReviews
        /// Changes pushed over a websocket.
        case live
        /// Pipelines pushed over the same websocket.
        case livePipelines
        /// Queries over issues and merge requests: glql blocks and saved ones.
        case glql
        /// What is in conflict, file by file.
        case readConflicts
        /// Conflicts settled through GraphQL.
        case resolveConflicts
        /// A to-do put off until later.
        case snoozeTodos
        /// Issues and epics as one thing.
        case workItems
        /// The Planner role.
        case planner
        /// A CI variable whose value is never shown again.
        case hiddenVariables
        /// Talks with GitLab Duo that are kept.
        case duoTalks
        /// What a webhook has sent.
        case hookEvents
        /// Colours of messages to everybody.
        case bannerColours
        /// Pictures of designs by a token; before it only a browser that is signed in gets them.
        case designs
        /// Pushes to phones, where the administrator has switched them on.
        case pushes
    }

    /// The oldest version the app promises to work with.
    static let oldest: Version = "17.0"

    internal static let since: [Feature: Version] = [
        .draftReviews: "15.10",
        .live: "17.0",
        .livePipelines: "17.10",
        .glql: "18.7",
        .readConflicts: "19.4",
        .resolveConflicts: "19.6",
        .snoozeTodos: "17.9",
        .workItems: "17.0",
        .planner: "17.7",
        .hiddenVariables: "17.6",
        .duoTalks: "17.10",
        .hookEvents: "17.4",
        .bannerColours: "17.6",
        .designs: "19.3",
        .pushes: "19.3",
    ]
}

extension QuickAction {
    enum Ground: Sendable { case issue, mergeRequest, epic }
    static let known: [(action: QuickAction, on: Set<Ground>)] = [
        (.init("assign", "@user"), [.issue, .mergeRequest, .epic]),
        (.init("unassign", "@user"), [.issue, .mergeRequest, .epic]),
        (.init("label", "~label", aliases: ["labels"]), [.issue, .mergeRequest, .epic]),
        (.init("unlabel", "~label", aliases: ["remove_label"]), [.issue, .mergeRequest, .epic]),
        (.init("relabel", "~label"), [.issue, .mergeRequest, .epic]),
        (.init("milestone", "%milestone"), [.issue, .mergeRequest]),
        (.init("remove_milestone"), [.issue, .mergeRequest]),
        (.init("close"), [.issue, .mergeRequest, .epic]),
        (.init("reopen"), [.issue, .mergeRequest, .epic]),
        (.init("title", "<New title>"), [.issue, .mergeRequest, .epic]),
        (.init("estimate", "<1w 3d 2h 14m>", aliases: ["estimate_time"]), [.issue, .mergeRequest]),
        (.init("spend", "<1h 30m>", aliases: ["spent", "spend_time"]), [.issue, .mergeRequest]),
        (.init("todo"), [.issue, .mergeRequest, .epic]),
        (.init("done"), [.issue, .mergeRequest, .epic]),
        (.init("subscribe"), [.issue, .mergeRequest, .epic]),
        (.init("unsubscribe"), [.issue, .mergeRequest, .epic]),
        (.init("react", ":emoji:", aliases: ["award"]), [.issue, .mergeRequest, .epic]),
        (.init("lock"), [.issue, .mergeRequest, .epic]),
        (.init("unlock"), [.issue, .mergeRequest, .epic]),
        (.init("copy_metadata", "#issue | !merge_request"), [.issue, .mergeRequest]),
        (.init("shrug"), [.issue, .mergeRequest, .epic]),
        (.init("tableflip"), [.issue, .mergeRequest, .epic]),
        (.init("due", "<in 2 days | this Friday | December 31st>"), [.issue]),
        (.init("remove_due_date"), [.issue]),
        (.init("confidential"), [.issue, .epic]),
        (.init("relate", "#issue"), [.issue]),
        (.init("duplicate", "#issue"), [.issue]),
        (.init("move", "path/to/project"), [.issue]),
        (.init("clone", "path/to/project"), [.issue]),
        (.init("create_merge_request", "<branch name>"), [.issue]),
        (.init("approve"), [.mergeRequest]),
        (.init("unapprove"), [.mergeRequest]),
        (.init("merge"), [.mergeRequest]),
        (.init("draft"), [.mergeRequest]),
        (.init("ready"), [.mergeRequest]),
        (.init("rebase"), [.mergeRequest]),
        (.init("request_review", "@user", aliases: ["assign_reviewer", "reviewer"]), [.mergeRequest]),
        (.init("unassign_reviewer", "@user", aliases: ["remove_reviewer"]), [.mergeRequest]),
        (.init("target_branch", "<Local branch name>"), [.mergeRequest]),
    ]
}
