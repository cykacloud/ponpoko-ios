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
    /// Blue
    public static var accentBlue: String { say("accent.blue") }
    /// Graphite
    public static var accentGraphite: String { say("accent.graphite") }
    /// Green
    public static var accentGreen: String { say("accent.green") }
    /// Indigo
    public static var accentIndigo: String { say("accent.indigo") }
    /// Orange
    public static var accentOrange: String { say("accent.orange") }
    /// Pink
    public static var accentPink: String { say("accent.pink") }
    /// Purple
    public static var accentPurple: String { say("accent.purple") }
    /// Red
    public static var accentRed: String { say("accent.red") }
    /// Teal
    public static var accentTeal: String { say("accent.teal") }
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
    /// Add a column
    public static var boardAddColumn: String { say("board.addColumn") }
    /// Delete board
    public static var boardDelete: String { say("board.delete") }
    /// Delete this board?
    public static var boardDeleteAsk: String { say("board.deleteAsk") }
    /// The issues stay.
    public static var boardDeleteText: String { say("board.deleteText") }
    /// Nothing here
    public static var boardEmptyColumn: String { say("board.emptyColumn") }
    /// New board
    public static var boardNew: String { say("board.new") }
    /// Rename board
    public static var boardRename: String { say("board.rename") }
    /// No boards here
    public static var boardsEmpty: String { say("boards.empty") }
    /// Boards
    public static var boardsTitle: String { say("boards.title") }
    /// Compare with {name}
    public static func branchCompare(name: String) -> String { say("branch.compare", ["name": name]) }
    /// Copy name
    public static var branchCopy: String { say("branch.copy") }
    /// default
    public static var branchDefault: String { say("branch.default") }
    /// Delete {name}?
    public static func branchDeleteAsk(name: String) -> String { say("branch.deleteAsk", ["name": name]) }
    /// New branch from here
    public static var branchFrom: String { say("branch.from") }
    /// Branch created
    public static var branchMade: String { say("branch.made") }
    /// Branch name
    public static var branchName: String { say("branch.name") }
    /// New branch
    public static var branchNew: String { say("branch.new") }
    /// Its commits aren't merged into the default branch.
    public static var branchNotMerged: String { say("branch.notMerged") }
    /// Protected
    public static var branchProtected: String { say("branch.protected") }
    /// From
    public static var branchSource: String { say("branch.source") }
    /// By the days issues were opened and closed. The dashed line is an even pace.
    public static var burnHint: String { say("burn.hint") }
    /// {count} left
    public static func burnLeft(count: Int) -> String { say("burn.left", count: count, [:]) }
    /// Issues left
    public static var burnTitle: String { say("burn.title") }
    /// Move to
    public static var cardMove: String { say("card.move") }
    /// To the top
    public static var cardTop: String { say("card.top") }
    /// Added
    public static var changeAdded: String { say("change.added") }
    /// Deleted
    public static var changeDeleted: String { say("change.deleted") }
    /// Edited
    public static var changeEdited: String { say("change.edited") }
    /// From {path}
    public static func changeFrom(path: String) -> String { say("change.from", ["path": path]) }
    /// Moved
    public static var changeMoved: String { say("change.moved") }
    /// {count} changes
    public static func changesCount(count: Int) -> String { say("changes.count", count: count, [:]) }
    /// Discard all
    public static var changesDiscard: String { say("changes.discard") }
    /// Throw away all changes in this branch? They are only on this device.
    public static var changesDiscardAsk: String { say("changes.discardAsk") }
    /// Nothing to commit
    public static var changesNone: String { say("changes.none") }
    /// Changes
    public static var changesTitle: String { say("changes.title") }
    /// A column holds the open issues with its label.
    public static var columnHint: String { say("column.hint") }
    /// Move left
    public static var columnLeft: String { say("column.left") }
    /// {name}, actions
    public static func columnMore(name: String) -> String { say("column.more", ["name": name]) }
    /// New issue in {name}
    public static func columnNewIssue(name: String) -> String { say("column.newIssue", ["name": name]) }
    /// No labels left
    public static var columnNoLabels: String { say("column.noLabels") }
    /// Remove column
    public static var columnRemove: String { say("column.remove") }
    /// Remove {name} from the board?
    public static func columnRemoveAsk(name: String) -> String { say("column.removeAsk", ["name": name]) }
    /// The issues and the label stay.
    public static var columnRemoveText: String { say("column.removeText") }
    /// Move right
    public static var columnRight: String { say("column.right") }
    /// Branch
    public static var commitBranch: String { say("commit.branch") }
    /// You can't push to {branch}, so the commit goes to a new branch.
    public static func commitClosed(branch: String) -> String { say("commit.closed", ["branch": branch]) }
    /// Copy commit SHA
    public static var commitCopy: String { say("commit.copy") }
    /// Committed
    public static var commitDone: String { say("commit.done") }
    /// Files at this commit
    public static var commitFiles: String { say("commit.files") }
    /// {count} files
    public static func commitFilesChanged(count: Int) -> String { say("commit.filesChanged", count: count, [:]) }
    /// Pipeline configuration
    public static var commitLint: String { say("commit.lint") }
    /// Message
    public static var commitMessage: String { say("commit.message") }
    /// New branch
    public static var commitNewBranch: String { say("commit.newBranch") }
    /// Open a merge request
    public static var commitOpensRequest: String { say("commit.opensRequest") }
    /// Cherry-pick
    public static var commitPick: String { say("commit.pick") }
    /// Cherry-pick into
    public static var commitPickTo: String { say("commit.pickTo") }
    /// Cherry-picked
    public static var commitPicked: String { say("commit.picked") }
    /// Revert
    public static var commitRevert: String { say("commit.revert") }
    /// Revert in
    public static var commitRevertIn: String { say("commit.revertIn") }
    /// Reverted
    public static var commitReverted: String { say("commit.reverted") }
    /// Commit
    public static var commitTitle: String { say("commit.title") }
    /// Commit to {branch}
    public static func commitTo(branch: String) -> String { say("commit.to", ["branch": branch]) }
    /// No commits
    public static var commitsEmpty: String { say("commits.empty") }
    /// All
    public static var commonAll: String { say("common.all") }
    /// Any
    public static var commonAny: String { say("common.any") }
    /// Open in browser
    public static var commonBrowser: String { say("common.browser") }
    /// Cancel
    public static var commonCancel: String { say("common.cancel") }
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
    /// This can't be undone.
    public static var commonNoReturn: String { say("common.noReturn") }
    /// Nobody
    public static var commonNobody: String { say("common.nobody") }
    /// None
    public static var commonNone: String { say("common.none") }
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
    /// Base
    public static var compareBase: String { say("compare.base") }
    /// {count} commits
    public static func compareCommits(count: Int) -> String { say("compare.commits", count: count, [:]) }
    /// {count} files
    public static func compareFiles(count: Int) -> String { say("compare.files", count: count, [:]) }
    /// Compare
    public static var compareHead: String { say("compare.head") }
    /// There is no difference
    public static var compareSame: String { say("compare.same") }
    /// Swap sides
    public static var compareSwap: String { say("compare.swap") }
    /// Compare
    public static var compareTitle: String { say("compare.title") }
    /// Start over
    public static var conflictsAgain: String { say("conflicts.again") }
    /// Keep both
    public static var conflictsBoth: String { say("conflicts.both") }
    /// Resolve in the browser
    public static var conflictsBrowser: String { say("conflicts.browser") }
    /// Commit the merge
    public static var conflictsCommit: String { say("conflicts.commit") }
    /// Delete it
    public static var conflictsDelete: String { say("conflicts.delete") }
    /// Conflicts resolved
    public static var conflictsDone: String { say("conflicts.done") }
    /// These conflicts can only be settled on a computer.
    public static var conflictsElsewhere: String { say("conflicts.elsewhere") }
    /// By hand
    public static var conflictsHand: String { say("conflicts.hand") }
    /// Keep it
    public static var conflictsKeep: String { say("conflicts.keep") }
    /// {count} choices left
    public static func conflictsLeft(count: Int) -> String { say("conflicts.left", count: count, [:]) }
    /// Some conflict marks are still in the text.
    public static var conflictsMarksLeft: String { say("conflicts.marksLeft") }
    /// Yours
    public static var conflictsMine: String { say("conflicts.mine") }
    /// You can't push to the source branch.
    public static var conflictsNoPush: String { say("conflicts.noPush") }
    /// No conflicts
    public static var conflictsNone: String { say("conflicts.none") }
    /// Nothing here
    public static var conflictsNothing: String { say("conflicts.nothing") }
    /// Resolve conflicts
    public static var conflictsShow: String { say("conflicts.show") }
    /// In {branch} now
    public static func conflictsTheirs(branch: String) -> String { say("conflicts.theirs", ["branch": branch]) }
    /// You deleted this file, and somebody has changed it since.
    public static var conflictsTheyChanged: String { say("conflicts.theyChanged") }
    /// You changed this file, and somebody has deleted it since.
    public static var conflictsTheyDeleted: String { say("conflicts.theyDeleted") }
    /// Conflicts
    public static var conflictsTitle: String { say("conflicts.title") }
    /// GitLab is still checking
    public static var conflictsUnchecked: String { say("conflicts.unchecked") }
    /// While you were editing, somebody committed to the same places. Choose what stays.
    public static var conflictsWhile: String { say("conflicts.while") }
    /// Settled by hand
    public static var conflictsWritten: String { say("conflicts.written") }
    /// Clear date
    public static var dayClear: String { say("day.clear") }
    /// {count} days late
    public static func dayLate(count: Int) -> String { say("day.late", count: count, [:]) }
    /// {count} days left
    public static func dayLeft(count: Int) -> String { say("day.left", count: count, [:]) }
    /// from {day}
    public static func daySince(day: String) -> String { say("day.since", ["day": day]) }
    /// Start
    public static var dayStart: String { say("day.start") }
    /// Today
    public static var dayToday: String { say("day.today") }
    /// until {day}
    public static func dayUntil(day: String) -> String { say("day.until", ["day": day]) }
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
    /// Comment
    public static var editorComment: String { say("editor.comment") }
    /// Move line down
    public static var editorDown: String { say("editor.down") }
    /// Find
    public static var editorFind: String { say("editor.find") }
    /// Go
    public static var editorGo: String { say("editor.go") }
    /// Hide keyboard
    public static var editorHide: String { say("editor.hide") }
    /// Indent
    public static var editorIndent: String { say("editor.indent") }
    /// Go to line
    public static var editorLine: String { say("editor.line") }
    /// Outdent
    public static var editorOutdent: String { say("editor.outdent") }
    /// Redo
    public static var editorRedo: String { say("editor.redo") }
    /// Find and replace
    public static var editorReplace: String { say("editor.replace") }
    /// Undo
    public static var editorUndo: String { say("editor.undo") }
    /// Move line up
    public static var editorUp: String { say("editor.up") }
    /// Add an issue
    public static var epicAddIssue: String { say("epic.addIssue") }
    /// Epic created
    public static var epicCreated: String { say("epic.created") }
    /// Delete epic
    public static var epicDelete: String { say("epic.delete") }
    /// Delete this epic?
    public static var epicDeleteAsk: String { say("epic.deleteAsk") }
    /// Epic deleted
    public static var epicDeleted: String { say("epic.deleted") }
    /// New epic
    public static var epicNew: String { say("epic.new") }
    /// New epic inside
    public static var epicNewPart: String { say("epic.newPart") }
    /// Open group
    public static var epicOpenGroup: String { say("epic.openGroup") }
    /// No epics here
    public static var epicsEmpty: String { say("epics.empty") }
    /// Epics
    public static var epicsTitle: String { say("epics.title") }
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
    /// Blame
    public static var fileBlame: String { say("file.blame") }
    /// Copy contents
    public static var fileCopy: String { say("file.copy") }
    /// Edited, not committed
    public static var fileEdited: String { say("file.edited") }
    /// History
    public static var fileHistory: String { say("file.history") }
    /// Only files in a branch can be edited.
    public static var fileNotBranch: String { say("file.notBranch") }
    /// Open
    public static var fileOpen: String { say("file.open") }
    /// Show as page
    public static var filePage: String { say("file.page") }
    /// Discard changes
    public static var fileRevert: String { say("file.revert") }
    /// Throw away the changes to this file?
    public static var fileRevertAsk: String { say("file.revertAsk") }
    /// Share file
    public static var fileShare: String { say("file.share") }
    /// Show source
    public static var fileSource: String { say("file.source") }
    /// Wrap lines
    public static var fileWrap: String { say("file.wrap") }
    /// Anyone
    public static var filterAnybody: String { say("filter.anybody") }
    /// Assignee
    public static var filterAssignee: String { say("filter.assignee") }
    /// Author
    public static var filterAuthor: String { say("filter.author") }
    /// Reset
    public static var filterClear: String { say("filter.clear") }
    /// Only confidential
    public static var filterConfidential: String { say("filter.confidential") }
    /// Sort by
    public static var filterOrder: String { say("filter.order") }
    /// Filter
    public static var filterTitle: String { say("filter.title") }
    /// Reverse order
    public static var filterTurned: String { say("filter.turned") }
    /// Any milestone
    public static var filterWithMilestone: String { say("filter.withMilestone") }
    /// Checked {time}
    public static func followAsked(time: String) -> String { say("follow.asked", ["time": time]) }
    /// {done} of {all} jobs
    public static func followJobs(all: String, done: String) -> String { say("follow.jobs", ["all": all, "done": done]) }
    /// It's over already
    public static var followOver: String { say("follow.over") }
    /// Refresh
    public static var followRefresh: String { say("follow.refresh") }
    /// {stage} · {done} of {all}
    public static func followStage(all: String, done: String, stage: String) -> String { say("follow.stage", ["all": all, "done": done, "stage": stage]) }
    /// Follow
    public static var followStart: String { say("follow.start") }
    /// You'll be told when it's over
    public static var followStarted: String { say("follow.started") }
    /// Stop following
    public static var followStop: String { say("follow.stop") }
    /// Waiting for a runner
    public static var followWaiting: String { say("follow.waiting") }
    /// Subgroups
    public static var groupSubgroups: String { say("group.subgroups") }
    /// {count} projects
    public static func groveCount(count: Int) -> String { say("grove.count", count: count, [:]) }
    /// Collapse all
    public static var groveFold: String { say("grove.fold") }
    /// Inside
    public static var groveInside: String { say("grove.inside") }
    /// Shows what is inside
    public static var groveOpen: String { say("grove.open") }
    /// Open group {name}
    public static func grovePage(name: String) -> String { say("grove.page", ["name": name]) }
    /// Pin to top
    public static var grovePin: String { say("grove.pin") }
    /// Pinned
    public static var grovePinned: String { say("grove.pinned") }
    /// All groups
    public static var groveRest: String { say("grove.rest") }
    /// Expand all
    public static var groveUnfold: String { say("grove.unfold") }
    /// Unpin
    public static var groveUnpin: String { say("grove.unpin") }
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
    /// Other sections
    public static var homePlaces: String { say("home.places") }
    /// On the home screen
    public static var homeShown: String { say("home.shown") }
    /// Sign in again
    public static var homeSignInAgain: String { say("home.signInAgain") }
    /// Home
    public static var homeTitle: String { say("home.title") }
    /// {count} actions
    public static func homeWeek(count: Int) -> String { say("home.week", count: count, [:]) }
    /// In the last seven days
    public static var homeWeekText: String { say("home.weekText") }
    /// Ember
    public static var iconEmber: String { say("icon.ember") }
    /// Moss
    public static var iconMoss: String { say("icon.moss") }
    /// Night
    public static var iconNight: String { say("icon.night") }
    /// Ocean
    public static var iconOcean: String { say("icon.ocean") }
    /// Paper
    public static var iconPaper: String { say("icon.paper") }
    /// Rose
    public static var iconRose: String { say("icon.rose") }
    /// Sunset
    public static var iconSunset: String { say("icon.sunset") }
    /// Violet
    public static var iconViolet: String { say("icon.violet") }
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
    /// Done
    public static var inboxShowDone: String { say("inbox.showDone") }
    /// Waiting
    public static var inboxShowWaiting: String { say("inbox.showWaiting") }
    /// Inbox
    public static var inboxTitle: String { say("inbox.title") }
    /// Close
    public static var issueClose: String { say("issue.close") }
    /// Confidential
    public static var issueConfidential: String { say("issue.confidential") }
    /// Only members of the project will see it.
    public static var issueConfidentialHint: String { say("issue.confidentialHint") }
    /// Issue created
    public static var issueCreated: String { say("issue.created") }
    /// Delete issue
    public static var issueDelete: String { say("issue.delete") }
    /// Delete this issue?
    public static var issueDeleteAsk: String { say("issue.deleteAsk") }
    /// Issue deleted
    public static var issueDeleted: String { say("issue.deleted") }
    /// Description
    public static var issueDescription: String { say("issue.description") }
    /// Due
    public static var issueDue: String { say("issue.due") }
    /// Subscribe
    public static var issueFollow: String { say("issue.follow") }
    /// Subscribed
    public static var issueFollowed: String { say("issue.followed") }
    /// Make confidential
    public static var issueMakeConfidential: String { say("issue.makeConfidential") }
    /// Make visible
    public static var issueMakePublic: String { say("issue.makePublic") }
    /// Move to a project
    public static var issueMove: String { say("issue.move") }
    /// Moved
    public static var issueMoved: String { say("issue.moved") }
    /// New issue
    public static var issueNew: String { say("issue.new") }
    /// Part of {name}
    public static func issuePartOf(name: String) -> String { say("issue.partOf", ["name": name]) }
    /// Reopen
    public static var issueReopen: String { say("issue.reopen") }
    /// Start work
    public static var issueStart: String { say("issue.start") }
    /// Use a template
    public static var issueTemplate: String { say("issue.template") }
    /// Title
    public static var issueTitle: String { say("issue.title") }
    /// Add to inbox
    public static var issueTodo: String { say("issue.todo") }
    /// Added to inbox
    public static var issueTodoDone: String { say("issue.todoDone") }
    /// Unsubscribe
    public static var issueUnfollow: String { say("issue.unfollow") }
    /// Unsubscribed
    public static var issueUnfollowed: String { say("issue.unfollowed") }
    /// Weight
    public static var issueWeight: String { say("issue.weight") }
    /// Open the editor
    public static var issueWriteLarge: String { say("issue.writeLarge") }
    /// Mine
    public static var issuesAssigned: String { say("issues.assigned") }
    /// Opened by me
    public static var issuesCreated: String { say("issues.created") }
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
    /// Link an issue
    public static var linkAdd: String { say("link.add") }
    /// Blocked by
    public static var linkBlocked: String { say("link.blocked") }
    /// Blocks
    public static var linkBlocks: String { say("link.blocks") }
    /// In all projects
    public static var linkEverywhere: String { say("link.everywhere") }
    /// Relation
    public static var linkKind: String { say("link.kind") }
    /// Relates to
    public static var linkRelates: String { say("link.relates") }
    /// Unlink
    public static var linkRemove: String { say("link.remove") }
    /// Title or number
    public static var linkSearch: String { say("link.search") }
    /// Linked issues
    public static var linksTitle: String { say("links.title") }
    /// Unlock
    public static var lockOpen: String { say("lock.open") }
    /// To open your GitLab
    public static var lockReason: String { say("lock.reason") }
    /// Active
    public static var milestoneActive: String { say("milestone.active") }
    /// Active
    public static var milestoneActiveOne: String { say("milestone.activeOne") }
    /// Add an issue
    public static var milestoneAddIssue: String { say("milestone.addIssue") }
    /// Milestone created
    public static var milestoneCreated: String { say("milestone.created") }
    /// Delete milestone
    public static var milestoneDelete: String { say("milestone.delete") }
    /// Delete this milestone?
    public static var milestoneDeleteAsk: String { say("milestone.deleteAsk") }
    /// Issues and merge requests stay.
    public static var milestoneDeleteText: String { say("milestone.deleteText") }
    /// Milestone deleted
    public static var milestoneDeleted: String { say("milestone.deleted") }
    /// New milestone
    public static var milestoneNew: String { say("milestone.new") }
    /// No dates
    public static var milestoneNoDates: String { say("milestone.noDates") }
    /// No issues
    public static var milestoneNoIssues: String { say("milestone.noIssues") }
    /// No milestone
    public static var milestoneNone: String { say("milestone.none") }
    /// No milestones here
    public static var milestonesEmpty: String { say("milestones.empty") }
    /// Title
    public static var milestonesSearch: String { say("milestones.search") }
    /// Milestones
    public static var milestonesTitle: String { say("milestones.title") }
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
    /// Choose
    public static var mrChoose: String { say("mr.choose") }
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
    /// Merge request created
    public static var mrCreated: String { say("mr.created") }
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
    /// From
    public static var mrFrom: String { say("mr.from") }
    /// There are conflicts
    public static var mrHasConflicts: String { say("mr.hasConflicts") }
    /// The branch and {branch} changed the same lines.
    public static func mrHasConflictsText(branch: String) -> String { say("mr.hasConflictsText", ["branch": branch]) }
    /// Hide events
    public static var mrHideQuiet: String { say("mr.hideQuiet") }
    /// Into
    public static var mrInto: String { say("mr.into") }
    /// This is a draft
    public static var mrIsDraft: String { say("mr.isDraft") }
    /// Labels
    public static var mrLabels: String { say("mr.labels") }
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
    /// Milestone
    public static var mrMilestone: String { say("mr.milestone") }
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
    /// New merge request
    public static var mrNew: String { say("mr.new") }
    /// Somebody with more rights has to merge it.
    public static var mrNoRight: String { say("mr.noRight") }
    /// There is nothing new in this branch.
    public static var mrNothingNew: String { say("mr.nothingNew") }
    /// Open project
    public static var mrOpenProject: String { say("mr.openProject") }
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
    /// Title
    public static var mrTitle: String { say("mr.title") }
    /// Make a draft
    public static var mrToDraft: String { say("mr.toDraft") }
    /// Unapprove
    public static var mrUnapprove: String { say("mr.unapprove") }
    /// The pipeline is running
    public static var mrWaitPipeline: String { say("mr.waitPipeline") }
    /// Merges by itself after the pipeline
    public static var mrWillMerge: String { say("mr.willMerge") }
    /// Done
    public static var newsDone: String { say("news.done") }
    /// That didn't work
    public static var newsFailed: String { say("news.failed") }
    /// Something new
    public static var newsHidden: String { say("news.hidden") }
    /// {count} more in the inbox
    public static func newsMore(count: Int) -> String { say("news.more", count: count, [:]) }
    /// Reply
    public static var newsReply: String { say("news.reply") }
    /// Your comment
    public static var newsReplyHint: String { say("news.replyHint") }
    /// Retry
    public static var newsRetry: String { say("news.retry") }
    /// Pipeline failed
    public static var newsRunBad: String { say("news.run.bad") }
    /// Pipeline passed
    public static var newsRunGood: String { say("news.run.good") }
    /// Pipeline is waiting for you
    public static var newsRunManual: String { say("news.run.manual") }
    /// Pipeline is over
    public static var newsRunOver: String { say("news.run.over") }
    /// Pipeline stopped
    public static var newsRunStopped: String { say("news.run.stopped") }
    /// Send
    public static var newsSend: String { say("news.send") }
    /// Ponpoko asks your GitLab itself whenever iOS wakes it: from every few minutes to a few hours, more often if you open the app a lot. There is no server of ours in between, so nobody else sees your work, and news may be late.
    public static var noticesAbout: String { say("notices.about") }
    /// Open iOS settings
    public static var noticesAllow: String { say("notices.allow") }
    /// Assignments
    public static var noticesAssigned: String { say("notices.assigned") }
    /// Number on the icon
    public static var noticesBadge: String { say("notices.badge") }
    /// Failed pipelines
    public static var noticesBuilds: String { say("notices.builds") }
    /// Pipelines you follow
    public static var noticesFollowing: String { say("notices.following") }
    /// The iOS card keeps moving after you leave the app. The Ponpoko card shows every stage, but once you leave it waits for its Refresh button.
    public static var noticesFollowingAbout: String { say("notices.followingAbout") }
    /// Tell me about
    public static var noticesKinds: String { say("notices.kinds") }
    /// Last look
    public static var noticesLooked: String { say("notices.looked") }
    /// Mentions
    public static var noticesMentions: String { say("notices.mentions") }
    /// Not yet
    public static var noticesNever: String { say("notices.never") }
    /// Notifications are off in iOS settings
    public static var noticesOff: String { say("notices.off") }
    /// Everything else
    public static var noticesOther: String { say("notices.other") }
    /// Ponpoko card
    public static var noticesOwn: String { say("notices.own") }
    /// Review requests
    public static var noticesReviews: String { say("notices.reviews") }
    /// System card
    public static var noticesSystem: String { say("notices.system") }
    /// Notifications
    public static var noticesTitle: String { say("notices.title") }
    /// Downloading…
    public static var offlineComing: String { say("offline.coming") }
    /// Downloaded {time}
    public static func offlineFrom(time: String) -> String { say("offline.from", ["time": time]) }
    /// A project's files can be taken offline from their menu.
    public static var offlineNone: String { say("offline.none") }
    /// Remove the offline copy
    public static var offlineRemove: String { say("offline.remove") }
    /// Update the offline copy
    public static var offlineRenew: String { say("offline.renew") }
    /// You are offline. This is the copy downloaded {time}.
    public static func offlineShown(time: String) -> String { say("offline.shown", ["time": time]) }
    /// Take offline
    public static var offlineTake: String { say("offline.take") }
    /// Ready to read offline
    public static var offlineTaken: String { say("offline.taken") }
    /// Offline copies
    public static var offlineTitle: String { say("offline.title") }
    /// Created
    public static var orderCreated: String { say("order.created") }
    /// Due date
    public static var orderDue: String { say("order.due") }
    /// Popularity
    public static var orderPopularity: String { say("order.popularity") }
    /// Priority
    public static var orderPriority: String { say("order.priority") }
    /// Title
    public static var orderTitle: String { say("order.title") }
    /// Updated
    public static var orderUpdated: String { say("order.updated") }
    /// Hold the Home Screen, tap Edit, then Add Widget, and find Ponpoko.
    public static var outsideHow: String { say("outside.how") }
    /// Widgets can't see your account
    public static var outsideNoGroup: String { say("outside.noGroup") }
    /// Whoever signed this copy left out its App Group. Sign it again with App Groups kept: in SideStore and AltStore it is on by default, in other tools look for “entitlements” or “app groups”.
    public static var outsideNoGroupText: String { say("outside.noGroupText") }
    /// Show in iOS search
    public static var outsideSearch: String { say("outside.search") }
    /// Names of your projects, issues and merge requests. They stay on this device.
    public static var outsideSearchAbout: String { say("outside.searchAbout") }
    /// Show content outside the app
    public static var outsideShows: String { say("outside.shows") }
    /// With the lock on, widgets and notifications only say that there is something, unless you allow more.
    public static var outsideShowsAbout: String { say("outside.showsAbout") }
    /// Siri and Shortcuts
    public static var outsideSiri: String { say("outside.siri") }
    /// Say “What's waiting in Ponpoko” or “Run a pipeline in Ponpoko”. The same actions are in Shortcuts, on the Action button and in Control Centre.
    public static var outsideSiriAbout: String { say("outside.siriAbout") }
    /// Widgets and Siri
    public static var outsideTitle: String { say("outside.title") }
    /// Add a task
    public static var partAdd: String { say("part.add") }
    /// Detach
    public static var partDetach: String { say("part.detach") }
    /// Mark as done
    public static var partFinish: String { say("part.finish") }
    /// Mark as not done
    public static var partReturn: String { say("part.return") }
    /// Tasks
    public static var partsTitle: String { say("parts.title") }
    /// Project
    public static var pickProject: String { say("pick.project") }
    /// Add a variable
    public static var pipelineAddVariable: String { say("pipeline.addVariable") }
    /// Branch or tag
    public static var pipelineBranch: String { say("pipeline.branch") }
    /// Started by
    public static var pipelineBy: String { say("pipeline.by") }
    /// Commit
    public static var pipelineCommit: String { say("pipeline.commit") }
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
    /// Stop
    public static var pipelineStop: String { say("pipeline.stop") }
    /// Value
    public static var pipelineValue: String { say("pipeline.value") }
    /// Variables
    public static var pipelineVariables: String { say("pipeline.variables") }
    /// Started
    public static var pipelineWhen: String { say("pipeline.when") }
    /// No pipelines yet
    public static var pipelinesEmpty: String { say("pipelines.empty") }
    /// Failed
    public static var pipelinesFailed: String { say("pipelines.failed") }
    /// Manual
    public static var pipelinesManual: String { say("pipelines.manual") }
    /// Nothing like that now
    public static var pipelinesNone: String { say("pipelines.none") }
    /// Passed
    public static var pipelinesPassed: String { say("pipelines.passed") }
    /// Running
    public static var pipelinesRunning: String { say("pipelines.running") }
    /// Pipelines
    public static var pipelinesTab: String { say("pipelines.tab") }
    /// Pipelines
    public static var pipelinesTitle: String { say("pipelines.title") }
    /// You are offline. It will be sent later.
    public static var postLater: String { say("post.later") }
    /// Not sent
    public static var postRefused: String { say("post.refused") }
    /// Sent {count} things written offline
    public static func postSent(count: Int) -> String { say("post.sent", count: count, [:]) }
    /// Will be sent when you are online
    public static var postWaits: String { say("post.waits") }
    /// Accounts
    public static var profileAccounts: String { say("profile.accounts") }
    /// {count} actions in {weeks} weeks
    public static func profileActions(count: Int, weeks: String) -> String { say("profile.actions", count: count, ["weeks": weeks]) }
    /// Public profile
    public static var profilePage: String { say("profile.page") }
    /// Profile
    public static var profileTitle: String { say("profile.title") }
    /// {done} of {all}
    public static func progressDone(all: String, done: String) -> String { say("progress.done", ["all": all, "done": done]) }
    /// Progress
    public static var progressLabel: String { say("progress.label") }
    /// Access
    public static var projectAccess: String { say("project.access") }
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
    /// Forks
    public static var projectForks: String { say("project.forks") }
    /// Internal
    public static var projectInternal: String { say("project.internal") }
    /// Private
    public static var projectPrivate: String { say("project.private") }
    /// Public
    public static var projectPublic: String { say("project.public") }
    /// Star
    public static var projectStar: String { say("project.star") }
    /// Starred
    public static var projectStarred: String { say("project.starred") }
    /// Starred
    public static var projectStarredDone: String { say("project.starredDone") }
    /// Stars
    public static var projectStars: String { say("project.stars") }
    /// State
    public static var projectState: String { say("project.state") }
    /// Tags
    public static var projectTags: String { say("project.tags") }
    /// Updated
    public static var projectUpdated: String { say("project.updated") }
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
    /// Their answers stand on the home screen and in widgets.
    public static var questionsAbout: String { say("questions.about") }
    /// Answer
    public static var questionsAnswer: String { say("questions.answer") }
    /// Copy as a block
    public static var questionsCopy: String { say("questions.copy") }
    /// {count} results
    public static func questionsCount(count: Int) -> String { say("questions.count", count: count, [:]) }
    /// Delete query
    public static var questionsDelete: String { say("questions.delete") }
    /// Delete this query?
    public static var questionsDeleteAsk: String { say("questions.deleteAsk") }
    /// All about GLQL
    public static var questionsDocs: String { say("questions.docs") }
    /// Edit query
    public static var questionsEdit: String { say("questions.edit") }
    /// Shown {shown} of {all}
    public static func questionsFirst(all: String, shown: String) -> String { say("questions.first", ["all": all, "shown": shown]) }
    /// Group
    public static var questionsGroup: String { say("questions.group") }
    /// No reviewer
    public static var questionsIdeaAlone: String { say("questions.idea.alone") }
    /// Closed this week
    public static var questionsIdeaClosed: String { say("questions.idea.closed") }
    /// Failed pipelines
    public static var questionsIdeaFailed: String { say("questions.idea.failed") }
    /// Nobody took
    public static var questionsIdeaFree: String { say("questions.idea.free") }
    /// Overdue
    public static var questionsIdeaLate: String { say("questions.idea.late") }
    /// Merged this week
    public static var questionsIdeaMerged: String { say("questions.idea.merged") }
    /// Assigned to me
    public static var questionsIdeaMine: String { say("questions.idea.mine") }
    /// For my review
    public static var questionsIdeaReview: String { say("questions.idea.review") }
    /// Start with
    public static var questionsIdeas: String { say("questions.ideas") }
    /// Name
    public static var questionsName: String { say("questions.name") }
    /// New query
    public static var questionsNew: String { say("questions.new") }
    /// This server answers queries since GitLab 18.7
    public static var questionsOld: String { say("questions.old") }
    /// Pipelines are looked for in one project.
    public static var questionsProjectOnly: String { say("questions.projectOnly") }
    /// Sort by
    public static var questionsSort: String { say("questions.sort") }
    /// Newest
    public static var questionsSortCreated: String { say("questions.sort.created") }
    /// Due date
    public static var questionsSortDue: String { say("questions.sort.due") }
    /// Default
    public static var questionsSortNone: String { say("questions.sort.none") }
    /// Recently updated
    public static var questionsSortUpdated: String { say("questions.sort.updated") }
    /// Query in GLQL
    public static var questionsText: String { say("questions.text") }
    /// Queries
    public static var questionsTitle: String { say("questions.title") }
    /// Assigned
    public static var reviewsAssigned: String { say("reviews.assigned") }
    /// Closed
    public static var reviewsClosed: String { say("reviews.closed") }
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
    /// Merged
    public static var reviewsMerged: String { say("reviews.merged") }
    /// Open
    public static var reviewsOpen: String { say("reviews.open") }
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
    /// Clear
    public static var searchForget: String { say("search.forget") }
    /// Search the whole GitLab
    public static var searchHint: String { say("search.hint") }
    /// Projects, merge requests, issues, code and people. A pasted link opens right away.
    public static var searchHintText: String { say("search.hintText") }
    /// See all
    public static var searchMore: String { say("search.more") }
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
    /// About Ponpoko
    public static var settingsAboutApp: String { say("settings.aboutApp") }
    /// Colour
    public static var settingsAccent: String { say("settings.accent") }
    /// Access
    public static var settingsAccess: String { say("settings.access") }
    /// Account
    public static var settingsAccount: String { say("settings.account") }
    /// Add an account
    public static var settingsAdd: String { say("settings.add") }
    /// Appearance
    public static var settingsAppearance: String { say("settings.appearance") }
    /// Automatic
    public static var settingsAutomatic: String { say("settings.automatic") }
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
    /// Token expires
    public static var settingsExpires: String { say("settings.expires") }
    /// Font
    public static var settingsFont: String { say("settings.font") }
    /// Full
    public static var settingsFull: String { say("settings.full") }
    /// Colour behind pages
    public static var settingsGlow: String { say("settings.glow") }
    /// A merge request glows with its state, a pipeline with its result, a project with its own colour.
    public static var settingsGlowText: String { say("settings.glowText") }
    /// Haptics
    public static var settingsHaptics: String { say("settings.haptics") }
    /// Home screen
    public static var settingsHome: String { say("settings.home") }
    /// App icon
    public static var settingsIcon: String { say("settings.icon") }
    /// Language
    public static var settingsLanguage: String { say("settings.language") }
    /// Opens the system’s settings
    public static var settingsLanguageHint: String { say("settings.languageHint") }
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
    /// On
    public static var settingsOn: String { say("settings.on") }
    /// Only reading
    public static var settingsReadOnly: String { say("settings.readOnly") }
    /// Server
    public static var settingsServer: String { say("settings.server") }
    /// Storage
    public static var settingsStorage: String { say("settings.storage") }
    /// Swipes
    public static var settingsSwipes: String { say("settings.swipes") }
    /// Tabs
    public static var settingsTabs: String { say("settings.tabs") }
    /// Theme
    public static var settingsTheme: String { say("settings.theme") }
    /// Settings
    public static var settingsTitle: String { say("settings.title") }
    /// Version
    public static var settingsVersion: String { say("settings.version") }
    /// What's new
    public static var settingsWhatsNew: String { say("settings.whatsNew") }
    /// As code
    public static var shareAsCode: String { say("share.asCode") }
    /// A long text is folded, so the issue stays readable.
    public static var shareAsCodeAbout: String { say("share.asCodeAbout") }
    /// Comment
    public static var shareComment: String { say("share.comment") }
    /// Commented on {reference}
    public static func shareCommented(reference: String) -> String { say("share.commented", ["reference": reference]) }
    /// This is the demo: nothing was sent
    public static var shareDemo: String { say("share.demo") }
    /// Attached
    public static var shareFiles: String { say("share.files") }
    /// Found
    public static var shareFound: String { say("share.found") }
    /// Created {reference}
    public static func shareMade(reference: String) -> String { say("share.made", ["reference": reference]) }
    /// Sending {done} of {all}
    public static func shareSending(all: String, done: String) -> String { say("share.sending", ["all": all, "done": done]) }
    /// To
    public static var shareTo: String { say("share.to") }
    /// Yours
    public static var shareYours: String { say("share.yours") }
    /// Continue in the browser
    public static var signInBrowser: String { say("signIn.browser") }
    /// Sign in on GitLab's own page. The app never sees the password.
    public static var signInBrowserText: String { say("signIn.browserText") }
    /// Change the application ID
    public static var signInChangeClient: String { say("signIn.changeClient") }
    /// Application ID
    public static var signInClientID: String { say("signIn.clientID") }
    /// An administrator or you create an application on this GitLab: not confidential, scope api, redirect {redirect}
    public static func signInClientText(redirect: String) -> String { say("signIn.clientText", ["redirect": redirect]) }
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
    /// Created {reference}: {title}
    public static func siriMade(reference: String, title: String) -> String { say("siri.made", ["reference": reference, "title": title]) }
    /// Nothing is waiting for you
    public static var siriNone: String { say("siri.none") }
    /// {project}: {status}, {time}
    public static func siriRun(project: String, status: String, time: String) -> String { say("siri.run", ["project": project, "status": status, "time": time]) }
    /// Run a pipeline on {branch} in {project}?
    public static func siriStartAsk(branch: String, project: String) -> String { say("siri.startAsk", ["branch": branch, "project": project]) }
    /// The pipeline of {project} is running
    public static func siriStarted(project: String) -> String { say("siri.started", ["project": project]) }
    /// {count} to-dos are waiting
    public static func siriWaiting(count: Int) -> String { say("siri.waiting", count: count, [:]) }
    /// Add a file
    public static var snippetAddFile: String { say("snippet.addFile") }
    /// Snippet created
    public static var snippetCreated: String { say("snippet.created") }
    /// Delete snippet
    public static var snippetDelete: String { say("snippet.delete") }
    /// Delete this snippet?
    public static var snippetDeleteAsk: String { say("snippet.deleteAsk") }
    /// Snippet deleted
    public static var snippetDeleted: String { say("snippet.deleted") }
    /// Remove file
    public static var snippetDropFile: String { say("snippet.dropFile") }
    /// File name, like tile.swift
    public static var snippetFile: String { say("snippet.file") }
    /// {count} lines
    public static func snippetLines(count: Int) -> String { say("snippet.lines", count: count, [:]) }
    /// New snippet
    public static var snippetNew: String { say("snippet.new") }
    /// Open file
    public static var snippetRead: String { say("snippet.read") }
    /// Snippet saved
    public static var snippetSaved: String { say("snippet.saved") }
    /// Visible to
    public static var snippetWho: String { say("snippet.who") }
    /// Write the code
    public static var snippetWrite: String { say("snippet.write") }
    /// No snippets yet
    public static var snippetsEmpty: String { say("snippets.empty") }
    /// A piece of code to keep or to send as a link.
    public static var snippetsEmptyText: String { say("snippets.emptyText") }
    /// Snippets
    public static var snippetsTitle: String { say("snippets.title") }
    /// A branch is made for the issue. The merge request closes it when merged.
    public static var startHint: String { say("start.hint") }
    /// Draft merge request
    public static var startReview: String { say("start.review") }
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
    /// Shrink while scrolling
    public static var tabsFolds: String { say("tabs.folds") }
    /// When off, the tab bar always stays in its place.
    public static var tabsFoldsText: String { say("tabs.foldsText") }
    /// Not in the tab bar
    public static var tabsHidden: String { say("tabs.hidden") }
    /// In the tab bar
    public static var tabsShown: String { say("tabs.shown") }
    /// Up to {count}, and search is always there. An iPad shows everything in the sidebar.
    public static func tabsText(count: Int) -> String { say("tabs.text", count: count, [:]) }
    /// On
    public static var tagAt: String { say("tag.at") }
    /// Copy name
    public static var tagCopy: String { say("tag.copy") }
    /// Delete the tag {name}?
    public static func tagDeleteAsk(name: String) -> String { say("tag.deleteAsk", ["name": name]) }
    /// Tag created
    public static var tagMade: String { say("tag.made") }
    /// Message, optional
    public static var tagMessage: String { say("tag.message") }
    /// Tag name
    public static var tagName: String { say("tag.name") }
    /// New tag
    public static var tagNew: String { say("tag.new") }
    /// No tags yet
    public static var tagsEmpty: String { say("tags.empty") }
    /// Applied
    public static var talkApplied: String { say("talk.applied") }
    /// Apply
    public static var talkApply: String { say("talk.apply") }
    /// Attach
    public static var talkAttach: String { say("talk.attach") }
    /// File
    public static var talkAttachFile: String { say("talk.attachFile") }
    /// Photo or video
    public static var talkAttachPhoto: String { say("talk.attachPhoto") }
    /// Bold
    public static var talkBold: String { say("talk.bold") }
    /// Comment
    public static var talkComment: String { say("talk.comment") }
    /// Delete this comment?
    public static var talkDeleteAsk: String { say("talk.deleteAsk") }
    /// Edit comment
    public static var talkEdit: String { say("talk.edit") }
    /// Search emoji by name
    public static var talkEmojiSearch: String { say("talk.emojiSearch") }
    /// Comment…
    public static var talkField: String { say("talk.field") }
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
    /// React
    public static var talkReact: String { say("talk.react") }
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
    /// Add time
    public static var timeAdd: String { say("time.add") }
    /// {n}d
    public static func timeDays(n: String) -> String { say("time.days", ["n": n]) }
    /// Estimate
    public static var timeEstimate: String { say("time.estimate") }
    /// A day has 8 hours, a week has 5 days, as GitLab counts them.
    public static var timeHint: String { say("time.hint") }
    /// {n}h
    public static func timeHours(n: String) -> String { say("time.hours", ["n": n]) }
    /// {time} left
    public static func timeLeft(time: String) -> String { say("time.left", ["time": time]) }
    /// {n}m
    public static func timeMinutes(n: String) -> String { say("time.minutes", ["n": n]) }
    /// {spent} of {all}
    public static func timeOf(all: String, spent: String) -> String { say("time.of", ["all": all, "spent": spent]) }
    /// {time} over
    public static func timeOver(time: String) -> String { say("time.over", ["time": time]) }
    /// Reset time spent
    public static var timeReset: String { say("time.reset") }
    /// spent
    public static var timeSpent: String { say("time.spent") }
    /// Time
    public static var timeTitle: String { say("time.title") }
    /// {n}w
    public static func timeWeeks(n: String) -> String { say("time.weeks", ["n": n]) }
    /// Asks for access
    public static var todoAccess: String { say("todo.access") }
    /// Wrote to you
    public static var todoAddressed: String { say("todo.addressed") }
    /// Your approval is needed
    public static var todoApproval: String { say("todo.approval") }
    /// Assigned this to you
    public static var todoAssigned: String { say("todo.assigned") }
    /// The pipeline failed
    public static var todoBuild: String { say("todo.build") }
    /// You added it yourself
    public static var todoMarked: String { say("todo.marked") }
    /// Mentioned you
    public static var todoMentioned: String { say("todo.mentioned") }
    /// Asks for your review
    public static var todoReview: String { say("todo.review") }
    /// Reviewed your changes
    public static var todoReviewed: String { say("todo.reviewed") }
    /// Removed from the merge train
    public static var todoTrain: String { say("todo.train") }
    /// Can't be merged
    public static var todoUnmergeable: String { say("todo.unmergeable") }
    /// The folder is empty
    public static var treeEmpty: String { say("tree.empty") }
    /// Repository
    public static var treeEverywhere: String { say("tree.everywhere") }
    /// This folder
    public static var treeHere: String { say("tree.here") }
    /// In the code
    public static var treeInCode: String { say("tree.inCode") }
    /// Rename or move
    public static var treeMove: String { say("tree.move") }
    /// New file
    public static var treeNewFile: String { say("tree.newFile") }
    /// folder/name.swift
    public static var treePath: String { say("tree.path") }
    /// Folders that don't exist yet are made.
    public static var treePathHint: String { say("tree.pathHint") }
    /// In this folder
    public static var treeSearch: String { say("tree.search") }
    /// There is a file with this name already.
    public static var treeTaken: String { say("tree.taken") }
    /// Check for updates
    public static var updateCheck: String { say("update.check") }
    /// Opens the release with the new ipa
    public static var updateHow: String { say("update.how") }
    /// Version {version} is out
    public static func updateNew(version: String) -> String { say("update.new", ["version": version]) }
    /// yours
    public static var updateYours: String { say("update.yours") }
    /// Address
    public static var welcomeAddress: String { say("welcome.address") }
    /// Type an address
    public static var welcomeAddressEmpty: String { say("welcome.addressEmpty") }
    /// Only https: over http anybody on the way could read your token.
    public static var welcomeAddressInsecure: String { say("welcome.addressInsecure") }
    /// This doesn't look like an address
    public static var welcomeAddressWrong: String { say("welcome.addressWrong") }
    /// Sign in to gitlab.com
    public static var welcomeCloud: String { say("welcome.cloud") }
    /// Code that you can change
    public static var welcomeCode: String { say("welcome.code") }
    /// A real editor, commits of many files, and a copy to read offline.
    public static var welcomeCodeText: String { say("welcome.codeText") }
    /// Look around first
    public static var welcomeDemo: String { say("welcome.demo") }
    /// My own GitLab
    public static var welcomeOwn: String { say("welcome.own") }
    /// Pipelines, live
    public static var welcomePipelines: String { say("welcome.pipelines") }
    /// See what failed and why, and run it again.
    public static var welcomePipelinesText: String { say("welcome.pipelinesText") }
    /// The app talks only to your GitLab. The token stays in the Keychain of this device.
    public static var welcomePrivacy: String { say("welcome.privacy") }
    /// Review anywhere
    public static var welcomeReviews: String { say("welcome.reviews") }
    /// Read a change, comment on a line, approve and merge.
    public static var welcomeReviewsText: String { say("welcome.reviewsText") }
    /// Your GitLab in your pocket
    public static var welcomeTagline: String { say("welcome.tagline") }
    /// Hold to choose a query
    public static var widgetsChoose: String { say("widgets.choose") }
    /// How much you did, day by day.
    public static var widgetsDaysAbout: String { say("widgets.days.about") }
    /// {count} actions
    public static func widgetsDaysCount(count: Int) -> String { say("widgets.days.count", count: count, [:]) }
    /// Activity
    public static var widgetsDaysTitle: String { say("widgets.days.title") }
    /// today
    public static var widgetsDaysToday: String { say("widgets.days.today") }
    /// Open Ponpoko once
    public static var widgetsDemo: String { say("widgets.demo") }
    /// Hidden by the app's lock
    public static var widgetsHidden: String { say("widgets.hidden") }
    /// What waits for your answer.
    public static var widgetsInboxAbout: String { say("widgets.inbox.about") }
    /// All done
    public static var widgetsInboxEmpty: String { say("widgets.inbox.empty") }
    /// Mark as done
    public static var widgetsMarkDone: String { say("widgets.markDone") }
    /// Can't be found
    public static var widgetsMissing: String { say("widgets.missing") }
    /// New issue
    public static var widgetsNew: String { say("widgets.new") }
    /// This signature has no App Group
    public static var widgetsNoGroup: String { say("widgets.noGroup") }
    /// Sign in to Ponpoko
    public static var widgetsNobody: String { say("widgets.nobody") }
    /// No connection
    public static var widgetsOffline: String { say("widgets.offline") }
    /// The answer to a query you saved in the app.
    public static var widgetsQuestionAbout: String { say("widgets.question.about") }
    /// Nothing found
    public static var widgetsQuestionNone: String { say("widgets.question.none") }
    /// Query
    public static var widgetsQuestionTitle: String { say("widgets.question.title") }
    /// The query has a mistake
    public static var widgetsRefused: String { say("widgets.refused") }
    /// Merge requests that wait for you, or your own.
    public static var widgetsReviewsAbout: String { say("widgets.reviews.about") }
    /// The latest pipeline of a project or a branch.
    public static var widgetsRunAbout: String { say("widgets.run.about") }
    /// No pipelines yet
    public static var widgetsRunNone: String { say("widgets.run.none") }
    /// Pipeline
    public static var widgetsRunTitle: String { say("widgets.run.title") }
    /// Search GitLab
    public static var widgetsSearch: String { say("widgets.search") }
    /// Sign in again
    public static var widgetsSignedOut: String { say("widgets.signedOut") }
    /// All pages
    public static var wikiAll: String { say("wiki.all") }
    /// Delete page
    public static var wikiDelete: String { say("wiki.delete") }
    /// Delete this page?
    public static var wikiDeleteAsk: String { say("wiki.deleteAsk") }
    /// Page deleted
    public static var wikiDeleted: String { say("wiki.deleted") }
    /// The wiki is empty
    public static var wikiEmpty: String { say("wiki.empty") }
    /// Notes, guides and decisions live here, next to the code.
    public static var wikiEmptyText: String { say("wiki.emptyText") }
    /// Write the first page
    public static var wikiFirst: String { say("wiki.first") }
    /// New page
    public static var wikiNew: String { say("wiki.new") }
    /// There is no such page yet
    public static var wikiNoPage: String { say("wiki.noPage") }
    /// Title, or folder/title
    public static var wikiPath: String { say("wiki.path") }
    /// Page saved
    public static var wikiSaved: String { say("wiki.saved") }
    /// Page title
    public static var wikiSearch: String { say("wiki.search") }
    /// Wiki
    public static var wikiTitle: String { say("wiki.title") }
    /// Write it
    public static var wikiWrite: String { say("wiki.write") }
}
