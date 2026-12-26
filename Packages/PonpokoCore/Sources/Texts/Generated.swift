// Written by tools/texts.py from common/texts. Do not edit.

extension T {
    /// Report a problem
    public static var aboutIssues: String { say("about.issues") }
    /// Licences
    public static var aboutLicences: String { say("about.licences") }
    /// Source code
    public static var aboutSource: String { say("about.source") }
    /// Free and open. Made by the cyka.cloud team and everybody who joins in.
    public static var aboutText: String { say("about.text") }
    /// Version
    public static var aboutVersion: String { say("about.version") }
    /// Ember
    public static var accentEmber: String { say("accent.ember") }
    /// Graphite
    public static var accentGraphite: String { say("accent.graphite") }
    /// Lagoon
    public static var accentLagoon: String { say("accent.lagoon") }
    /// Moss
    public static var accentMoss: String { say("accent.moss") }
    /// Ocean
    public static var accentOcean: String { say("accent.ocean") }
    /// Rose
    public static var accentRose: String { say("accent.rose") }
    /// Sunset
    public static var accentSunset: String { say("accent.sunset") }
    /// Violet
    public static var accentViolet: String { say("accent.violet") }
    /// Everyone
    public static var activityAll: String { say("activity.all") }
    /// Nothing here yet
    public static var activityEmpty: String { say("activity.empty") }
    /// Mine
    public static var activityMine: String { say("activity.mine") }
    /// Caution
    public static var alertCaution: String { say("alert.caution") }
    /// Important
    public static var alertImportant: String { say("alert.important") }
    /// Note
    public static var alertNote: String { say("alert.note") }
    /// Tip
    public static var alertTip: String { say("alert.tip") }
    /// Warning
    public static var alertWarning: String { say("alert.warning") }
    /// default
    public static var branchDefault: String { say("branch.default") }
    /// Protected
    public static var branchProtected: String { say("branch.protected") }
    /// Copy commit SHA
    public static var commitCopy: String { say("commit.copy") }
    /// No commits
    public static var commitsEmpty: String { say("commits.empty") }
    /// All
    public static var commonAll: String { say("common.all") }
    /// Open in browser
    public static var commonBrowser: String { say("common.browser") }
    /// Cancel
    public static var commonCancel: String { say("common.cancel") }
    /// Close
    public static var commonClose: String { say("common.close") }
    /// Code
    public static var commonCode: String { say("common.code") }
    /// Copied
    public static var commonCopied: String { say("common.copied") }
    /// Copy
    public static var commonCopy: String { say("common.copy") }
    /// Copy link
    public static var commonCopyLink: String { say("common.copyLink") }
    /// Copy reference
    public static var commonCopyRef: String { say("common.copyRef") }
    /// Create
    public static var commonCreate: String { say("common.create") }
    /// Delete
    public static var commonDelete: String { say("common.delete") }
    /// Done
    public static var commonDone: String { say("common.done") }
    /// Edit
    public static var commonEdit: String { say("common.edit") }
    /// Folded
    public static var commonFolded: String { say("common.folded") }
    /// More
    public static var commonMore: String { say("common.more") }
    /// Next
    public static var commonNext: String { say("common.next") }
    /// now
    public static var commonNow: String { say("common.now") }
    /// Showing what was here {time}
    public static func commonOld(time: String) -> String { say("common.old", ["time": time]) }
    /// Unfolded
    public static var commonOpened: String { say("common.opened") }
    /// Picture
    public static var commonPicture: String { say("common.picture") }
    /// Previous
    public static var commonPrevious: String { say("common.previous") }
    /// Try again
    public static var commonRetry: String { say("common.retry") }
    /// Save
    public static var commonSave: String { say("common.save") }
    /// Share
    public static var commonShare: String { say("common.share") }
    /// Task
    public static var commonTask: String { say("common.task") }
    /// Line {line}: {text}
    public static func diffLine(line: String, text: String) -> String { say("diff.line", ["line": line, "text": text]) }
    /// Added, line {line}: {text}
    public static func diffLineAdded(line: String, text: String) -> String { say("diff.lineAdded", ["line": line, "text": text]) }
    /// Removed, line {line}: {text}
    public static func diffLineRemoved(line: String, text: String) -> String { say("diff.lineRemoved", ["line": line, "text": text]) }
    /// new
    public static var diffNew: String { say("diff.new") }
    /// Nothing to show: a binary or an empty file.
    public static var diffNoText: String { say("diff.noText") }
    /// Renamed, nothing else changed.
    public static var diffOnlyRenamed: String { say("diff.onlyRenamed") }
    /// The server didn't send this change: it is too large.
    public static var diffTooLarge: String { say("diff.tooLarge") }
    /// Too many requests
    public static var errorBusy: String { say("error.busy") }
    /// The server asks to wait a little.
    public static var errorBusyText: String { say("error.busyText") }
    /// The server asks to try again {time}.
    public static func errorBusyUntil(time: String) -> String { say("error.busyUntil", ["time": time]) }
    /// Something changed
    public static var errorConflict: String { say("error.conflict") }
    /// It was changed while you were looking. Have a look at the new state.
    public static var errorConflictText: String { say("error.conflictText") }
    /// Not allowed
    public static var errorForbidden: String { say("error.forbidden") }
    /// Your role here doesn't allow this.
    public static var errorForbiddenText: String { say("error.forbiddenText") }
    /// The server refused
    public static var errorInvalid: String { say("error.invalid") }
    /// Nothing here
    public static var errorNotFound: String { say("error.notFound") }
    /// It was deleted or moved, or you have no access to it.
    public static var errorNotFoundText: String { say("error.notFoundText") }
    /// There is no GitLab at this address, or a sign-in page stands in front of it.
    public static var errorNotGitLab: String { say("error.notGitLab") }
    /// No connection
    public static var errorOffline: String { say("error.offline") }
    /// The server doesn't answer. Check the internet or the VPN.
    public static var errorOfflineText: String { say("error.offlineText") }
    /// This token can only read. Sign in with one that has the api scope.
    public static var errorScopeText: String { say("error.scopeText") }
    /// The server has a problem
    public static var errorServer: String { say("error.server") }
    /// The server answered with error {code}.
    public static func errorServerText(code: String) -> String { say("error.serverText", ["code": code]) }
    /// You need to sign in again
    public static var errorSignedOut: String { say("error.signedOut") }
    /// The server no longer accepts this sign-in: it has expired or was revoked.
    public static var errorSignedOutText: String { say("error.signedOutText") }
    /// Unexpected answer
    public static var errorUnreadable: String { say("error.unreadable") }
    /// This GitLab answers in a way the app doesn't know yet. An update may help.
    public static var errorUnreadableText: String { say("error.unreadableText") }
    /// Approved
    public static var eventApproved: String { say("event.approved") }
    /// Closed
    public static var eventClosed: String { say("event.closed") }
    /// Commented
    public static var eventCommented: String { say("event.commented") }
    /// Created {branch}
    public static func eventCreatedBranch(branch: String) -> String { say("event.createdBranch", ["branch": branch]) }
    /// Deleted {branch}
    public static func eventDeleted(branch: String) -> String { say("event.deleted", ["branch": branch]) }
    /// Joined the project
    public static var eventJoined: String { say("event.joined") }
    /// Merged
    public static var eventMerged: String { say("event.merged") }
    /// Opened
    public static var eventOpened: String { say("event.opened") }
    /// Pushed {count} commits to {branch}
    public static func eventPushed(count: Int, branch: String) -> String { say("event.pushed", count: count, ["branch": branch]) }
    /// Reopened
    public static var eventReopened: String { say("event.reopened") }
    /// This isn't text
    public static var fileBinary: String { say("file.binary") }
    /// Copy contents
    public static var fileCopy: String { say("file.copy") }
    /// History
    public static var fileHistory: String { say("file.history") }
    /// Don't wrap lines
    public static var fileNoWrap: String { say("file.noWrap") }
    /// Show as page
    public static var filePage: String { say("file.page") }
    /// Share file
    public static var fileShare: String { say("file.share") }
    /// Show source
    public static var fileSource: String { say("file.source") }
    /// Wrap lines
    public static var fileWrap: String { say("file.wrap") }
    /// Subgroups
    public static var groupSubgroups: String { say("group.subgroups") }
    /// Activity
    public static var homeActivity: String { say("home.activity") }
    /// Arrange cards
    public static var homeArrange: String { say("home.arrange") }
    /// At a glance
    public static var homeAttention: String { say("home.attention") }
    /// Failed pipelines
    public static var homeFailed: String { say("home.failed") }
    /// Hidden
    public static var homeHidden: String { say("home.hidden") }
    /// My merge requests
    public static var homeMine: String { say("home.mine") }
    /// Open {name}
    public static func homeOpen(name: String) -> String { say("home.open", ["name": name]) }
    /// On the home screen
    public static var homeShown: String { say("home.shown") }
    /// Sign in again
    public static var homeSignInAgain: String { say("home.signInAgain") }
    /// Home
    public static var homeTitle: String { say("home.title") }
    /// Mark all as done
    public static var inboxAllDone: String { say("inbox.allDone") }
    /// Mark the whole inbox as done?
    public static var inboxAllDoneAsk: String { say("inbox.allDoneAsk") }
    /// The inbox is empty
    public static var inboxAllDoneDone: String { say("inbox.allDoneDone") }
    /// Assigned
    public static var inboxAssigned: String { say("inbox.assigned") }
    /// Failures
    public static var inboxBuilds: String { say("inbox.builds") }
    /// Done
    public static var inboxDone: String { say("inbox.done") }
    /// All clear
    public static var inboxEmpty: String { say("inbox.empty") }
    /// Nothing done yet
    public static var inboxEmptyDone: String { say("inbox.emptyDone") }
    /// Mentions, reviews and assignments will show up here.
    public static var inboxEmptyText: String { say("inbox.emptyText") }
    /// Mark as done
    public static var inboxMarkDone: String { say("inbox.markDone") }
    /// Mentions
    public static var inboxMentions: String { say("inbox.mentions") }
    /// Reviews
    public static var inboxReviews: String { say("inbox.reviews") }
    /// Show done
    public static var inboxShowDone: String { say("inbox.showDone") }
    /// Show waiting
    public static var inboxShowWaiting: String { say("inbox.showWaiting") }
    /// Inbox
    public static var inboxTitle: String { say("inbox.title") }
    /// Close
    public static var issueClose: String { say("issue.close") }
    /// Confidential
    public static var issueConfidential: String { say("issue.confidential") }
    /// Issue created
    public static var issueCreated: String { say("issue.created") }
    /// Description
    public static var issueDescription: String { say("issue.description") }
    /// New issue
    public static var issueNew: String { say("issue.new") }
    /// Reopen
    public static var issueReopen: String { say("issue.reopen") }
    /// Title
    public static var issueTitle: String { say("issue.title") }
    /// No issues are assigned to you
    public static var issuesEmptyAssigned: String { say("issues.emptyAssigned") }
    /// You have no open issues
    public static var issuesEmptyCreated: String { say("issues.emptyCreated") }
    /// No issues here
    public static var issuesEmptyProject: String { say("issues.emptyProject") }
    /// Title or description
    public static var issuesSearch: String { say("issues.search") }
    /// Issues
    public static var issuesTitle: String { say("issues.title") }
    /// Copy log
    public static var jobCopyLog: String { say("job.copyLog") }
    /// {percent}% covered
    public static func jobCoverage(percent: String) -> String { say("job.coverage", ["percent": percent]) }
    /// First error
    public static var jobFirstError: String { say("job.firstError") }
    /// This job waits for you to start it
    public static var jobManual: String { say("job.manual") }
    /// allowed to fail
    public static var jobMayFail: String { say("job.mayFail") }
    /// There is no log
    public static var jobNoLog: String { say("job.noLog") }
    /// The log will appear once the job starts
    public static var jobNoLogYet: String { say("job.noLogYet") }
    /// Run
    public static var jobPlay: String { say("job.play") }
    /// Find in log
    public static var jobSearch: String { say("job.search") }
    /// Share log
    public static var jobShareLog: String { say("job.shareLog") }
    /// Job
    public static var jobTitle: String { say("job.title") }
    /// To the end
    public static var jobToEnd: String { say("job.toEnd") }
    /// Unlock
    public static var lockOpen: String { say("lock.open") }
    /// To open your GitLab
    public static var lockReason: String { say("lock.reason") }
    /// Activity
    public static var mrActivity: String { say("mr.activity") }
    /// Add to review
    public static var mrAddToReview: String { say("mr.addToReview") }
    /// Approve as well
    public static var mrAndApprove: String { say("mr.andApprove") }
    /// Approval withdrawn
    public static var mrApprovalTaken: String { say("mr.approvalTaken") }
    /// {count} more approvals needed
    public static func mrApprovalsLeft(count: Int) -> String { say("mr.approvalsLeft", count: count, [:]) }
    /// Approve
    public static var mrApprove: String { say("mr.approve") }
    /// Approved
    public static var mrApproved: String { say("mr.approved") }
    /// Approved
    public static var mrApprovedByMe: String { say("mr.approvedByMe") }
    /// Assignees
    public static var mrAssignees: String { say("mr.assignees") }
    /// {count} commits behind {branch}
    public static func mrBehind(count: Int, branch: String) -> String { say("mr.behind", count: count, ["branch": branch]) }
    /// Another merge request has to go first.
    public static var mrBlocked: String { say("mr.blocked") }
    /// Ready to merge
    public static var mrCanMerge: String { say("mr.canMerge") }
    /// Cancel auto-merge
    public static var mrCancelAuto: String { say("mr.cancelAuto") }
    /// Can't be merged yet
    public static var mrCannotMerge: String { say("mr.cannotMerge") }
    /// {added} lines added, {removed} removed
    public static func mrChanges(added: String, removed: String) -> String { say("mr.changes", ["added": added, "removed": removed]) }
    /// Changes were requested
    public static var mrChangesRequested: String { say("mr.changesRequested") }
    /// Changes
    public static var mrChangesTab: String { say("mr.changesTab") }
    /// Checking…
    public static var mrChecking: String { say("mr.checking") }
    /// Close without merging
    public static var mrClose: String { say("mr.close") }
    /// Closed
    public static var mrClosedDone: String { say("mr.closedDone") }
    /// {count} comments
    public static func mrComments(count: Int) -> String { say("mr.comments", count: count, [:]) }
    /// Commits
    public static var mrCommits: String { say("mr.commits") }
    /// Conflicts
    public static var mrConflicts: String { say("mr.conflicts") }
    /// Copy branch name
    public static var mrCopyBranch: String { say("mr.copyBranch") }
    /// Not sent yet
    public static var mrDraftNote: String { say("mr.draftNote") }
    /// {count} comments to send
    public static func mrDrafts(count: Int) -> String { say("mr.drafts", count: count, [:]) }
    /// Edit description
    public static var mrEditDescription: String { say("mr.editDescription") }
    /// Edit title
    public static var mrEditTitle: String { say("mr.editTitle") }
    /// {count} files
    public static func mrFiles(count: Int) -> String { say("mr.files", count: count, [:]) }
    /// Files
    public static var mrFilesTitle: String { say("mr.filesTitle") }
    /// Finish review
    public static var mrFinish: String { say("mr.finish") }
    /// There are conflicts
    public static var mrHasConflicts: String { say("mr.hasConflicts") }
    /// The branch and {branch} changed the same lines.
    public static func mrHasConflictsText(branch: String) -> String { say("mr.hasConflictsText", ["branch": branch]) }
    /// Hide events
    public static var mrHideQuiet: String { say("mr.hideQuiet") }
    /// This is a draft
    public static var mrIsDraft: String { say("mr.isDraft") }
    /// Overall comment, optional
    public static var mrLastWord: String { say("mr.lastWord") }
    /// It changes files that somebody locked.
    public static var mrLocked: String { say("mr.locked") }
    /// Viewed
    public static var mrMarkSeen: String { say("mr.markSeen") }
    /// Merge
    public static var mrMerge: String { say("mr.merge") }
    /// Merge when it passes
    public static var mrMergeLater: String { say("mr.mergeLater") }
    /// The pipeline is still running. GitLab will merge by itself once it passes.
    public static var mrMergeLaterText: String { say("mr.mergeLaterText") }
    /// Merged
    public static var mrMergedDone: String { say("mr.mergedDone") }
    /// An approval is needed
    public static var mrNeedApproval: String { say("mr.needApproval") }
    /// The pipeline must pass
    public static var mrNeedPipeline: String { say("mr.needPipeline") }
    /// A rebase is needed
    public static var mrNeedRebase: String { say("mr.needRebase") }
    /// {branch} has moved on since.
    public static func mrNeedRebaseText(branch: String) -> String { say("mr.needRebaseText", ["branch": branch]) }
    /// Threads must be resolved
    public static var mrNeedThreads: String { say("mr.needThreads") }
    /// Somebody with more rights has to merge it.
    public static var mrNoRight: String { say("mr.noRight") }
    /// {count} open threads
    public static func mrOpenThreads(count: Int) -> String { say("mr.openThreads", count: count, [:]) }
    /// Pipeline
    public static var mrPipeline: String { say("mr.pipeline") }
    /// Pipelines
    public static var mrPipelines: String { say("mr.pipelines") }
    /// A security policy forbids it.
    public static var mrPolicy: String { say("mr.policy") }
    /// Mark as ready
    public static var mrReady: String { say("mr.ready") }
    /// Rebase
    public static var mrRebase: String { say("mr.rebase") }
    /// Rebasing…
    public static var mrRebasing: String { say("mr.rebasing") }
    /// Delete the source branch
    public static var mrRemoveBranch: String { say("mr.removeBranch") }
    /// Reopen
    public static var mrReopen: String { say("mr.reopen") }
    /// Review sent
    public static var mrReviewSent: String { say("mr.reviewSent") }
    /// Reviewers
    public static var mrReviewers: String { say("mr.reviewers") }
    /// {seen} of {all} viewed
    public static func mrSeen(all: String, seen: String) -> String { say("mr.seen", ["all": all, "seen": seen]) }
    /// Show events
    public static var mrShowQuiet: String { say("mr.showQuiet") }
    /// Squash commits into one
    public static var mrSquash: String { say("mr.squash") }
    /// External checks haven't passed.
    public static var mrStatusChecks: String { say("mr.statusChecks") }
    /// Overview
    public static var mrTalk: String { say("mr.talk") }
    /// Make a draft
    public static var mrToDraft: String { say("mr.toDraft") }
    /// Unapprove
    public static var mrUnapprove: String { say("mr.unapprove") }
    /// The pipeline is running
    public static var mrWaitPipeline: String { say("mr.waitPipeline") }
    /// Merges by itself after the pipeline
    public static var mrWillMerge: String { say("mr.willMerge") }
    /// Add a variable
    public static var pipelineAddVariable: String { say("pipeline.addVariable") }
    /// Branch or tag
    public static var pipelineBranch: String { say("pipeline.branch") }
    /// Downstream
    public static var pipelineDownstream: String { say("pipeline.downstream") }
    /// Started again
    public static var pipelineRetried: String { say("pipeline.retried") }
    /// Retry
    public static var pipelineRetry: String { say("pipeline.retry") }
    /// Run pipeline
    public static var pipelineRun: String { say("pipeline.run") }
    /// Pipeline started
    public static var pipelineStarted: String { say("pipeline.started") }
    /// Value
    public static var pipelineValue: String { say("pipeline.value") }
    /// Variables
    public static var pipelineVariables: String { say("pipeline.variables") }
    /// No pipelines yet
    public static var pipelinesEmpty: String { say("pipelines.empty") }
    /// Nothing like that now
    public static var pipelinesNone: String { say("pipelines.none") }
    /// Pipelines
    public static var pipelinesTab: String { say("pipelines.tab") }
    /// Pipelines
    public static var pipelinesTitle: String { say("pipelines.title") }
    /// Archived
    public static var projectArchived: String { say("project.archived") }
    /// Branches
    public static var projectBranches: String { say("project.branches") }
    /// Commits
    public static var projectCommits: String { say("project.commits") }
    /// Copy HTTPS address
    public static var projectCopyHTTP: String { say("project.copyHTTP") }
    /// Copy SSH address
    public static var projectCopySSH: String { say("project.copySSH") }
    /// Files
    public static var projectFiles: String { say("project.files") }
    /// Fork of {project}
    public static func projectForkOf(project: String) -> String { say("project.forkOf", ["project": project]) }
    /// Internal
    public static var projectInternal: String { say("project.internal") }
    /// Private
    public static var projectPrivate: String { say("project.private") }
    /// Public
    public static var projectPublic: String { say("project.public") }
    /// Star
    public static var projectStar: String { say("project.star") }
    /// Starred
    public static var projectStarredDone: String { say("project.starredDone") }
    /// Unstar
    public static var projectUnstar: String { say("project.unstar") }
    /// Explore
    public static var projectsAll: String { say("projects.all") }
    /// No projects yet
    public static var projectsEmpty: String { say("projects.empty") }
    /// You are in no groups
    public static var projectsEmptyGroups: String { say("projects.emptyGroups") }
    /// Star a project to keep it here
    public static var projectsEmptyStarred: String { say("projects.emptyStarred") }
    /// Groups
    public static var projectsGroups: String { say("projects.groups") }
    /// Mine
    public static var projectsMine: String { say("projects.mine") }
    /// Name or path
    public static var projectsSearch: String { say("projects.search") }
    /// Starred
    public static var projectsStarred: String { say("projects.starred") }
    /// Projects
    public static var projectsTitle: String { say("projects.title") }
    /// Assigned
    public static var reviewsAssigned: String { say("reviews.assigned") }
    /// Created
    public static var reviewsCreated: String { say("reviews.created") }
    /// Nothing is assigned to you
    public static var reviewsEmptyAssigned: String { say("reviews.emptyAssigned") }
    /// You have no open merge requests
    public static var reviewsEmptyCreated: String { say("reviews.emptyCreated") }
    /// No merge requests here
    public static var reviewsEmptyProject: String { say("reviews.emptyProject") }
    /// Nothing to review
    public static var reviewsEmptyReview: String { say("reviews.emptyReview") }
    /// When somebody asks you, it will be here.
    public static var reviewsEmptyReviewText: String { say("reviews.emptyReviewText") }
    /// Title or description
    public static var reviewsSearch: String { say("reviews.search") }
    /// Merges
    public static var reviewsTab: String { say("reviews.tab") }
    /// Merge requests
    public static var reviewsTitle: String { say("reviews.title") }
    /// To review
    public static var reviewsToReview: String { say("reviews.toReview") }
    /// Code search is off here
    public static var searchCodeOff: String { say("search.codeOff") }
    /// Searching code across all projects needs Advanced or Exact code search on the server.
    public static var searchCodeOffText: String { say("search.codeOffText") }
    /// Search the whole GitLab
    public static var searchHint: String { say("search.hint") }
    /// Projects, merge requests, issues, code and people. A pasted link opens right away.
    public static var searchHintText: String { say("search.hintText") }
    /// Nothing found
    public static var searchNothing: String { say("search.nothing") }
    /// Open {what}
    public static func searchOpen(what: String) -> String { say("search.open", ["what": what]) }
    /// People
    public static var searchPeople: String { say("search.people") }
    /// Search, link or group/project!12
    public static var searchPrompt: String { say("search.prompt") }
    /// Recent
    public static var searchRecent: String { say("search.recent") }
    /// Search
    public static var searchTitle: String { say("search.title") }
    /// About
    public static var settingsAbout: String { say("settings.about") }
    /// About Ponpoko
    public static var settingsAboutApp: String { say("settings.aboutApp") }
    /// Colour
    public static var settingsAccent: String { say("settings.accent") }
    /// Accounts
    public static var settingsAccounts: String { say("settings.accounts") }
    /// Add an account
    public static var settingsAdd: String { say("settings.add") }
    /// Appearance
    public static var settingsAppearance: String { say("settings.appearance") }
    /// Coloured backdrop
    public static var settingsBackdrop: String { say("settings.backdrop") }
    /// Code
    public static var settingsCode: String { say("settings.code") }
    /// Letter size
    public static var settingsCodeSize: String { say("settings.codeSize") }
    /// Code colours
    public static var settingsCodeTheme: String { say("settings.codeTheme") }
    /// Wrap long lines
    public static var settingsCodeWraps: String { say("settings.codeWraps") }
    /// Compact lists
    public static var settingsCompact: String { say("settings.compact") }
    /// Dark
    public static var settingsDark: String { say("settings.dark") }
    /// Made-up data
    public static var settingsDemo: String { say("settings.demo") }
    /// Haptics
    public static var settingsHaptics: String { say("settings.haptics") }
    /// Language
    public static var settingsLanguage: String { say("settings.language") }
    /// Sign out
    public static var settingsLeave: String { say("settings.leave") }
    /// Sign out of {name}?
    public static func settingsLeaveAsk(name: String) -> String { say("settings.leaveAsk", ["name": name]) }
    /// The token and everything kept from this account will be removed from the device.
    public static var settingsLeaveText: String { say("settings.leaveText") }
    /// Ligatures
    public static var settingsLigatures: String { say("settings.ligatures") }
    /// Light
    public static var settingsLight: String { say("settings.light") }
    /// Open with Face ID or passcode
    public static var settingsLock: String { say("settings.lock") }
    /// How it looks
    public static var settingsLook: String { say("settings.look") }
    /// Only reading
    public static var settingsReadOnly: String { say("settings.readOnly") }
    /// Safety and storage
    public static var settingsSafety: String { say("settings.safety") }
    /// Storage
    public static var settingsStorage: String { say("settings.storage") }
    /// Swipes
    public static var settingsSwipes: String { say("settings.swipes") }
    /// Automatic
    public static var settingsSystem: String { say("settings.system") }
    /// Tabs
    public static var settingsTabs: String { say("settings.tabs") }
    /// Theme
    public static var settingsTheme: String { say("settings.theme") }
    /// Settings
    public static var settingsTitle: String { say("settings.title") }
    /// Token works until {day}
    public static func settingsTokenUntil(day: String) -> String { say("settings.tokenUntil", ["day": day]) }
    /// What's new
    public static var settingsWhatsNew: String { say("settings.whatsNew") }
    /// In the browser
    public static var signInBrowser: String { say("signIn.browser") }
    /// Sign in on GitLab's own page. The app never sees the password.
    public static var signInBrowserText: String { say("signIn.browserText") }
    /// Change the application ID
    public static var signInChangeClient: String { say("signIn.changeClient") }
    /// Application ID
    public static var signInClientID: String { say("signIn.clientID") }
    /// An administrator or you create an application on this GitLab: not confidential, scope api, redirect {redirect}
    public static func signInClientText(redirect: String) -> String { say("signIn.clientText", ["redirect": redirect]) }
    /// Continue
    public static var signInContinue: String { say("signIn.continue") }
    /// Create a token
    public static var signInCreate: String { say("signIn.create") }
    /// Sign in
    public static var signInEnter: String { say("signIn.enter") }
    /// The Keychain didn't take the token (code {code}). It happens when the app is signed without its own identifier: sign it again with your certificate.
    public static func signInKeychain(code: String) -> String { say("signIn.keychain", ["code": code]) }
    /// Only reading
    public static var signInReadOnly: String { say("signIn.readOnly") }
    /// The app will see everything and change nothing.
    public static var signInReadOnlyText: String { say("signIn.readOnlyText") }
    /// Sign in through the browser
    public static var signInSetClient: String { say("signIn.setClient") }
    /// With an access token
    public static var signInToken: String { say("signIn.token") }
    /// Create a token on GitLab, copy it and paste it here.
    public static var signInTokenText: String { say("signIn.tokenText") }
    /// The server doesn't accept this token.
    public static var signInWrongToken: String { say("signIn.wrongToken") }
    /// Closed
    public static var stateClosed: String { say("state.closed") }
    /// Draft
    public static var stateDraft: String { say("state.draft") }
    /// Locked
    public static var stateLocked: String { say("state.locked") }
    /// Merged
    public static var stateMerged: String { say("state.merged") }
    /// Open
    public static var stateOpen: String { say("state.open") }
    /// Canceled
    public static var statusCanceled: String { say("status.canceled") }
    /// Canceling
    public static var statusCanceling: String { say("status.canceling") }
    /// Created
    public static var statusCreated: String { say("status.created") }
    /// Failed
    public static var statusFailed: String { say("status.failed") }
    /// Manual
    public static var statusManual: String { say("status.manual") }
    /// Pending
    public static var statusPending: String { say("status.pending") }
    /// Preparing
    public static var statusPreparing: String { say("status.preparing") }
    /// Running
    public static var statusRunning: String { say("status.running") }
    /// Scheduled
    public static var statusScheduled: String { say("status.scheduled") }
    /// Skipped
    public static var statusSkipped: String { say("status.skipped") }
    /// Passed
    public static var statusSuccess: String { say("status.success") }
    /// Waiting
    public static var statusWaiting: String { say("status.waiting") }
    /// Clear
    public static var storageClear: String { say("storage.clear") }
    /// Kept for offline
    public static var storageKept: String { say("storage.kept") }
    /// Screens you have opened are kept on this device, so they open at once and without a connection.
    public static var storageText: String { say("storage.text") }
    /// To the left
    public static var swipesLeft: String { say("swipes.left") }
    /// Nothing
    public static var swipesNothing: String { say("swipes.nothing") }
    /// To the right
    public static var swipesRight: String { say("swipes.right") }
    /// What a swipe over a row of the inbox does.
    public static var swipesText: String { say("swipes.text") }
    /// Not in the tab bar
    public static var tabsHidden: String { say("tabs.hidden") }
    /// In the tab bar
    public static var tabsShown: String { say("tabs.shown") }
    /// Up to {count}, and search is always there. An iPad shows everything in the sidebar.
    public static func tabsText(count: Int) -> String { say("tabs.text", count: count, [:]) }
    /// Applied
    public static var talkApplied: String { say("talk.applied") }
    /// Apply
    public static var talkApply: String { say("talk.apply") }
    /// Bold
    public static var talkBold: String { say("talk.bold") }
    /// Comment
    public static var talkComment: String { say("talk.comment") }
    /// Delete this comment?
    public static var talkDeleteAsk: String { say("talk.deleteAsk") }
    /// Edit comment
    public static var talkEdit: String { say("talk.edit") }
    /// Internal
    public static var talkInternal: String { say("talk.internal") }
    /// Italic
    public static var talkItalic: String { say("talk.italic") }
    /// Link
    public static var talkLink: String { say("talk.link") }
    /// List
    public static var talkList: String { say("talk.list") }
    /// Mention
    public static var talkMention: String { say("talk.mention") }
    /// Markdown works here
    public static var talkPlaceholder: String { say("talk.placeholder") }
    /// Preview
    public static var talkPreview: String { say("talk.preview") }
    /// Quote
    public static var talkQuote: String { say("talk.quote") }
    /// Reopen
    public static var talkReopen: String { say("talk.reopen") }
    /// Reply
    public static var talkReply: String { say("talk.reply") }
    /// Resolve
    public static var talkResolve: String { say("talk.resolve") }
    /// Resolved. Opens the thread.
    public static var talkResolved: String { say("talk.resolved") }
    /// Send
    public static var talkSend: String { say("talk.send") }
    /// Suggested change
    public static var talkSuggestion: String { say("talk.suggestion") }
    /// {name} asks for access
    public static func todoAccess(name: String) -> String { say("todo.access", ["name": name]) }
    /// {name} wrote to you
    public static func todoAddressed(name: String) -> String { say("todo.addressed", ["name": name]) }
    /// Your approval is needed
    public static var todoApproval: String { say("todo.approval") }
    /// {name} assigned you
    public static func todoAssigned(name: String) -> String { say("todo.assigned", ["name": name]) }
    /// The pipeline failed
    public static var todoBuild: String { say("todo.build") }
    /// You added it yourself
    public static var todoMarked: String { say("todo.marked") }
    /// {name} mentioned you
    public static func todoMentioned(name: String) -> String { say("todo.mentioned", ["name": name]) }
    /// {name} asks for your review
    public static func todoReview(name: String) -> String { say("todo.review", ["name": name]) }
    /// {name} reviewed your changes
    public static func todoReviewed(name: String) -> String { say("todo.reviewed", ["name": name]) }
    /// Removed from the merge train
    public static var todoTrain: String { say("todo.train") }
    /// Can't be merged
    public static var todoUnmergeable: String { say("todo.unmergeable") }
    /// The folder is empty
    public static var treeEmpty: String { say("tree.empty") }
    /// In this folder
    public static var treeSearch: String { say("tree.search") }
    /// Check for updates
    public static var updateCheck: String { say("update.check") }
    /// Opens the release with the new ipa
    public static var updateHow: String { say("update.how") }
    /// Version {version} is out
    public static func updateNew(version: String) -> String { say("update.new", ["version": version]) }
    /// yours
    public static var updateYours: String { say("update.yours") }
    /// Type an address
    public static var welcomeAddressEmpty: String { say("welcome.addressEmpty") }
    /// Only https: over http anybody on the way could read your token.
    public static var welcomeAddressInsecure: String { say("welcome.addressInsecure") }
    /// This doesn't look like an address
    public static var welcomeAddressWrong: String { say("welcome.addressWrong") }
    /// GitLab's own cloud
    public static var welcomeCloud: String { say("welcome.cloud") }
    /// Look around without signing in
    public static var welcomeDemo: String { say("welcome.demo") }
    /// Address of your GitLab
    public static var welcomeOwn: String { say("welcome.own") }
    /// The app talks only to your GitLab. The token stays in the Keychain of this device.
    public static var welcomePrivacy: String { say("welcome.privacy") }
    /// Your GitLab in your pocket
    public static var welcomeTagline: String { say("welcome.tagline") }
}
