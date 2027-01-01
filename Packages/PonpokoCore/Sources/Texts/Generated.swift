// Written by tools/texts.py from common/texts. Do not edit.

extension T {
    /// Report a problem
    public static var aboutIssues: String { say("about.issues") }
    /// Licences
    public static var aboutLicences: String { say("about.licences") }
    /// Privacy policy
    public static var aboutPrivacy: String { say("about.privacy") }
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
    /// The browser
    public static var accessBrowser: String { say("access.browser") }
    /// This kind of access renews itself. You can take it back in GitLab, under Applications.
    public static var accessBrowserText: String { say("access.browserText") }
    /// Extend
    public static var accessLonger: String { say("access.longer") }
    /// Extend the token?
    public static var accessLongerAsk: String { say("access.longerAsk") }
    /// Extended until {day}
    public static func accessLongerDone(day: String) -> String { say("access.longerDone", ["day": day]) }
    /// The old one stops working at once.
    public static var accessLongerNote: String { say("access.longerNote") }
    /// GitLab makes a new token, and the app starts using it by itself. The old one stops working at once: if something else uses it, give it another one first.
    public static var accessLongerText: String { say("access.longerText") }
    /// The access token ends in {count} days
    public static func accessSoon(count: Int) -> String { say("access.soon", count: count, [:]) }
    /// Last used
    public static var accessUsed: String { say("access.used") }
    /// Signed in with
    public static var accessWay: String { say("access.way") }
    /// They open this project to scripts and bots without anybody's account.
    public static var accessTokensAbout: String { say("accessTokens.about") }
    /// They open this group to scripts and bots without anybody's account.
    public static var accessTokensAboutGroup: String { say("accessTokens.aboutGroup") }
    /// No access tokens yet
    public static var accessTokensEmpty: String { say("accessTokens.empty") }
    /// Access tokens
    public static var accessTokensTitle: String { say("accessTokens.title") }
    /// Emails
    public static var accountEmails: String { say("account.emails") }
    /// SSH keys
    public static var accountKeys: String { say("account.keys") }
    /// Password
    public static var accountPassword: String { say("account.password") }
    /// Active sessions
    public static var accountSessions: String { say("account.sessions") }
    /// Two-factor sign-in
    public static var accountTwoFactor: String { say("account.twoFactor") }
    /// On your GitLab
    public static var accountWeb: String { say("account.web") }
    /// GitLab lets nobody but itself change these, so its own page opens.
    public static var accountWebText: String { say("account.webText") }
    /// Everyone
    public static var activityAll: String { say("activity.all") }
    /// Nothing here yet
    public static var activityEmpty: String { say("activity.empty") }
    /// Mine
    public static var activityMine: String { say("activity.mine") }
    /// Announcements
    public static var adminAnnouncements: String { say("admin.announcements") }
    /// Appearance
    public static var adminAppearance: String { say("admin.appearance") }
    /// Applications
    public static var adminApplications: String { say("admin.applications") }
    /// Audit log
    public static var adminAudit: String { say("admin.audit") }
    /// Background jobs
    public static var adminBackground: String { say("admin.background") }
    /// Recently active
    public static var adminByActivity: String { say("admin.byActivity") }
    /// Newest first
    public static var adminByAge: String { say("admin.byAge") }
    /// Largest first
    public static var adminBySize: String { say("admin.bySize") }
    /// GitLab wants one more key
    public static var adminClosed: String { say("admin.closed") }
    /// This instance has Admin Mode on, and signing in through the browser doesn't get past it. Sign in with a token that has the api and admin_mode scopes.
    public static var adminClosedOAuth: String { say("admin.closedOAuth") }
    /// This instance has Admin Mode on, so a token needs the admin_mode scope too. Create a new one and sign in with it again.
    public static var adminClosedText: String { say("admin.closedText") }
    /// Background jobs have stopped
    public static var adminDown: String { say("admin.down") }
    /// No worker answers. Pipelines, emails and webhooks wait until Sidekiq is started again.
    public static var adminDownText: String { say("admin.downText") }
    /// The licence has expired
    public static var adminExpired: String { say("admin.expired") }
    /// For every project
    public static var adminForAll: String { say("admin.forAll") }
    /// What is set here works in every project of the instance.
    public static var adminForAllText: String { say("admin.forAllText") }
    /// Groups
    public static var adminGroups: String { say("admin.groups") }
    /// Search every group
    public static var adminGroupsSearch: String { say("admin.groupsSearch") }
    /// Background jobs are running late
    public static var adminLate: String { say("admin.late") }
    /// Create a token
    public static var adminNewToken: String { say("admin.newToken") }
    /// No groups yet
    public static var adminNoGroups: String { say("admin.noGroups") }
    /// Comments
    public static var adminNotes: String { say("admin.notes") }
    /// People
    public static var adminPeople: String { say("admin.people") }
    /// {plan}, until {day}
    public static func adminPlan(day: String, plan: String) -> String { say("admin.plan", ["day": day, "plan": plan]) }
    /// Search every project
    public static var adminProjectsSearch: String { say("admin.projectsSearch") }
    /// Settings
    public static var adminSettings: String { say("admin.settings") }
    /// {count} migrations have stopped
    public static func adminStuck(count: Int) -> String { say("admin.stuck", count: count, [:]) }
    /// Admin
    public static var adminTitle: String { say("admin.title") }
    /// People
    public static var adminUsers: String { say("admin.users") }
    /// {count} people are waiting to be let in
    public static func adminWaiting(count: Int) -> String { say("admin.waiting", count: count, [:]) }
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
    /// Analytics
    public static var analyticsTitle: String { say("analytics.title") }
    /// Bar on top
    public static var announcementBanner: String { say("announcement.banner") }
    /// Can be closed
    public static var announcementCloses: String { say("announcement.closes") }
    /// Colour
    public static var announcementColour: String { say("announcement.colour") }
    /// Delete the announcement?
    public static var announcementDeleteAsk: String { say("announcement.deleteAsk") }
    /// From
    public static var announcementFrom: String { say("announcement.from") }
    /// New announcement
    public static var announcementNew: String { say("announcement.new") }
    /// Note in the corner
    public static var announcementNotice: String { say("announcement.notice") }
    /// Only on pages
    public static var announcementPath: String { say("announcement.path") }
    /// Empty shows it everywhere. An asterisk stands for anything: /group/*
    public static var announcementPathText: String { say("announcement.pathText") }
    /// On air
    public static var announcementShown: String { say("announcement.shown") }
    /// What to say
    public static var announcementText: String { say("announcement.text") }
    /// Until
    public static var announcementTo: String { say("announcement.to") }
    /// Everybody sees them on top of the pages: maintenance, an update, a new rule.
    public static var announcementsAbout: String { say("announcements.about") }
    /// No announcements
    public static var announcementsNone: String { say("announcements.none") }
    /// Delete files
    public static var artifactsDelete: String { say("artifacts.delete") }
    /// Delete the files of this job?
    public static var artifactsDeleteAsk: String { say("artifacts.deleteAsk") }
    /// Keep for good
    public static var artifactsKeep: String { say("artifacts.keep") }
    /// kept for good
    public static var artifactsKept: String { say("artifacts.kept") }
    /// No files
    public static var artifactsNone: String { say("artifacts.none") }
    /// Files of {job}
    public static func artifactsOf(job: String) -> String { say("artifacts.of", ["job": job]) }
    /// Read by GitLab
    public static var artifactsReports: String { say("artifacts.reports") }
    /// Files
    public static var artifactsTitle: String { say("artifacts.title") }
    /// until {day}
    public static func artifactsUntil(day: String) -> String { say("artifacts.until", ["day": day]) }
    /// Container image
    public static var assetImage: String { say("asset.image") }
    /// Something else
    public static var assetOther: String { say("asset.other") }
    /// Package
    public static var assetPackage: String { say("asset.package") }
    /// Instructions
    public static var assetRunbook: String { say("asset.runbook") }
    /// Nothing in the log yet
    public static var auditNone: String { say("audit.none") }
    /// Everybody on this GitLab will see it. The one you have now can't be brought back from here.
    public static var avatarAbout: String { say("avatar.about") }
    /// Change picture
    public static var avatarChange: String { say("avatar.change") }
    /// Picture changed
    public static var avatarDone: String { say("avatar.done") }
    /// New picture
    public static var avatarTitle: String { say("avatar.title") }
    /// This picture can't be read
    public static var avatarUnread: String { say("avatar.unread") }
    /// Use this picture
    public static var avatarUse: String { say("avatar.use") }
    /// {busy} of {of} busy
    public static func backgroundBusy(busy: String, of: String) -> String { say("background.busy", ["busy": busy, "of": of]) }
    /// Given up
    public static var backgroundDead: String { say("background.dead") }
    /// Failed jobs are tried again. Those that never worked out are given up.
    public static var backgroundDeadText: String { say("background.deadText") }
    /// Done
    public static var backgroundDone: String { say("background.done") }
    /// Empty
    public static var backgroundEmpty: String { say("background.empty") }
    /// Failed
    public static var backgroundFailed: String { say("background.failed") }
    /// Database migrations
    public static var backgroundMigrations: String { say("background.migrations") }
    /// They run after an update of GitLab. The next update waits until they are over.
    public static var backgroundMigrationsText: String { say("background.migrationsText") }
    /// Queues
    public static var backgroundQueues: String { say("background.queues") }
    /// Started {time}
    public static func backgroundSince(time: String) -> String { say("background.since", ["time": time]) }
    /// {count} jobs waiting
    public static func backgroundWaiting(count: Int) -> String { say("background.waiting", count: count, [:]) }
    /// Workers
    public static var backgroundWorkers: String { say("background.workers") }
    /// Always
    public static var behaviourAlways: String { say("behaviour.always") }
    /// As in the request
    public static var behaviourAsked: String { say("behaviour.asked") }
    /// Dates
    public static var behaviourDates: String { say("behaviour.dates") }
    /// Open links in the app
    public static var behaviourInside: String { say("behaviour.inside") }
    /// Pages of your GitLab open in the app's own screens either way.
    public static var behaviourInsideText: String { say("behaviour.insideText") }
    /// When merging
    public static var behaviourMerging: String { say("behaviour.merging") }
    /// What is switched on when you press Merge. You can still change it there.
    public static var behaviourMergingText: String { say("behaviour.mergingText") }
    /// Never
    public static var behaviourNever: String { say("behaviour.never") }
    /// Load pictures
    public static var behaviourPictures: String { say("behaviour.pictures") }
    /// Those already on the device are always shown. A tap loads a picture that is missing.
    public static var behaviourPicturesText: String { say("behaviour.picturesText") }
    /// Show the picture
    public static var behaviourShowPicture: String { say("behaviour.showPicture") }
    /// Behaviour
    public static var behaviourTitle: String { say("behaviour.title") }
    /// On Wi-Fi
    public static var behaviourWifi: String { say("behaviour.wifi") }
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
    /// Keep the latest artifacts
    public static var ciArtifacts: String { say("ci.artifacts") }
    /// Even when their time is up.
    public static var ciArtifactsText: String { say("ci.artifactsText") }
    /// Builds, tests and deploys without a CI/CD file.
    public static var ciAutoText: String { say("ci.autoText") }
    /// Separate caches for protected branches
    public static var ciCaches: String { say("ci.caches") }
    /// Cancel outdated pipelines
    public static var ciCancel: String { say("ci.cancel") }
    /// A new push stops what still runs for the previous one.
    public static var ciCancelText: String { say("ci.cancelText") }
    /// Git depth
    public static var ciDepth: String { say("ci.depth") }
    /// How many last commits a job downloads. 0 means all.
    public static var ciDepthText: String { say("ci.depthText") }
    /// CI/CD file
    public static var ciFile: String { say("ci.file") }
    /// Empty means .gitlab-ci.yml.
    public static var ciFileText: String { say("ci.fileText") }
    /// Pipelines of forks may run here
    public static var ciForks: String { say("ci.forks") }
    /// Skip outdated deployments
    public static var ciForward: String { say("ci.forward") }
    /// An older version never lands over a newer one.
    public static var ciForwardText: String { say("ci.forwardText") }
    /// Group runners
    public static var ciGroup: String { say("ci.group") }
    /// Public pipelines
    public static var ciPublic: String { say("ci.public") }
    /// Logs and artifacts are seen by everybody who sees the project.
    public static var ciPublicText: String { say("ci.publicText") }
    /// Allow rollbacks all the same
    public static var ciRollback: String { say("ci.rollback") }
    /// Instance runners
    public static var ciShared: String { say("ci.shared") }
    /// Job timeout, seconds
    public static var ciTimeout: String { say("ci.timeout") }
    /// A job that runs longer is stopped.
    public static var ciTimeoutText: String { say("ci.timeoutText") }
    /// Redirect addresses
    public static var clientCallback: String { say("client.callback") }
    /// One on each line.
    public static var clientCallbackText: String { say("client.callbackText") }
    /// Confidential
    public static var clientConfidential: String { say("client.confidential") }
    /// For services with a server of their own. Apps on phones and computers can’t keep a secret.
    public static var clientConfidentialText: String { say("client.confidentialText") }
    /// Copy application ID
    public static var clientCopy: String { say("client.copy") }
    /// Delete {name}?
    public static func clientDeleteAsk(name: String) -> String { say("client.deleteAsk", ["name": name]) }
    /// Everybody who signed in through it is signed out there.
    public static var clientDeleteText: String { say("client.deleteText") }
    /// Application ID
    public static var clientId: String { say("client.id") }
    /// New application
    public static var clientNew: String { say("client.new") }
    /// Secret
    public static var clientSecret: String { say("client.secret") }
    /// Invite to Ponpoko
    public static var clientsInvite: String { say("clients.invite") }
    /// A QR code or a link that sets the app up for this GitLab. A colleague signs in through the browser, without a token.
    public static var clientsInviteText: String { say("clients.inviteText") }
    /// No applications yet
    public static var clientsNone: String { say("clients.none") }
    /// Register Ponpoko here
    public static var clientsRegister: String { say("clients.register") }
    /// One tap, and everybody on this GitLab can sign in to the app through the browser instead of a token.
    public static var clientsRegisterText: String { say("clients.registerText") }
    /// Ponpoko is registered
    public static var clientsRegistered: String { say("clients.registered") }
    /// Add a VS Code theme
    public static var codeBringTheme: String { say("code.bringTheme") }
    /// A file named like night-owl-color-theme.json, from the theme's repository or its extension.
    public static var codeBringThemeText: String { say("code.bringThemeText") }
    /// Changes
    public static var codeChanges: String { say("code.changes") }
    /// Blue and orange
    public static var codeDistinct: String { say("code.distinct") }
    /// Editor
    public static var codeEditor: String { say("code.editor") }
    /// Indent
    public static var codeIndent: String { say("code.indent") }
    /// As in the file
    public static var codeIndentFile: String { say("code.indentFile") }
    /// {count} spaces
    public static func codeIndentSpaces(count: Int) -> String { say("code.indentSpaces", count: count, [:]) }
    /// Tab
    public static var codeIndentTab: String { say("code.indentTab") }
    /// Invisible characters
    public static var codeInvisibles: String { say("code.invisibles") }
    /// {file} has no theme in it
    public static func codeNotTheme(file: String) -> String { say("code.notTheme", ["file": file]) }
    /// Line numbers
    public static var codeNumbers: String { say("code.numbers") }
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
    /// Add a part
    public static var commandAddChild: String { say("command.add_child") }
    /// Approve
    public static var commandApprove: String { say("command.approve") }
    /// Assign to somebody
    public static var commandAssign: String { say("command.assign") }
    /// Ask for a review
    public static var commandAssignReviewer: String { say("command.assign_reviewer") }
    /// Another blocks it
    public static var commandBlockedBy: String { say("command.blocked_by") }
    /// It blocks another
    public static var commandBlocks: String { say("command.blocks") }
    /// Move to another column of a board
    public static var commandBoardMove: String { say("command.board_move") }
    /// Clear how it is going
    public static var commandClearHealthStatus: String { say("command.clear_health_status") }
    /// Take the weight off
    public static var commandClearWeight: String { say("command.clear_weight") }
    /// Copy to another project
    public static var commandClone: String { say("command.clone") }
    /// Close
    public static var commandClose: String { say("command.close") }
    /// Make it confidential
    public static var commandConfidential: String { say("command.confidential") }
    /// Copy labels and milestone from another
    public static var commandCopyMetadata: String { say("command.copy_metadata") }
    /// Start a merge request
    public static var commandCreateMergeRequest: String { say("command.create_merge_request") }
    /// Mark my to-do as done
    public static var commandDone: String { say("command.done") }
    /// Done
    public static var commandDoneNote: String { say("command.done_note") }
    /// Mark as a draft
    public static var commandDraft: String { say("command.draft") }
    /// Set a due date
    public static var commandDue: String { say("command.due") }
    /// Close as a duplicate
    public static var commandDuplicate: String { say("command.duplicate") }
    /// Put into an epic
    public static var commandEpic: String { say("command.epic") }
    /// Estimate the time
    public static var commandEstimate: String { say("command.estimate") }
    /// Say how it is going
    public static var commandHealthStatus: String { say("command.health_status") }
    /// Suggestions
    public static var commandHints: String { say("command.hints") }
    /// Only for members of the project
    public static var commandInternalNote: String { say("command.internal_note") }
    /// Plan for an iteration
    public static var commandIteration: String { say("command.iteration") }
    /// Add labels
    public static var commandLabel: String { say("command.label") }
    /// Lock the discussion
    public static var commandLock: String { say("command.lock") }
    /// Merge
    public static var commandMerge: String { say("command.merge") }
    /// Set a milestone
    public static var commandMilestone: String { say("command.milestone") }
    /// Move to another project
    public static var commandMove: String { say("command.move") }
    /// Make it an epic
    public static var commandPromote: String { say("command.promote") }
    /// Turn into another kind
    public static var commandPromoteTo: String { say("command.promote_to") }
    /// Make it an incident
    public static var commandPromoteToIncident: String { say("command.promote_to_incident") }
    /// Add or take back a reaction
    public static var commandReact: String { say("command.react") }
    /// Mark as ready
    public static var commandReady: String { say("command.ready") }
    /// Assign to somebody else instead
    public static var commandReassign: String { say("command.reassign") }
    /// Ask somebody else for a review instead
    public static var commandReassignReviewer: String { say("command.reassign_reviewer") }
    /// Rebase
    public static var commandRebase: String { say("command.rebase") }
    /// Replace all labels
    public static var commandRelabel: String { say("command.relabel") }
    /// Link another issue
    public static var commandRelate: String { say("command.relate") }
    /// Take a part out
    public static var commandRemoveChild: String { say("command.remove_child") }
    /// Take the due date off
    public static var commandRemoveDueDate: String { say("command.remove_due_date") }
    /// Take out of the epic
    public static var commandRemoveEpic: String { say("command.remove_epic") }
    /// Take the estimate off
    public static var commandRemoveEstimate: String { say("command.remove_estimate") }
    /// Take out of the iteration
    public static var commandRemoveIteration: String { say("command.remove_iteration") }
    /// Take the milestone off
    public static var commandRemoveMilestone: String { say("command.remove_milestone") }
    /// Take out of what it is a part of
    public static var commandRemoveParent: String { say("command.remove_parent") }
    /// Clear the time spent
    public static var commandRemoveTimeSpent: String { say("command.remove_time_spent") }
    /// Take the Zoom meeting off
    public static var commandRemoveZoom: String { say("command.remove_zoom") }
    /// Open again
    public static var commandReopen: String { say("command.reopen") }
    /// Ask for a review
    public static var commandRequestReview: String { say("command.request_review") }
    /// Run a pipeline
    public static var commandRunPipeline: String { say("command.run_pipeline") }
    /// Set what it is a part of
    public static var commandSetParent: String { say("command.set_parent") }
    /// Set the severity
    public static var commandSeverity: String { say("command.severity") }
    /// Add ¯\_(ツ)_/¯
    public static var commandShrug: String { say("command.shrug") }
    /// Add time spent
    public static var commandSpend: String { say("command.spend") }
    /// Change the status
    public static var commandStatus: String { say("command.status") }
    /// Submit my review
    public static var commandSubmitReview: String { say("command.submit_review") }
    /// Turn notifications on
    public static var commandSubscribe: String { say("command.subscribe") }
    /// Add (╯°□°)╯︵ ┻━┻
    public static var commandTableflip: String { say("command.tableflip") }
    /// Change the target branch
    public static var commandTargetBranch: String { say("command.target_branch") }
    /// Change the title
    public static var commandTitle: String { say("command.title") }
    /// Add a to-do for me
    public static var commandTodo: String { say("command.todo") }
    /// Change the kind
    public static var commandType: String { say("command.type") }
    /// Take the approval back
    public static var commandUnapprove: String { say("command.unapprove") }
    /// Take somebody off
    public static var commandUnassign: String { say("command.unassign") }
    /// Take a reviewer off
    public static var commandUnassignReviewer: String { say("command.unassign_reviewer") }
    /// Take labels off
    public static var commandUnlabel: String { say("command.unlabel") }
    /// Remove a link
    public static var commandUnlink: String { say("command.unlink") }
    /// Unlock the discussion
    public static var commandUnlock: String { say("command.unlock") }
    /// Turn notifications off
    public static var commandUnsubscribe: String { say("command.unsubscribe") }
    /// Set the weight
    public static var commandWeight: String { say("command.weight") }
    /// Add a Zoom meeting
    public static var commandZoom: String { say("command.zoom") }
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
    /// Address
    public static var commonAddress: String { say("common.address") }
    /// All
    public static var commonAll: String { say("common.all") }
    /// Any
    public static var commonAny: String { say("common.any") }
    /// Open in browser
    public static var commonBrowser: String { say("common.browser") }
    /// Cancel
    public static var commonCancel: String { say("common.cancel") }
    /// Choose something in the list
    public static var commonChoose: String { say("common.choose") }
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
    /// Name
    public static var commonName: String { say("common.name") }
    /// Next
    public static var commonNext: String { say("common.next") }
    /// No
    public static var commonNo: String { say("common.no") }
    /// This can't be undone.
    public static var commonNoReturn: String { say("common.noReturn") }
    /// Nobody
    public static var commonNobody: String { say("common.nobody") }
    /// None
    public static var commonNone: String { say("common.none") }
    /// now
    public static var commonNow: String { say("common.now") }
    /// Off
    public static var commonOff: String { say("common.off") }
    /// Showing what was here {time}
    public static func commonOld(time: String) -> String { say("common.old", ["time": time]) }
    /// On
    public static var commonOn: String { say("common.on") }
    /// Unfolded
    public static var commonOpened: String { say("common.opened") }
    /// Pause
    public static var commonPause: String { say("common.pause") }
    /// Picture
    public static var commonPicture: String { say("common.picture") }
    /// Play
    public static var commonPlay: String { say("common.play") }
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
    /// Yes
    public static var commonYes: String { say("common.yes") }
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
    /// The configuration has mistakes
    public static var configBroken: String { say("config.broken") }
    /// With a delay
    public static var configDelayed: String { say("config.delayed") }
    /// The configuration is valid
    public static var configFine: String { say("config.fine") }
    /// As a push to the branch
    public static var configImitate: String { say("config.imitate") }
    /// Leaves only the jobs that rules let into a pipeline of {branch}. Nothing is started.
    public static func configImitateText(branch: String) -> String { say("config.imitateText", ["branch": branch]) }
    /// By hand
    public static var configManual: String { say("config.manual") }
    /// On failure
    public static var configOnFailure: String { say("config.onFailure") }
    /// Check the configuration
    public static var configTitle: String { say("config.title") }
    /// Full configuration
    public static var configWhole: String { say("config.whole") }
    /// With everything that is included and extended put in its place.
    public static var configWholeText: String { say("config.wholeText") }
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
    /// Every day at {time}
    public static func cronDaily(time: String) -> String { say("cron.daily", ["time": time]) }
    /// Every hour at {minute}
    public static func cronHourly(minute: String) -> String { say("cron.hourly", ["minute": minute]) }
    /// On day {day} of every month at {time}
    public static func cronMonthly(day: String, time: String) -> String { say("cron.monthly", ["day": day, "time": time]) }
    /// {days} at {time}
    public static func cronWeekly(days: String, time: String) -> String { say("cron.weekly", ["days": days, "time": time]) }
    /// On weekdays at {time}
    public static func cronWorkdays(time: String) -> String { say("cron.workdays", ["time": time]) }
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
    /// No dependencies found
    public static var dependenciesNone: String { say("dependencies.none") }
    /// Dependency scanning in CI fills this list.
    public static var dependenciesNoneText: String { say("dependencies.noneText") }
    /// Search dependencies
    public static var dependenciesSearch: String { say("dependencies.search") }
    /// Dependencies
    public static var dependenciesTitle: String { say("dependencies.title") }
    /// With vulnerabilities
    public static var dependenciesWeak: String { say("dependencies.weak") }
    /// File
    public static var dependencyFile: String { say("dependency.file") }
    /// Licence
    public static var dependencyLicence: String { say("dependency.licence") }
    /// Package manager
    public static var dependencyManager: String { say("dependency.manager") }
    /// Version
    public static var dependencyVersion: String { say("dependency.version") }
    /// A login and a password for a machine that pulls code, images or packages.
    public static var deployTokensAbout: String { say("deployTokens.about") }
    /// No deploy tokens yet
    public static var deployTokensEmpty: String { say("deployTokens.empty") }
    /// Deploy tokens
    public static var deployTokensTitle: String { say("deployTokens.title") }
    /// Deploy again
    public static var deploymentAgain: String { say("deployment.again") }
    /// Deploy this version again?
    public static var deploymentAgainAsk: String { say("deployment.againAsk") }
    /// Approve
    public static var deploymentApprove: String { say("deployment.approve") }
    /// Roll back
    public static var deploymentBack: String { say("deployment.back") }
    /// Roll back to “{commit}”?
    public static func deploymentBackAsk(commit: String) -> String { say("deployment.backAsk", ["commit": commit]) }
    /// The job that deployed it runs again.
    public static var deploymentBackText: String { say("deployment.backText") }
    /// Here now
    public static var deploymentNow: String { say("deployment.now") }
    /// Reject
    public static var deploymentReject: String { say("deployment.reject") }
    /// Deployment started
    public static var deploymentStarted: String { say("deployment.started") }
    /// Needs {count} approvals
    public static func deploymentWaits(count: Int) -> String { say("deployment.waits", count: count, [:]) }
    /// Swipe right to put an earlier version back.
    public static var deploymentsHint: String { say("deployments.hint") }
    /// Deployments
    public static var deploymentsTitle: String { say("deployments.title") }
    /// Add a design
    public static var designAdd: String { say("design.add") }
    /// The one before
    public static var designBefore: String { say("design.before") }
    /// Comment
    public static var designComment: String { say("design.comment") }
    /// Delete this design?
    public static var designDeleteAsk: String { say("design.deleteAsk") }
    /// Design deleted
    public static var designDeleted: String { say("design.deleted") }
    /// Show resolved
    public static var designDone: String { say("design.done") }
    /// This GitLab gives pictures of designs only to a browser. Since 19.3 they are shown here.
    public static var designElsewhere: String { say("design.elsewhere") }
    /// The next one
    public static var designNext: String { say("design.next") }
    /// {n} of {all}
    public static func designOf(all: String, n: String) -> String { say("design.of", ["all": all, "n": n]) }
    /// Tap the place it is about
    public static var designPlace: String { say("design.place") }
    /// No comments
    public static var designQuiet: String { say("design.quiet") }
    /// Tap Comment, then the place it is about.
    public static var designQuietAbout: String { say("design.quietAbout") }
    /// Comment {n}
    public static func designRemark(n: String) -> String { say("design.remark", ["n": n]) }
    /// {count} comments
    public static func designRemarks(count: Int) -> String { say("design.remarks", count: count, [:]) }
    /// Comments
    public static var designTalk: String { say("design.talk") }
    /// Designs
    public static var designTitle: String { say("design.title") }
    /// Write to
    public static var deskAddress: String { say("desk.address") }
    /// Reply by email
    public static var deskAnswer: String { say("desk.answer") }
    /// Address copied
    public static var deskCopied: String { say("desk.copied") }
    /// No letters
    public static var deskEmpty: String { say("desk.empty") }
    /// When someone writes to the project by email, the letter appears here as an issue.
    public static var deskEmptyText: String { say("desk.emptyText") }
    /// Will be emailed to {address}
    public static func deskGoes(address: String) -> String { say("desk.goes", ["address": address]) }
    /// By email
    public static var deskLetter: String { say("desk.letter") }
    /// Search letters
    public static var deskSearch: String { say("desk.search") }
    /// Service Desk
    public static var deskTitle: String { say("desk.title") }
    /// No answer yet
    public static var deskUnanswered: String { say("desk.unanswered") }
    /// Changed from line {line}
    public static func diffHunk(line: String) -> String { say("diff.hunk", ["line": line]) }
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
    /// Two columns
    public static var diffSplits: String { say("diff.splits") }
    /// Before and after stand side by side where there is room: on an iPad, or on a phone lying on its side.
    public static var diffSplitsText: String { say("diff.splitsText") }
    /// The server didn't send this change: it is too large.
    public static var diffTooLarge: String { say("diff.tooLarge") }
    /// Collected from your activity on GitLab. What you did in projects you have since left isn't there.
    public static var digestAbout: String { say("digest.about") }
    /// Closed
    public static var digestClosed: String { say("digest.closed") }
    /// Commits
    public static var digestCommits: String { say("digest.commits") }
    /// Copy as text
    public static var digestCopy: String { say("digest.copy") }
    /// Copy as Markdown
    public static var digestCopyMarkdown: String { say("digest.copyMarkdown") }
    /// Nothing yet
    public static var digestEmpty: String { say("digest.empty") }
    /// Merges, reviews, issues and commits of these days show up here, ready to copy for a stand-up.
    public static var digestEmptyText: String { say("digest.emptyText") }
    /// Merged
    public static var digestMerged: String { say("digest.merged") }
    /// Opened
    public static var digestOpened: String { say("digest.opened") }
    /// {count} commits to {branch}
    public static func digestPushed(count: Int, branch: String) -> String { say("digest.pushed", count: count, ["branch": branch]) }
    /// {count} comments
    public static func digestRemarks(count: Int) -> String { say("digest.remarks", count: count, [:]) }
    /// Reviewed
    public static var digestReviewed: String { say("digest.reviewed") }
    /// Since {day}
    public static func digestSince(day: String) -> String { say("digest.since", ["day": day]) }
    /// Tags
    public static var digestTags: String { say("digest.tags") }
    /// Discussed
    public static var digestTalked: String { say("digest.talked") }
    /// What I did
    public static var digestTitle: String { say("digest.title") }
    /// Today
    public static var digestToday: String { say("digest.today") }
    /// 7 days
    public static var digestWeek: String { say("digest.week") }
    /// Last 7 days
    public static var digestWeekHead: String { say("digest.weekHead") }
    /// Yesterday
    public static var digestYesterday: String { say("digest.yesterday") }
    /// Change failure rate
    public static var doraFailures: String { say("dora.failures") }
    /// Deployment frequency
    public static var doraFrequency: String { say("dora.frequency") }
    /// Lead time for changes
    public static var doraLead: String { say("dora.lead") }
    /// {number} a day
    public static func doraPerDay(number: String) -> String { say("dora.perDay", ["number": number]) }
    /// Time to restore
    public static var doraRestore: String { say("dora.restore") }
    /// The four DORA metrics: how fast and how safely code reaches production.
    public static var doraText: String { say("dora.text") }
    /// About this issue
    public static var duoAboutIssue: String { say("duo.aboutIssue") }
    /// About this job
    public static var duoAboutJob: String { say("duo.aboutJob") }
    /// About this merge request
    public static var duoAboutMerge: String { say("duo.aboutMerge") }
    /// About this vulnerability
    public static var duoAboutWeakness: String { say("duo.aboutWeakness") }
    /// What does it change?
    public static var duoAskChanges: String { say("duo.askChanges") }
    /// How do I cache dependencies in CI?
    public static var duoAskCi: String { say("duo.askCi") }
    /// How dangerous is it?
    public static var duoAskDanger: String { say("duo.askDanger") }
    /// How do I fix it?
    public static var duoAskFix: String { say("duo.askFix") }
    /// How do I undo a pushed commit?
    public static var duoAskGit: String { say("duo.askGit") }
    /// What’s left to do?
    public static var duoAskNext: String { say("duo.askNext") }
    /// What makes a good merge request?
    public static var duoAskReview: String { say("duo.askReview") }
    /// What could break?
    public static var duoAskRisks: String { say("duo.askRisks") }
    /// Sum it up
    public static var duoAskSummary: String { say("duo.askSummary") }
    /// Why did it fail?
    public static var duoAskWhy: String { say("duo.askWhy") }
    /// Ask GitLab Duo
    public static var duoExplain: String { say("duo.explain") }
    /// Ask about anything
    public static var duoHello: String { say("duo.hello") }
    /// GitLab Duo answers on your server. It can be wrong.
    public static var duoHelloText: String { say("duo.helloText") }
    /// No answer came. Try once more.
    public static var duoLost: String { say("duo.lost") }
    /// New chat
    public static var duoNew: String { say("duo.new") }
    /// No chats yet
    public static var duoNoTalks: String { say("duo.noTalks") }
    /// Message
    public static var duoPrompt: String { say("duo.prompt") }
    /// Send
    public static var duoSend: String { say("duo.send") }
    /// Stop
    public static var duoStop: String { say("duo.stop") }
    /// Chats
    public static var duoTalks: String { say("duo.talks") }
    /// Thinking…
    public static var duoThinking: String { say("duo.thinking") }
    /// Untitled
    public static var duoUntitled: String { say("duo.untitled") }
    /// Comment
    public static var editorComment: String { say("editor.comment") }
    /// Move line down
    public static var editorDown: String { say("editor.down") }
    /// Find
    public static var editorFind: String { say("editor.find") }
    /// Fold
    public static var editorFold: String { say("editor.fold") }
    /// Fold everything
    public static var editorFoldAll: String { say("editor.foldAll") }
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
    /// Unfold
    public static var editorUnfold: String { say("editor.unfold") }
    /// Unfold everything
    public static var editorUnfoldAll: String { say("editor.unfoldAll") }
    /// Move line up
    public static var editorUp: String { say("editor.up") }
    /// Active
    public static var environmentActive: String { say("environment.active") }
    /// Stops {time}
    public static func environmentAutoStop(time: String) -> String { say("environment.autoStop", ["time": time]) }
    /// Environment created
    public static var environmentCreated: String { say("environment.created") }
    /// Delete environment
    public static var environmentDelete: String { say("environment.delete") }
    /// Delete this environment?
    public static var environmentDeleteAsk: String { say("environment.deleteAsk") }
    /// Environment deleted
    public static var environmentDeleted: String { say("environment.deleted") }
    /// Stop without clean-up
    public static var environmentForce: String { say("environment.force") }
    /// The clean-up job is left out: what it would remove stays on the server.
    public static var environmentForceText: String { say("environment.forceText") }
    /// Name
    public static var environmentName: String { say("environment.name") }
    /// Nothing deployed yet
    public static var environmentNever: String { say("environment.never") }
    /// New environment
    public static var environmentNew: String { say("environment.new") }
    /// Active
    public static var environmentRuns: String { say("environment.runs") }
    /// Stop environment
    public static var environmentStop: String { say("environment.stop") }
    /// Stop this environment?
    public static var environmentStopAsk: String { say("environment.stopAsk") }
    /// Its clean-up job runs, if there is one.
    public static var environmentStopText: String { say("environment.stopText") }
    /// Stopped
    public static var environmentStopped: String { say("environment.stopped") }
    /// Environment is stopping
    public static var environmentStoppedDone: String { say("environment.stoppedDone") }
    /// Stopped
    public static var environmentStoppedOne: String { say("environment.stoppedOne") }
    /// Stopping
    public static var environmentStopping: String { say("environment.stopping") }
    /// For
    public static var environmentTier: String { say("environment.tier") }
    /// No environments yet
    public static var environmentsEmpty: String { say("environments.empty") }
    /// They appear with the first job that deploys something.
    public static var environmentsEmptyText: String { say("environments.emptyText") }
    /// Name, from three letters
    public static var environmentsSearch: String { say("environments.search") }
    /// Environments
    public static var environmentsTitle: String { say("environments.title") }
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
    /// Times
    public static var faultCount: String { say("fault.count") }
    /// Last 24 hours
    public static var faultDay: String { say("fault.day") }
    /// First seen
    public static var faultFirst: String { say("fault.first") }
    /// Ignored
    public static var faultIgnored: String { say("fault.ignored") }
    /// Issue
    public static var faultIssue: String { say("fault.issue") }
    /// Last seen
    public static var faultLast: String { say("fault.last") }
    /// Create issue
    public static var faultMakeIssue: String { say("fault.makeIssue") }
    /// Unresolved
    public static var faultOpen: String { say("fault.open") }
    /// Resolved
    public static var faultOver: String { say("fault.over") }
    /// {count} users
    public static func faultPeople(count: Int) -> String { say("fault.people", count: count, [:]) }
    /// Since release
    public static var faultSince: String { say("fault.since") }
    /// {count} times
    public static func faultTimes(count: Int) -> String { say("fault.times", count: count, [:]) }
    /// Error
    public static var faultTitle: String { say("fault.title") }
    /// Latest release
    public static var faultUpTo: String { say("fault.upTo") }
    /// Stack trace
    public static var faultWay: String { say("fault.way") }
    /// Where
    public static var faultWhere: String { say("fault.where") }
    /// Users
    public static var faultWho: String { say("fault.who") }
    /// No errors
    public static var faultsEmpty: String { say("faults.empty") }
    /// Whatever breaks in the running app will show up here.
    public static var faultsEmptyText: String { say("faults.emptyText") }
    /// New
    public static var faultsNew: String { say("faults.new") }
    /// Frequent
    public static var faultsOften: String { say("faults.often") }
    /// Recent
    public static var faultsRecent: String { say("faults.recent") }
    /// Search errors
    public static var faultsSearch: String { say("faults.search") }
    /// Errors
    public static var faultsTitle: String { say("faults.title") }
    /// Large files are kept apart from the code.
    public static var featureLFS: String { say("feature.LFS") }
    /// Analytics
    public static var featureAnalytics: String { say("feature.analytics") }
    /// Repository
    public static var featureCode: String { say("feature.code") }
    /// Everyone
    public static var featureEverybody: String { say("feature.everybody") }
    /// Members only
    public static var featureMembers: String { say("feature.members") }
    /// Monitoring
    public static var featureMonitor: String { say("feature.monitor") }
    /// Off
    public static var featureOff: String { say("feature.off") }
    /// On
    public static var featureOn: String { say("feature.on") }
    /// Anyone
    public static var featurePublic: String { say("feature.public") }
    /// Security
    public static var featureSecurity: String { say("feature.security") }
    /// “Everyone” is everybody who can see the project. What is off disappears from it.
    public static var featuresHint: String { say("features.hint") }
    /// This isn't text
    public static var fileBinary: String { say("file.binary") }
    /// Blame
    public static var fileBlame: String { say("file.blame") }
    /// This file can't be read
    public static var fileBroken: String { say("file.broken") }
    /// Copy contents
    public static var fileCopy: String { say("file.copy") }
    /// Edited, not committed
    public static var fileEdited: String { say("file.edited") }
    /// An empty table
    public static var fileEmptySheet: String { say("file.emptySheet") }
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
    /// The first {n} rows of {all} are shown
    public static func fileSheetMore(all: String, n: String) -> String { say("file.sheetMore", ["all": all, "n": n]) }
    /// Show source
    public static var fileSource: String { say("file.source") }
    /// Wrap lines
    public static var fileWrap: String { say("file.wrap") }
    /// Files can hold up to {count} projects
    public static func filesFull(count: Int) -> String { say("files.full", count: count, [:]) }
    /// Removed from Files
    public static var filesHidden: String { say("files.hidden") }
    /// Remove from Files
    public static var filesHide: String { say("files.hide") }
    /// Read only, downloaded as you open it
    public static var filesHint: String { say("files.hint") }
    /// Show in Files
    public static var filesShow: String { say("files.show") }
    /// Now in the Files app
    public static var filesShown: String { say("files.shown") }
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
    /// They stand on the home screen, in widgets and, if you like, in tabs.
    public static var filtersAbout: String { say("filters.about") }
    /// Assigned to me
    public static var filtersAssigned: String { say("filters.assigned") }
    /// Created by me
    public static var filtersCreated: String { say("filters.created") }
    /// Delete filter
    public static var filtersDelete: String { say("filters.delete") }
    /// Delete this filter?
    public static var filtersDeleteAsk: String { say("filters.deleteAsk") }
    /// Drafts
    public static var filtersDraft: String { say("filters.draft") }
    /// Without drafts
    public static var filtersDraftNone: String { say("filters.draftNone") }
    /// Only drafts
    public static var filtersDraftOnly: String { say("filters.draftOnly") }
    /// Edit filter
    public static var filtersEdit: String { say("filters.edit") }
    /// Nothing fits
    public static var filtersEmpty: String { say("filters.empty") }
    /// Things that fit will show up here.
    public static var filtersEmptyText: String { say("filters.emptyText") }
    /// This filter was deleted
    public static var filtersGone: String { say("filters.gone") }
    /// In a group…
    public static var filtersGroup: String { say("filters.group") }
    /// Look for
    public static var filtersKind: String { say("filters.kind") }
    /// Found on your issues and merge requests.
    public static var filtersMine: String { say("filters.mine") }
    /// New filter
    public static var filtersNew: String { say("filters.new") }
    /// Now
    public static var filtersNow: String { say("filters.now") }
    /// In a project…
    public static var filtersProject: String { say("filters.project") }
    /// Waiting for my review
    public static var filtersReview: String { say("filters.review") }
    /// Reviewer
    public static var filtersReviewer: String { say("filters.reviewer") }
    /// Save this filter…
    public static var filtersSave: String { say("filters.save") }
    /// Filter saved
    public static var filtersSaved: String { say("filters.saved") }
    /// State
    public static var filtersState: String { say("filters.state") }
    /// Show in tabs
    public static var filtersTab: String { say("filters.tab") }
    /// All {count} tabs are taken. Free one in Settings, Tabs.
    public static func filtersTabFull(count: Int) -> String { say("filters.tabFull", count: count, [:]) }
    /// All {count} tabs are taken. Which one should make room?
    public static func filtersTabSwap(count: Int) -> String { say("filters.tabSwap", count: count, [:]) }
    /// Target branch
    public static var filtersTarget: String { say("filters.target") }
    /// Filters
    public static var filtersTitle: String { say("filters.title") }
    /// Where
    public static var filtersWhere: String { say("filters.where") }
    /// Words
    public static var filtersWords: String { say("filters.words") }
    /// The scanners found nothing
    public static var findingsNone: String { say("findings.none") }
    /// Security findings
    public static var findingsTitle: String { say("findings.title") }
    /// Delete the flag {name}?
    public static func flagDeleteAsk(name: String) -> String { say("flag.deleteAsk", ["name": name]) }
    /// Code that asks for it gets “off”.
    public static var flagDeleteText: String { say("flag.deleteText") }
    /// Everybody
    public static var flagEverybody: String { say("flag.everybody") }
    /// Chosen people
    public static var flagIds: String { say("flag.ids") }
    /// A list of users
    public static var flagList: String { say("flag.list") }
    /// Small letters, digits, _ and -. The code asks for it by this name.
    public static var flagNameHint: String { say("flag.nameHint") }
    /// New feature flag
    public static var flagNew: String { say("flag.new") }
    /// On
    public static var flagOn: String { say("flag.on") }
    /// {count} people
    public static func flagPeople(count: Int) -> String { say("flag.people", count: count, [:]) }
    /// {percent}% of people
    public static func flagPercent(percent: String) -> String { say("flag.percent", ["percent": percent]) }
    /// A part of people
    public static var flagSome: String { say("flag.some") }
    /// A part of signed-in people
    public static var flagSomeIds: String { say("flag.someIds") }
    /// Environments
    public static var flagWhere: String { say("flag.where") }
    /// * means all of them. Several are separated by commas.
    public static var flagWhereHint: String { say("flag.whereHint") }
    /// For
    public static var flagWho: String { say("flag.who") }
    /// Add a rule
    public static var flagWhoAdd: String { say("flag.whoAdd") }
    /// Remove the rule
    public static var flagWhoRemove: String { say("flag.whoRemove") }
    /// They turn a part of the app on without a new release.
    public static var flagsAbout: String { say("flags.about") }
    /// No feature flags yet
    public static var flagsEmpty: String { say("flags.empty") }
    /// Feature flags
    public static var flagsTitle: String { say("flags.title") }
    /// In iOS Settings, Focus, choose a mode and add the Ponpoko filter with an account. While the mode is on, that account is open and only its notifications come through; afterwards the previous one comes back.
    public static var focusAbout: String { say("focus.about") }
    /// Focus
    public static var focusTitle: String { say("focus.title") }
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
    /// Delete this freeze?
    public static var freezeDeleteAsk: String { say("freeze.deleteAsk") }
    /// Ends
    public static var freezeEnds: String { say("freeze.ends") }
    /// Deploys freeze from {time}
    public static func freezeFrom(time: String) -> String { say("freeze.from", ["time": time]) }
    /// New freeze
    public static var freezeNew: String { say("freeze.new") }
    /// Starts {time}
    public static func freezeNext(time: String) -> String { say("freeze.next", ["time": time]) }
    /// On until {time}
    public static func freezeNow(time: String) -> String { say("freeze.now", ["time": time]) }
    /// Starts
    public static var freezeStarts: String { say("freeze.starts") }
    /// Jobs that respect the freeze won’t run.
    public static var freezeText: String { say("freeze.text") }
    /// Deploys are frozen until {time}
    public static func freezeUntil(time: String) -> String { say("freeze.until", ["time": time]) }
    /// During a freeze GitLab sets $CI_DEPLOY_FREEZE, and jobs can skip themselves.
    public static var freezesAbout: String { say("freezes.about") }
    /// No freezes
    public static var freezesEmpty: String { say("freezes.empty") }
    /// Deploy freezes
    public static var freezesTitle: String { say("freezes.title") }
    /// Group created
    public static var groupMade: String { say("group.made") }
    /// New group
    public static var groupNew: String { say("group.new") }
    /// New subgroup
    public static var groupNewUnder: String { say("group.newUnder") }
    /// Subgroups
    public static var groupSubgroups: String { say("group.subgroups") }
    /// Inside {group}
    public static func groupUnder(group: String) -> String { say("group.under", ["group": group]) }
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
    /// Protect
    public static var guardAdd: String { say("guard.add") }
    /// Protected branches
    public static var guardBranches: String { say("guard.branches") }
    /// Only chosen people push to them and merge into them.
    public static var guardBranchesAbout: String { say("guard.branchesAbout") }
    /// No protected branches
    public static var guardBranchesEmpty: String { say("guard.branchesEmpty") }
    /// Force push allowed
    public static var guardForce: String { say("guard.force") }
    /// History can be rewritten.
    public static var guardForceText: String { say("guard.forceText") }
    /// From the group
    public static var guardInherited: String { say("guard.inherited") }
    /// Create: {who}
    public static func guardMakes(who: String) -> String { say("guard.makes", ["who": who]) }
    /// release/* means every name that starts so.
    public static var guardMask: String { say("guard.mask") }
    /// Merge: {who}
    public static func guardMerge(who: String) -> String { say("guard.merge", ["who": who]) }
    /// Protect a branch
    public static var guardNew: String { say("guard.new") }
    /// Protect tags
    public static var guardNewTag: String { say("guard.newTag") }
    /// Choose a branch
    public static var guardPick: String { say("guard.pick") }
    /// Push: {who}
    public static func guardPush(who: String) -> String { say("guard.push", ["who": who]) }
    /// Remove protection
    public static var guardRemove: String { say("guard.remove") }
    /// Remove the protection of {name}?
    public static func guardRemoveAsk(name: String) -> String { say("guard.removeAsk", ["name": name]) }
    /// Every developer will be able to change it.
    public static var guardRemoveText: String { say("guard.removeText") }
    /// Protected tags
    public static var guardTags: String { say("guard.tags") }
    /// Only chosen people make tags with these names.
    public static var guardTagsAbout: String { say("guard.tagsAbout") }
    /// No protected tags
    public static var guardTagsEmpty: String { say("guard.tagsEmpty") }
    /// Who creates
    public static var guardWhoMakes: String { say("guard.whoMakes") }
    /// Who merges
    public static var guardWhoMerges: String { say("guard.whoMerges") }
    /// Who pushes
    public static var guardWhoPushes: String { say("guard.whoPushes") }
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
    /// Answer
    public static var hookAnswer: String { say("hook.answer") }
    /// Branches
    public static var hookBranches: String { say("hook.branches") }
    /// What came back
    public static var hookCame: String { say("hook.came") }
    /// Check the certificate
    public static var hookChecks: String { say("hook.checks") }
    /// Without it anybody on the way can read what is sent.
    public static var hookChecksText: String { say("hook.checksText") }
    /// Delete webhook
    public static var hookDelete: String { say("hook.delete") }
    /// Delete this webhook?
    public static var hookDeleteAsk: String { say("hook.deleteAsk") }
    /// Recent deliveries
    public static var hookDeliveries: String { say("hook.deliveries") }
    /// Switched off after failures
    public static var hookDisabled: String { say("hook.disabled") }
    /// Reactions
    public static var hookEmoji: String { say("hook.emoji") }
    /// {count} events
    public static func hookEvents(count: Int) -> String { say("hook.events", count: count, [:]) }
    /// Failing
    public static var hookFailing: String { say("hook.failing") }
    /// Headers
    public static var hookHeaders: String { say("hook.headers") }
    /// Certificate isn't checked
    public static var hookInsecure: String { say("hook.insecure") }
    /// Jobs
    public static var hookJobs: String { say("hook.jobs") }
    /// Name
    public static var hookName: String { say("hook.name") }
    /// New webhook
    public static var hookNew: String { say("hook.new") }
    /// No answer
    public static var hookNoAnswer: String { say("hook.noAnswer") }
    /// Nothing sent yet
    public static var hookNoDeliveries: String { say("hook.noDeliveries") }
    /// Comments
    public static var hookNotes: String { say("hook.notes") }
    /// Pushes
    public static var hookPush: String { say("hook.push") }
    /// Send again
    public static var hookResend: String { say("hook.resend") }
    /// Sent again
    public static var hookResent: String { say("hook.resent") }
    /// {seconds} s
    public static func hookSeconds(seconds: String) -> String { say("hook.seconds", ["seconds": seconds]) }
    /// Secret token
    public static var hookSecret: String { say("hook.secret") }
    /// Confidential issues
    public static var hookSecretIssues: String { say("hook.secretIssues") }
    /// Confidential comments
    public static var hookSecretNotes: String { say("hook.secretNotes") }
    /// Set, type to replace
    public static var hookSecretSet: String { say("hook.secretSet") }
    /// Comes in the X-Gitlab-Token header, so the service knows it is your GitLab.
    public static var hookSecretText: String { say("hook.secretText") }
    /// What was sent
    public static var hookSent: String { say("hook.sent") }
    /// New tags
    public static var hookTag: String { say("hook.tag") }
    /// Tells about
    public static var hookTells: String { say("hook.tells") }
    /// Send a test
    public static var hookTest: String { say("hook.test") }
    /// Test sent
    public static var hookTested: String { say("hook.tested") }
    /// Webhook
    public static var hookTitle: String { say("hook.title") }
    /// Expiring tokens
    public static var hookTokens: String { say("hook.tokens") }
    /// Next try {time}
    public static func hookUntil(time: String) -> String { say("hook.until", ["time": time]) }
    /// Repository updates
    public static var hookUpdates: String { say("hook.updates") }
    /// Vulnerabilities
    public static var hookVulnerability: String { say("hook.vulnerability") }
    /// Sent
    public static var hookWhen: String { say("hook.when") }
    /// Works
    public static var hookWorks: String { say("hook.works") }
    /// GitLab tells other services what happens here.
    public static var hooksAbout: String { say("hooks.about") }
    /// No webhooks yet
    public static var hooksEmpty: String { say("hooks.empty") }
    /// Webhooks
    public static var hooksTitle: String { say("hooks.title") }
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
    /// Address
    public static var imageAddress: String { say("image.address") }
    /// Copy digest
    public static var imageCopyDigest: String { say("image.copyDigest") }
    /// Copy docker pull
    public static var imageCopyPull: String { say("image.copyPull") }
    /// Delete image
    public static var imageDelete: String { say("image.delete") }
    /// Delete this image with all its tags?
    public static var imageDeleteAsk: String { say("image.deleteAsk") }
    /// It takes the server a while.
    public static var imageDeleteText: String { say("image.deleteText") }
    /// Image is being deleted
    public static var imageDeleted: String { say("image.deleted") }
    /// Being deleted
    public static var imageGoing: String { say("image.going") }
    /// No tags
    public static var imageNoTags: String { say("image.noTags") }
    /// Delete the tag {name}?
    public static func imageTagDeleteAsk(name: String) -> String { say("image.tagDeleteAsk", ["name": name]) }
    /// {count} tags
    public static func imageTags(count: Int) -> String { say("image.tags", count: count, [:]) }
    /// No images yet
    public static var imagesEmpty: String { say("images.empty") }
    /// Images pushed to this registry appear here.
    public static var imagesEmptyText: String { say("images.emptyText") }
    /// Container images
    public static var imagesTitle: String { say("images.title") }
    /// Mark all as done
    public static var inboxAllDone: String { say("inbox.allDone") }
    /// Mark the whole inbox as done?
    public static var inboxAllDoneAsk: String { say("inbox.allDoneAsk") }
    /// The inbox is empty
    public static var inboxAllDoneDone: String { say("inbox.allDoneDone") }
    /// On every account shown here.
    public static var inboxAllDoneEverybody: String { say("inbox.allDoneEverybody") }
    /// Assigned
    public static var inboxAssigned: String { say("inbox.assigned") }
    /// Put back
    public static var inboxBack: String { say("inbox.back") }
    /// Back in the inbox
    public static var inboxBackDone: String { say("inbox.backDone") }
    /// Failures
    public static var inboxBuilds: String { say("inbox.builds") }
    /// Done
    public static var inboxDone: String { say("inbox.done") }
    /// All clear
    public static var inboxEmpty: String { say("inbox.empty") }
    /// Nothing done yet
    public static var inboxEmptyDone: String { say("inbox.emptyDone") }
    /// Nothing put off
    public static var inboxEmptyLater: String { say("inbox.emptyLater") }
    /// Swipe a to-do to put it off until later.
    public static var inboxEmptyLaterText: String { say("inbox.emptyLaterText") }
    /// Mentions, reviews and assignments will show up here.
    public static var inboxEmptyText: String { say("inbox.emptyText") }
    /// This evening
    public static var inboxEvening: String { say("inbox.evening") }
    /// All accounts
    public static var inboxEverybody: String { say("inbox.everybody") }
    /// In an hour
    public static var inboxInHour: String { say("inbox.inHour") }
    /// Later
    public static var inboxLater: String { say("inbox.later") }
    /// Mark as done
    public static var inboxMarkDone: String { say("inbox.markDone") }
    /// Mentions
    public static var inboxMentions: String { say("inbox.mentions") }
    /// On Monday
    public static var inboxMonday: String { say("inbox.monday") }
    /// Account {name}
    public static func inboxOf(name: String) -> String { say("inbox.of", ["name": name]) }
    /// Switches the account
    public static var inboxOther: String { say("inbox.other") }
    /// Another day…
    public static var inboxPickDay: String { say("inbox.pickDay") }
    /// Reviews
    public static var inboxReviews: String { say("inbox.reviews") }
    /// Done
    public static var inboxShowDone: String { say("inbox.showDone") }
    /// Later
    public static var inboxShowLater: String { say("inbox.showLater") }
    /// Waiting
    public static var inboxShowWaiting: String { say("inbox.showWaiting") }
    /// Later
    public static var inboxSnooze: String { say("inbox.snooze") }
    /// When should it come back?
    public static var inboxSnoozeAsk: String { say("inbox.snoozeAsk") }
    /// Put off
    public static var inboxSnoozed: String { say("inbox.snoozed") }
    /// Inbox
    public static var inboxTitle: String { say("inbox.title") }
    /// Tomorrow morning
    public static var inboxTomorrow: String { say("inbox.tomorrow") }
    /// until {when}
    public static func inboxUntil(when: String) -> String { say("inbox.until", ["when": when]) }
    /// Add what happened
    public static var incidentAdd: String { say("incident.add") }
    /// Critical
    public static var incidentCritical: String { say("incident.critical") }
    /// High
    public static var incidentHigh: String { say("incident.high") }
    /// Low
    public static var incidentLow: String { say("incident.low") }
    /// Medium
    public static var incidentMedium: String { say("incident.medium") }
    /// Severity
    public static var incidentSeverity: String { say("incident.severity") }
    /// Timeline
    public static var incidentStory: String { say("incident.story") }
    /// Not set
    public static var incidentUnknown: String { say("incident.unknown") }
    /// What happened
    public static var incidentWhat: String { say("incident.what") }
    /// When
    public static var incidentWhen: String { say("incident.when") }
    /// Issues closed
    public static var insightClosed: String { say("insight.closed") }
    /// Cycle time
    public static var insightCycle: String { say("insight.cycle") }
    /// Failed
    public static var insightFailed: String { say("insight.failed") }
    /// Languages
    public static var insightLanguages: String { say("insight.languages") }
    /// Lead time
    public static var insightLead: String { say("insight.lead") }
    /// {part} less than before
    public static func insightLess(part: String) -> String { say("insight.less", ["part": part]) }
    /// Merged
    public static var insightMerged: String { say("insight.merged") }
    /// Month
    public static var insightMonth: String { say("insight.month") }
    /// {part} more than before
    public static func insightMore(part: String) -> String { say("insight.more", ["part": part]) }
    /// Not passed
    public static var insightNotPassed: String { say("insight.notPassed") }
    /// Issues opened
    public static var insightOpened: String { say("insight.opened") }
    /// Passed
    public static var insightPassed: String { say("insight.passed") }
    /// passed of {count}
    public static func insightPassedOf(count: Int) -> String { say("insight.passedOf", count: count, [:]) }
    /// Contributors
    public static var insightPeople: String { say("insight.people") }
    /// By commits in the default branch, of all time.
    public static var insightPeopleText: String { say("insight.peopleText") }
    /// Others
    public static var insightRest: String { say("insight.rest") }
    /// Same as before
    public static var insightSame: String { say("insight.same") }
    /// Slowest jobs
    public static var insightSlow: String { say("insight.slow") }
    /// At worst
    public static var insightSlowest: String { say("insight.slowest") }
    /// Stopped
    public static var insightStopped: String { say("insight.stopped") }
    /// Usually takes
    public static var insightUsual: String { say("insight.usual") }
    /// Time to merge
    public static var insightWaiting: String { say("insight.waiting") }
    /// Week
    public static var insightWeek: String { say("insight.week") }
    /// Year
    public static var insightYear: String { say("insight.year") }
    /// Approve new accounts by hand
    public static var instanceApprove: String { say("instance.approve") }
    /// Artifacts size limit
    public static var instanceArtifacts: String { say("instance.artifacts") }
    /// Keep artifacts for
    public static var instanceArtifactsLife: String { say("instance.artifactsLife") }
    /// As in CI: 30 days, 2 weeks, 12 hours. 0 keeps them forever.
    public static var instanceArtifactsLifeText: String { say("instance.artifactsLifeText") }
    /// Attachment size limit
    public static var instanceAttachment: String { say("instance.attachment") }
    /// Email confirmation
    public static var instanceConfirm: String { say("instance.confirm") }
    /// Before signing in
    public static var instanceConfirmHard: String { say("instance.confirmHard") }
    /// Off
    public static var instanceConfirmOff: String { say("instance.confirmOff") }
    /// Within three days
    public static var instanceConfirmSoft: String { say("instance.confirmSoft") }
    /// Signing in
    public static var instanceDoor: String { say("instance.door") }
    /// External by default
    public static var instanceExternal: String { say("instance.external") }
    /// Two-factor grace period
    public static var instanceGrace: String { say("instance.grace") }
    /// Hours a person can go on without it. 0 asks for it at once.
    public static var instanceGraceText: String { say("instance.graceText") }
    /// Pictures of people by their email, from gravatar.com.
    public static var instanceGravatar: String { say("instance.gravatar") }
    /// Group visibility
    public static var instanceGroupReach: String { say("instance.groupReach") }
    /// Can create top-level groups
    public static var instanceGroups: String { say("instance.groups") }
    /// Keep after deletion
    public static var instanceKept: String { say("instance.kept") }
    /// Days a deleted project or group can still be restored.
    public static var instanceKeptText: String { say("instance.keptText") }
    /// In megabytes.
    public static var instanceMegabytes: String { say("instance.megabytes") }
    /// Admin Mode
    public static var instanceMode: String { say("instance.mode") }
    /// Administrators confirm their password before admin pages. A token then needs the admin_mode scope.
    public static var instanceModeText: String { say("instance.modeText") }
    /// New projects and groups
    public static var instanceNew: String { say("instance.new") }
    /// Sign in with a password
    public static var instancePassword: String { say("instance.password") }
    /// Turn it off only if everybody has another way in, SSO for example.
    public static var instancePasswordText: String { say("instance.passwordText") }
    /// New accounts
    public static var instancePeople: String { say("instance.people") }
    /// Send usage data to GitLab
    public static var instancePing: String { say("instance.ping") }
    /// Counts of projects, issues and features in use, without names.
    public static var instancePingText: String { say("instance.pingText") }
    /// Project visibility
    public static var instanceProjectReach: String { say("instance.projectReach") }
    /// Safety
    public static var instanceSafety: String { say("instance.safety") }
    /// Session length
    public static var instanceSession: String { say("instance.session") }
    /// In minutes. Works after GitLab is restarted.
    public static var instanceSessionText: String { say("instance.sessionText") }
    /// Open sign-up
    public static var instanceSignUp: String { say("instance.signUp") }
    /// Anybody who knows the address can create an account.
    public static var instanceSignUpText: String { say("instance.signUpText") }
    /// Check for updates
    public static var instanceVersion: String { say("instance.version") }
    /// QR code with the invitation
    public static var inviteCode: String { say("invite.code") }
    /// Share the link
    public static var inviteShare: String { say("invite.share") }
    /// Point the iPhone’s camera at it. The app must be installed already.
    public static var inviteText: String { say("invite.text") }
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
    /// Iteration
    public static var issueIteration: String { say("issue.iteration") }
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
    /// Status
    public static var issueStatus: String { say("issue.status") }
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
    /// With an iteration
    public static var iterationAny: String { say("iteration.any") }
    /// Going on
    public static var iterationCurrent: String { say("iteration.current") }
    /// The current one
    public static var iterationCurrentFilter: String { say("iteration.currentFilter") }
    /// No iteration
    public static var iterationNone: String { say("iteration.none") }
    /// Now and next
    public static var iterationNow: String { say("iteration.now") }
    /// starts in {count} days
    public static func iterationStarts(count: Int) -> String { say("iteration.starts", count: count, [:]) }
    /// Upcoming
    public static var iterationUpcoming: String { say("iteration.upcoming") }
    /// No iterations here
    public static var iterationsEmpty: String { say("iterations.empty") }
    /// Title or cadence
    public static var iterationsSearch: String { say("iterations.search") }
    /// Iterations
    public static var iterationsTitle: String { say("iterations.title") }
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
    /// Errors
    public static var jobTroubles: String { say("job.troubles") }
    /// Allow pushes
    public static var keyCanPush: String { say("key.canPush") }
    /// Otherwise it only reads.
    public static var keyCanPushText: String { say("key.canPushText") }
    /// Delete the key “{name}”?
    public static func keyDeleteAsk(name: String) -> String { say("key.deleteAsk", ["name": name]) }
    /// New deploy key
    public static var keyNew: String { say("key.new") }
    /// Can push
    public static var keyPushes: String { say("key.pushes") }
    /// Read only
    public static var keyReads: String { say("key.reads") }
    /// Public key
    public static var keyWord: String { say("key.word") }
    /// From the .pub file.
    public static var keyWordHint: String { say("key.wordHint") }
    /// SSH keys of machines that read or write the code.
    public static var keysAbout: String { say("keys.about") }
    /// No deploy keys yet
    public static var keysEmpty: String { say("keys.empty") }
    /// Deploy keys
    public static var keysTitle: String { say("keys.title") }
    /// Translated by {names}
    public static func languageBy(names: String) -> String { say("language.by", ["names": names]) }
    /// This link no longer works. Make a new one on the site.
    public static var languageGone: String { say("language.gone") }
    /// Help translate
    public static var languageHelp: String { say("language.help") }
    /// Stop looking
    public static var languageLeave: String { say("language.leave") }
    /// This is a translation in progress
    public static var languageLooking: String { say("language.looking") }
    /// {language}, with everything suggested so far. It goes away when you leave it or close the app.
    public static func languageLookingText(language: String) -> String { say("language.lookingText", ["language": language]) }
    /// No other languages yet. Yours may be the first.
    public static var languageNone: String { say("language.none") }
    /// Made by people
    public static var languagePeople: String { say("language.people") }
    /// Translated at translate.cyka.cloud by those who use the app. What isn’t translated yet is shown in English. A chosen language is brought from there and looked for once a day.
    public static var languagePeopleText: String { say("language.peopleText") }
    /// Choose in Settings
    public static var languageSettings: String { say("language.settings") }
    /// {percent} translated
    public static func languageShare(percent: String) -> String { say("language.share", ["percent": percent]) }
    /// The translation site doesn’t answer
    public static var languageSilent: String { say("language.silent") }
    /// As in the system
    public static var languageSystem: String { say("language.system") }
    /// This language isn’t signed by the translation site, so it wasn’t taken.
    public static var languageUnsigned: String { say("language.unsigned") }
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
    /// Bars on every page
    public static var lookBars: String { say("look.bars") }
    /// Bottom bar
    public static var lookFooter: String { say("look.footer") }
    /// Background colour
    public static var lookGround: String { say("look.ground") }
    /// Top bar
    public static var lookHeader: String { say("look.header") }
    /// Hints
    public static var lookHints: String { say("look.hints") }
    /// Text colour
    public static var lookInk: String { say("look.ink") }
    /// Show in emails
    public static var lookLetters: String { say("look.letters") }
    /// Markdown works here.
    public static var lookMarkdown: String { say("look.markdown") }
    /// New project
    public static var lookNewProject: String { say("look.newProject") }
    /// Profile picture
    public static var lookPicture: String { say("look.picture") }
    /// Sign-in page
    public static var lookSignIn: String { say("look.signIn") }
    /// Open the commit
    public static var machineCommit: String { say("machine.commit") }
    /// Newer version
    public static var machineNewer: String { say("machine.newer") }
    /// Older version
    public static var machineOlder: String { say("machine.older") }
    /// This is its only version
    public static var machineOnly: String { say("machine.only") }
    /// Open this version
    public static var machineOpen: String { say("machine.open") }
    /// Play from the beginning
    public static var machinePlay: String { say("machine.play") }
    /// Bring this version back
    public static var machineRestore: String { say("machine.restore") }
    /// It is among your changes now
    public static var machineRestored: String { say("machine.restored") }
    /// Stop
    public static var machineStop: String { say("machine.stop") }
    /// Time machine
    public static var machineTitle: String { say("machine.title") }
    /// Access
    public static var manageAccess: String { say("manage.access") }
    /// Pipelines
    public static var manageCi: String { say("manage.ci") }
    /// Features
    public static var manageFeatures: String { say("manage.features") }
    /// General
    public static var manageGeneral: String { say("manage.general") }
    /// Merge requests
    public static var manageMerging: String { say("manage.merging") }
    /// CI/CD
    public static var manageRuns: String { say("manage.runs") }
    /// Settings
    public static var manageTitle: String { say("manage.title") }
    /// Tools
    public static var manageTools: String { say("manage.tools") }
    /// Try these again
    public static var manyAgain: String { say("many.again") }
    /// Select all
    public static var manyAll: String { say("many.all") }
    /// Already so
    public static var manyAlready: String { say("many.already") }
    /// Change {count}
    public static func manyApply(count: Int) -> String { say("many.apply", count: count, [:]) }
    /// Assign to
    public static var manyAssign: String { say("many.assign") }
    /// Close
    public static var manyClose: String { say("many.close") }
    /// {count} selected
    public static func manyCount(count: Int) -> String { say("many.count", count: count, [:]) }
    /// {count} changed
    public static func manyDone(count: Int) -> String { say("many.done", count: count, [:]) }
    /// {count} didn't go through
    public static func manyFailed(count: Int) -> String { say("many.failed", count: count, [:]) }
    /// {done} of {total}
    public static func manyGoing(done: String, total: String) -> String { say("many.going", ["done": done, "total": total]) }
    /// {count} more are no longer on the server.
    public static func manyGone(count: Int) -> String { say("many.gone", count: count, [:]) }
    /// Merged, can't be changed
    public static var manyMerged: String { say("many.merged") }
    /// Deselect all
    public static var manyNone: String { say("many.none") }
    /// Nothing to change
    public static var manyNothing: String { say("many.nothing") }
    /// Everything selected is already so.
    public static var manyNothingText: String { say("many.nothingText") }
    /// Change issues and merge requests
    public static var manyOthers: String { say("many.others") }
    /// Select
    public static var manySelect: String { say("many.select") }
    /// Only what every selected project has is offered.
    public static var manyShared: String { say("many.shared") }
    /// On {count} of {total}
    public static func manySome(count: Int, total: String) -> String { say("many.some", count: count, ["total": total]) }
    /// Close or reopen
    public static var manyState: String { say("many.state") }
    /// {count} stay as they are
    public static func manyStay(count: Int) -> String { say("many.stay", count: count, [:]) }
    /// Stop
    public static var manyStop: String { say("many.stop") }
    /// {count} not sent
    public static func manyStopped(count: Int) -> String { say("many.stopped", count: count, [:]) }
    /// Select items
    public static var manyTitle: String { say("many.title") }
    /// {count} will change
    public static func manyWill(count: Int) -> String { say("many.will", count: count, [:]) }
    /// Add a person
    public static var memberAdd: String { say("member.add") }
    /// Email
    public static var memberEmail: String { say("member.email") }
    /// Name, username or email
    public static var memberFind: String { say("member.find") }
    /// from {group}
    public static func memberFrom(group: String) -> String { say("member.from", ["group": group]) }
    /// Invite by email
    public static var memberInvite: String { say("member.invite") }
    /// Invite
    public static var memberInviteSend: String { say("member.inviteSend") }
    /// Works for people without an account here too.
    public static var memberInviteText: String { say("member.inviteText") }
    /// Leave
    public static var memberLeave: String { say("member.leave") }
    /// Leave? You lose your access.
    public static var memberLeaveAsk: String { say("member.leaveAsk") }
    /// Leave group
    public static var memberLeaveGroup: String { say("member.leaveGroup") }
    /// Leave project
    public static var memberLeaveProject: String { say("member.leaveProject") }
    /// You have left
    public static var memberLeft: String { say("member.left") }
    /// Let in
    public static var memberLetIn: String { say("member.letIn") }
    /// Role
    public static var memberRank: String { say("member.rank") }
    /// Highest role
    public static var memberRankMost: String { say("member.rankMost") }
    /// Developers push code, maintainers also change settings.
    public static var memberRankText: String { say("member.rankText") }
    /// Refuse
    public static var memberRefuse: String { say("member.refuse") }
    /// Remove
    public static var memberRemove: String { say("member.remove") }
    /// Remove {name}?
    public static func memberRemoveAsk(name: String) -> String { say("member.removeAsk", ["name": name]) }
    /// Add a group
    public static var memberShare: String { say("member.share") }
    /// Everybody in the group gets access.
    public static var memberShareText: String { say("member.shareText") }
    /// Withdraw invitation
    public static var memberUninvite: String { say("member.uninvite") }
    /// Withdraw the invitation of {name}?
    public static func memberUninviteAsk(name: String) -> String { say("member.uninviteAsk", ["name": name]) }
    /// Remove group
    public static var memberUnshare: String { say("member.unshare") }
    /// Remove the group {name}?
    public static func memberUnshareAsk(name: String) -> String { say("member.unshareAsk", ["name": name]) }
    /// Until
    public static var memberUntil: String { say("member.until") }
    /// Who
    public static var memberWho: String { say("member.who") }
    /// Asking for access
    public static var membersAsk: String { say("members.ask") }
    /// Nobody here
    public static var membersEmpty: String { say("members.empty") }
    /// Groups
    public static var membersGroups: String { say("members.groups") }
    /// Invited
    public static var membersInvited: String { say("members.invited") }
    /// Name or username
    public static var membersSearch: String { say("members.search") }
    /// Members
    public static var membersTitle: String { say("members.title") }
    /// Back
    public static var menuBack: String { say("menu.back") }
    /// Commands
    public static var menuCommands: String { say("menu.commands") }
    /// Commit Changes
    public static var menuCommit: String { say("menu.commit") }
    /// Dark Appearance
    public static var menuDark: String { say("menu.dark") }
    /// Go
    public static var menuGo: String { say("menu.go") }
    /// Ponpoko on GitHub
    public static var menuHelp: String { say("menu.help") }
    /// Light Appearance
    public static var menuLight: String { say("menu.light") }
    /// Nothing found
    public static var menuNothing: String { say("menu.nothing") }
    /// Page
    public static var menuPage: String { say("menu.page") }
    /// Open in New Window
    public static var menuPageWindow: String { say("menu.page.window") }
    /// Quick Open…
    public static var menuPalette: String { say("menu.palette") }
    /// Pages, projects, commands
    public static var menuPrompt: String { say("menu.prompt") }
    /// Recently Opened
    public static var menuRecent: String { say("menu.recent") }
    /// Refresh
    public static var menuRefresh: String { say("menu.refresh") }
    /// Search GitLab
    public static var menuSearch: String { say("menu.search") }
    /// Settings: {page}
    public static func menuSettingsPage(page: String) -> String { say("menu.settings.page", ["page": page]) }
    /// Switch to {name}
    public static func menuSwitch(name: String) -> String { say("menu.switch", ["name": name]) }
    /// Automatic Appearance
    public static var menuSystem: String { say("menu.system") }
    /// New Window
    public static var menuWindow: String { say("menu.window") }
    /// Before merging
    public static var mergingBefore: String { say("merging.before") }
    /// Delete the source branch
    public static var mergingBranch: String { say("merging.branch") }
    /// Ticked beforehand in every new merge request.
    public static var mergingBranchText: String { say("merging.branchText") }
    /// Fast-forward only
    public static var mergingFast: String { say("merging.fast") }
    /// Close mentioned issues
    public static var mergingIssues: String { say("merging.issues") }
    /// “Closes #12” in a merge request closes the issue once merged.
    public static var mergingIssuesText: String { say("merging.issuesText") }
    /// Link after a push
    public static var mergingLink: String { say("merging.link") }
    /// Git prints an address for a new merge request.
    public static var mergingLinkText: String { say("merging.linkText") }
    /// Merge commit
    public static var mergingMerge: String { say("merging.merge") }
    /// Merge commit
    public static var mergingMergeText: String { say("merging.mergeText") }
    /// Merge with
    public static var mergingMethod: String { say("merging.method") }
    /// Resolve outdated threads
    public static var mergingOutdated: String { say("merging.outdated") }
    /// When a push changes the lines they are about.
    public static var mergingOutdatedText: String { say("merging.outdatedText") }
    /// Pipeline must pass
    public static var mergingPipeline: String { say("merging.pipeline") }
    /// Merge commit, linear history
    public static var mergingRebase: String { say("merging.rebase") }
    /// Merged results pipelines
    public static var mergingResults: String { say("merging.results") }
    /// A skipped pipeline counts as passed
    public static var mergingSkipped: String { say("merging.skipped") }
    /// Squash commits
    public static var mergingSquash: String { say("merging.squash") }
    /// Squash commit
    public static var mergingSquashText: String { say("merging.squashText") }
    /// Suggestions
    public static var mergingSuggestionText: String { say("merging.suggestionText") }
    /// Commit messages
    public static var mergingTemplates: String { say("merging.templates") }
    /// Words with % are filled in by GitLab.
    public static var mergingTemplatesHint: String { say("merging.templatesHint") }
    /// All threads must be resolved
    public static var mergingThreads: String { say("merging.threads") }
    /// Merge trains
    public static var mergingTrains: String { say("merging.trains") }
    /// Failed
    public static var migrationFailed: String { say("migration.failed") }
    /// Pause
    public static var migrationPause: String { say("migration.pause") }
    /// Paused
    public static var migrationPaused: String { say("migration.paused") }
    /// Resume
    public static var migrationResume: String { say("migration.resume") }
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
    /// Delete the mirror at {place}?
    public static func mirrorDeleteAsk(place: String) -> String { say("mirror.deleteAsk", ["place": place]) }
    /// The repository there stays as it is.
    public static var mirrorDeleteText: String { say("mirror.deleteText") }
    /// Failed
    public static var mirrorFailed: String { say("mirror.failed") }
    /// Pulled from {place}
    public static func mirrorFrom(place: String) -> String { say("mirror.from", ["place": place]) }
    /// Updating
    public static var mirrorGoing: String { say("mirror.going") }
    /// Keep diverged branches
    public static var mirrorKeeps: String { say("mirror.keeps") }
    /// If a branch there has commits of its own, it isn’t overwritten.
    public static var mirrorKeepsText: String { say("mirror.keepsText") }
    /// Not updated yet
    public static var mirrorNever: String { say("mirror.never") }
    /// New mirror
    public static var mirrorNew: String { say("mirror.new") }
    /// Update now
    public static var mirrorNow: String { say("mirror.now") }
    /// Off
    public static var mirrorOff: String { say("mirror.off") }
    /// Keep updated
    public static var mirrorOn: String { say("mirror.on") }
    /// Only protected branches
    public static var mirrorOnlyProtected: String { say("mirror.onlyProtected") }
    /// Other branches stay here.
    public static var mirrorOnlyText: String { say("mirror.onlyText") }
    /// Password or token
    public static var mirrorSecret: String { say("mirror.secret") }
    /// GitLab keeps the password and never shows it again.
    public static var mirrorSecretText: String { say("mirror.secretText") }
    /// Update started
    public static var mirrorStarted: String { say("mirror.started") }
    /// Updated {time}
    public static func mirrorUpdated(time: String) -> String { say("mirror.updated", ["time": time]) }
    /// Username
    public static var mirrorUser: String { say("mirror.user") }
    /// After every change GitLab pushes the repository to these addresses.
    public static var mirrorsAbout: String { say("mirrors.about") }
    /// No mirrors
    public static var mirrorsEmpty: String { say("mirrors.empty") }
    /// Mirrors
    public static var mirrorsTitle: String { say("mirrors.title") }
    /// Busy
    public static var moodBusy: String { say("mood.busy") }
    /// Others see that you may be slow to answer, and are told so when they pick you as a reviewer.
    public static var moodBusyAbout: String { say("mood.busyAbout") }
    /// Clear after
    public static var moodClear: String { say("mood.clear") }
    /// {count} days
    public static func moodDays(count: Int) -> String { say("mood.days", count: count, [:]) }
    /// 30 minutes
    public static var moodHalfHour: String { say("mood.halfHour") }
    /// {count} hours
    public static func moodHours(count: Int) -> String { say("mood.hours", count: count, [:]) }
    /// As set: {time}
    public static func moodKeep(time: String) -> String { say("mood.keep", ["time": time]) }
    /// What's your status?
    public static var moodMessage: String { say("mood.message") }
    /// Don't clear
    public static var moodNever: String { say("mood.never") }
    /// Clear status
    public static var moodRemove: String { say("mood.remove") }
    /// Set a status
    public static var moodSet: String { say("mood.set") }
    /// Status
    public static var moodTitle: String { say("mood.title") }
    /// Until {time}
    public static func moodUntil(time: String) -> String { say("mood.until", ["time": time]) }
    /// Activity
    public static var mrActivity: String { say("mr.activity") }
    /// Add to review
    public static var mrAddToReview: String { say("mr.addToReview") }
    /// All changes
    public static var mrAllChanges: String { say("mr.allChanges") }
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
    /// It will join the review once you're online
    public static var mrDraftLater: String { say("mr.draftLater") }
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
    /// The line will be removed.
    public static var mrFixGone: String { say("mr.fixGone") }
    /// Commit it later with other changes
    public static var mrFixKeep: String { say("mr.fixKeep") }
    /// Kept with your changes
    public static var mrFixKept: String { say("mr.fixKept") }
    /// Edit line
    public static var mrFixLine: String { say("mr.fixLine") }
    /// Update {file}
    public static func mrFixMessage(file: String) -> String { say("mr.fixMessage", ["file": file]) }
    /// This line is different in the branch by now. Refresh the changes and try again.
    public static var mrFixMoved: String { say("mr.fixMoved") }
    /// A new line inside makes two of one. Leave it empty to remove the line.
    public static var mrFixText: String { say("mr.fixText") }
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
    /// The review will go out once you're online
    public static var mrReviewLater: String { say("mr.reviewLater") }
    /// Review sent
    public static var mrReviewSent: String { say("mr.reviewSent") }
    /// Reviewers
    public static var mrReviewers: String { say("mr.reviewers") }
    /// {seen} of {all} viewed
    public static func mrSeen(all: String, seen: String) -> String { say("mr.seen", ["all": all, "seen": seen]) }
    /// Show events
    public static var mrShowQuiet: String { say("mr.showQuiet") }
    /// Since my review
    public static var mrSince: String { say("mr.since") }
    /// Only the target branch was merged in since then.
    public static var mrSinceNone: String { say("mr.sinceNone") }
    /// What was pushed after your last word here, {time}.
    public static func mrSinceText(time: String) -> String { say("mr.sinceText", ["time": time]) }
    /// Squash commits into one
    public static var mrSquash: String { say("mr.squash") }
    /// External checks haven't passed.
    public static var mrStatusChecks: String { say("mr.statusChecks") }
    /// Use a template
    public static var mrTemplate: String { say("mr.template") }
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
    /// Pipeline on {branch} failed
    public static func newsMainBad(branch: String) -> String { say("news.mainBad", ["branch": branch]) }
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
    /// Failures on the default branch
    public static var noticesMain: String { say("notices.main") }
    /// GitLab makes no to-do of a pipeline that fails on the default branch. Ponpoko looks at your 20 most active projects itself.
    public static var noticesMainAbout: String { say("notices.mainAbout") }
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
    /// Pushes from the server
    public static var noticesPushes: String { say("notices.pushes") }
    /// This GitLab has taken your device for its own pushes. Only two numbers go through Apple: the text is asked of the server on the device. Whether they are sent is up to its administrator, so the app keeps looking by itself too.
    public static var noticesPushesAbout: String { say("notices.pushesAbout") }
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
    /// Files, open issues and merge requests
    public static var offlineHint: String { say("offline.hint") }
    /// This project hasn’t been taken offline.
    public static var offlineMissing: String { say("offline.missing") }
    /// A project can be taken offline from its menu.
    public static var offlineNone: String { say("offline.none") }
    /// Remove the offline copy
    public static var offlineRemove: String { say("offline.remove") }
    /// Update the offline copy
    public static var offlineRenew: String { say("offline.renew") }
    /// Show the offline copy
    public static var offlineShow: String { say("offline.show") }
    /// You are offline. This is the copy downloaded {time}.
    public static func offlineShown(time: String) -> String { say("offline.shown", ["time": time]) }
    /// {done} of {all}
    public static func offlineStep(all: String, done: String) -> String { say("offline.step", ["all": all, "done": done]) }
    /// Take offline
    public static var offlineTake: String { say("offline.take") }
    /// Ready to read offline
    public static var offlineTaken: String { say("offline.taken") }
    /// Offline copies
    public static var offlineTitle: String { say("offline.title") }
    /// A copy holds the files of one branch and what is open: up to {issues} issues and {reviews} merge requests changed last, with everything said in them and the changes.
    public static func offlineWhat(issues: String, reviews: String) -> String { say("offline.what", ["issues": issues, "reviews": reviews]) }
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
    /// In the Files app
    public static var outsideFiles: String { say("outside.files") }
    /// Repositories appear as folders under Browse, read only. A file is downloaded when you open it. The first time, Files asks whether to turn Ponpoko on.
    public static var outsideFilesAbout: String { say("outside.filesAbout") }
    /// To add a project, open its menu and choose “Show in Files”.
    public static var outsideFilesNone: String { say("outside.filesNone") }
    /// Open Files
    public static var outsideFilesOpen: String { say("outside.filesOpen") }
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
    /// Add
    public static var ownAdd: String { say("own.add") }
    /// GPG keys
    public static var ownGpg: String { say("own.gpg") }
    /// GitLab checks the signatures of your commits with them and marks those as verified.
    public static var ownGpgAbout: String { say("own.gpgAbout") }
    /// Commits signed with it stay verified. GitLab only stops checking new ones by it.
    public static var ownGpgDeleteText: String { say("own.gpgDeleteText") }
    /// No GPG keys yet
    public static var ownGpgEmpty: String { say("own.gpgEmpty") }
    /// What gpg --armor --export prints for your key, from BEGIN to END
    public static var ownGpgHint: String { say("own.gpgHint") }
    /// New GPG key
    public static var ownGpgNew: String { say("own.gpgNew") }
    /// Public key
    public static var ownKey: String { say("own.key") }
    /// Expired
    public static var ownKeyDead: String { say("own.keyDead") }
    /// Delete the key “{name}”?
    public static func ownKeyDelete(name: String) -> String { say("own.keyDelete", ["name": name]) }
    /// Whoever uses it loses access at once. Commits signed with it are no longer verified.
    public static var ownKeyDeleteText: String { say("own.keyDeleteText") }
    /// The one line from a file that ends in .pub, for example ~/.ssh/id_ed25519.pub
    public static var ownKeyHint: String { say("own.keyHint") }
    /// New SSH key
    public static var ownKeyNew: String { say("own.keyNew") }
    /// This is a private key. Never send it anywhere: Ponpoko won't.
    public static var ownKeyPrivate: String { say("own.keyPrivate") }
    /// This doesn't look like a public key
    public static var ownKeyWrong: String { say("own.keyWrong") }
    /// With an SSH key you push and pull without a password, and sign commits. Only the public half is ever sent.
    public static var ownKeysAbout: String { say("own.keysAbout") }
    /// No SSH keys yet
    public static var ownKeysEmpty: String { say("own.keysEmpty") }
    /// Commits with any of these addresses count as yours. A new one works once you open the link GitLab sends there.
    public static var ownMailAbout: String { say("own.mailAbout") }
    /// In commits
    public static var ownMailCommit: String { say("own.mailCommit") }
    /// Delete {name}?
    public static func ownMailDelete(name: String) -> String { say("own.mailDelete", ["name": name]) }
    /// Commits with this address will no longer count as yours.
    public static var ownMailDeleteText: String { say("own.mailDeleteText") }
    /// Email
    public static var ownMailField: String { say("own.mailField") }
    /// Main
    public static var ownMailMain: String { say("own.mailMain") }
    /// New address
    public static var ownMailNew: String { say("own.mailNew") }
    /// In the profile
    public static var ownMailPublic: String { say("own.mailPublic") }
    /// GitLab has sent a letter there
    public static var ownMailSent: String { say("own.mailSent") }
    /// Waits for confirmation
    public static var ownMailWaits: String { say("own.mailWaits") }
    /// On this GitLab
    public static var ownTitle: String { say("own.title") }
    /// Used for
    public static var ownUse: String { say("own.use") }
    /// Access only
    public static var ownUseAuth: String { say("own.useAuth") }
    /// Access and signing
    public static var ownUseBoth: String { say("own.useBoth") }
    /// Signing only
    public static var ownUseSigning: String { say("own.useSigning") }
    /// Read from CODEOWNERS on {branch}. Whether GitLab waits for these approvals depends on its plan and the branch rules.
    public static func ownersAbout(branch: String) -> String { say("owners.about", ["branch": branch]) }
    /// All approved
    public static var ownersDone: String { say("owners.done") }
    /// {count} files
    public static func ownersFiles(count: Int) -> String { say("owners.files", count: count, [:]) }
    /// {count} approvals missing
    public static func ownersLeft(count: Int) -> String { say("owners.left", count: count, [:]) }
    /// {done} of {all}
    public static func ownersNeed(all: String, done: String) -> String { say("owners.need", ["all": all, "done": done]) }
    /// Nobody owns these files
    public static var ownersNone: String { say("owners.none") }
    /// Optional
    public static var ownersOptional: String { say("owners.optional") }
    /// Anyone who is {name}
    public static func ownersRole(name: String) -> String { say("owners.role", ["name": name]) }
    /// Everything else
    public static var ownersSection: String { say("owners.section") }
    /// Code owners
    public static var ownersTitle: String { say("owners.title") }
    /// Day
    public static var paceDate: String { say("pace.date") }
    /// Every day
    public static var paceDay: String { say("pace.day") }
    /// Every hour
    public static var paceHour: String { say("pace.hour") }
    /// At {minute}
    public static func paceMinute(minute: String) -> String { say("pace.minute", ["minute": minute]) }
    /// Every month
    public static var paceMonth: String { say("pace.month") }
    /// Custom
    public static var paceOwn: String { say("pace.own") }
    /// Minute, hour, day, month, weekday.
    public static var paceOwnText: String { say("pace.ownText") }
    /// Shorter months are skipped.
    public static var paceShortMonth: String { say("pace.shortMonth") }
    /// Time
    public static var paceTime: String { say("pace.time") }
    /// Every week
    public static var paceWeek: String { say("pace.week") }
    /// Every year
    public static var paceYear: String { say("pace.year") }
    /// Broken
    public static var packageBroken: String { say("package.broken") }
    /// Delete this version
    public static var packageDelete: String { say("package.delete") }
    /// Delete this version of the package?
    public static var packageDeleteAsk: String { say("package.deleteAsk") }
    /// Whoever builds with it won't get it any more.
    public static var packageDeleteText: String { say("package.deleteText") }
    /// Package deleted
    public static var packageDeleted: String { say("package.deleted") }
    /// Deprecated
    public static var packageDeprecated: String { say("package.deprecated") }
    /// Delete {name}?
    public static func packageFileDeleteAsk(name: String) -> String { say("package.fileDeleteAsk", ["name": name]) }
    /// Files
    public static var packageFiles: String { say("package.files") }
    /// Generic
    public static var packageGeneric: String { say("package.generic") }
    /// No files
    public static var packageNoFiles: String { say("package.noFiles") }
    /// Copy SHA-256
    public static var packageSum: String { say("package.sum") }
    /// Last downloaded
    public static var packageTaken: String { say("package.taken") }
    /// Type
    public static var packageType: String { say("package.type") }
    /// Version
    public static var packageVersion: String { say("package.version") }
    /// No packages yet
    public static var packagesEmpty: String { say("packages.empty") }
    /// npm, Maven, PyPI and others published here appear in this list.
    public static var packagesEmptyText: String { say("packages.emptyText") }
    /// Name of a package
    public static var packagesSearch: String { say("packages.search") }
    /// Packages
    public static var packagesTitle: String { say("packages.title") }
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
    /// After
    public static var pictureAfter: String { say("picture.after") }
    /// Before
    public static var pictureBefore: String { say("picture.before") }
    /// Side by side
    public static var pictureBeside: String { say("picture.beside") }
    /// Swipe
    public static var pictureCurtain: String { say("picture.curtain") }
    /// Overlay
    public static var pictureThrough: String { say("picture.through") }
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
    /// Approve: {who}
    public static func placeAgrees(who: String) -> String { say("place.agrees", ["who": who]) }
    /// {count} from {who}
    public static func placeApprovals(count: Int, who: String) -> String { say("place.approvals", count: count, ["who": who]) }
    /// Deploy: {who}
    public static func placeDeploys(who: String) -> String { say("place.deploys", ["who": who]) }
    /// Approvals required
    public static var placeNeeds: String { say("place.needs") }
    /// With approvals a deployment waits until enough people agree.
    public static var placeNeedsText: String { say("place.needsText") }
    /// Protect environment
    public static var placeNew: String { say("place.new") }
    /// Choose an environment
    public static var placePick: String { say("place.pick") }
    /// Everyone who can push will be able to deploy there.
    public static var placeRemoveText: String { say("place.removeText") }
    /// Protected
    public static var placeTitle: String { say("place.title") }
    /// Who approves
    public static var placeWhoAgrees: String { say("place.whoAgrees") }
    /// Who can deploy
    public static var placeWhoDeploys: String { say("place.whoDeploys") }
    /// Only the chosen people can deploy to a protected environment.
    public static var placesAbout: String { say("places.about") }
    /// No protected environments
    public static var placesEmpty: String { say("places.empty") }
    /// Protected environments
    public static var placesTitle: String { say("places.title") }
    /// Apple’s model works right on this device. Nothing you or your projects write is sent anywhere. It is small and can be wrong.
    public static var pocketAbout: String { say("pocket.about") }
    /// Try again
    public static var pocketAgain: String { say("pocket.again") }
    /// Suggests a commit message
    public static var pocketDoesCommits: String { say("pocket.doesCommits") }
    /// Explains why a job failed
    public static var pocketDoesJobs: String { say("pocket.doesJobs") }
    /// Drafts a merge request’s description
    public static var pocketDoesMerges: String { say("pocket.doesMerges") }
    /// Sums up issues and merge requests
    public static var pocketDoesTalks: String { say("pocket.doesTalks") }
    /// Explain
    public static var pocketExplain: String { say("pocket.explain") }
    /// It didn’t work out
    public static var pocketFailed: String { say("pocket.failed") }
    /// The model couldn’t read this. Try once more.
    public static var pocketFailedText: String { say("pocket.failedText") }
    /// Help with reading and writing
    public static var pocketHelps: String { say("pocket.helps") }
    /// Turn on Apple Intelligence in the system’s Settings, or wait until its model is downloaded.
    public static var pocketLater: String { say("pocket.later") }
    /// Written on this device by Apple’s model. It can be wrong.
    public static var pocketNote: String { say("pocket.note") }
    /// In short
    public static var pocketShort: String { say("pocket.short") }
    /// Suggest
    public static var pocketSuggest: String { say("pocket.suggest") }
    /// Sum up
    public static var pocketSum: String { say("pocket.sum") }
    /// On-device AI
    public static var pocketTitle: String { say("pocket.title") }
    /// Translate
    public static var pocketTranslate: String { say("pocket.translate") }
    /// Why it failed
    public static var pocketWhy: String { say("pocket.why") }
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
    /// Fork
    public static var projectFork: String { say("project.fork") }
    /// All branches
    public static var projectForkAll: String { say("project.forkAll") }
    /// Fork of {project}
    public static func projectForkOf(project: String) -> String { say("project.forkOf", ["project": project]) }
    /// Only {branch} is copied.
    public static func projectForkOne(branch: String) -> String { say("project.forkOne", ["branch": branch]) }
    /// Fork created
    public static var projectForked: String { say("project.forked") }
    /// Forks
    public static var projectForks: String { say("project.forks") }
    /// Internal
    public static var projectInternal: String { say("project.internal") }
    /// Project created
    public static var projectMade: String { say("project.made") }
    /// New project
    public static var projectNew: String { say("project.new") }
    /// In the address
    public static var projectPath: String { say("project.path") }
    /// Private
    public static var projectPrivate: String { say("project.private") }
    /// Public
    public static var projectPublic: String { say("project.public") }
    /// Start with a README
    public static var projectReadme: String { say("project.readme") }
    /// Without it the repository is empty until the first push.
    public static var projectReadmeText: String { say("project.readmeText") }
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
    /// Where
    public static var projectWhere: String { say("project.where") }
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
    /// Audio
    public static var proseAudio: String { say("prose.audio") }
    /// iPhone can't play this format.
    public static var proseClipBroken: String { say("prose.clipBroken") }
    /// Open in another app
    public static var proseClipShare: String { say("prose.clipShare") }
    /// Contents
    public static var proseContents: String { say("prose.contents") }
    /// Diagram
    public static var proseDiagram: String { say("prose.diagram") }
    /// Mermaid can't read this.
    public static var proseDiagramBroken: String { say("prose.diagramBroken") }
    /// This GitLab doesn't draw diagrams for apps, so here is its text.
    public static var proseDiagramClosed: String { say("prose.diagramClosed") }
    /// Copy the diagram's text
    public static var proseDiagramCopy: String { say("prose.diagramCopy") }
    /// This GitLab doesn't draw such diagrams, so here is the text.
    public static var proseDrawnAway: String { say("prose.drawnAway") }
    /// Formula: {text}
    public static func proseFormula(text: String) -> String { say("prose.formula", ["text": text]) }
    /// Footnote {n}
    public static func proseNote(n: String) -> String { say("prose.note", ["n": n]) }
    /// Footnotes
    public static var proseNotes: String { say("prose.notes") }
    /// Video
    public static var proseVideo: String { say("prose.video") }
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
    /// Notifications still come, but without a sound and without lighting the screen up. They wait in Notification Center.
    public static var quietAbout: String { say("quiet.about") }
    /// Pipelines you follow
    public static var quietFollowed: String { say("quiet.followed") }
    /// From
    public static var quietFrom: String { say("quiet.from") }
    /// Always let through
    public static var quietPasses: String { say("quiet.passes") }
    /// Quiet hours
    public static var quietTitle: String { say("quiet.title") }
    /// To
    public static var quietTo: String { say("quiet.to") }
    /// All weekend
    public static var quietWeekends: String { say("quiet.weekends") }
    /// Administrator
    public static var rankAdmin: String { say("rank.admin") }
    /// Administrators
    public static var rankAdmins: String { say("rank.admins") }
    /// Developer
    public static var rankDeveloper: String { say("rank.developer") }
    /// Developers and up
    public static var rankDevelopers: String { say("rank.developers") }
    /// Guest
    public static var rankGuest: String { say("rank.guest") }
    /// Maintainer
    public static var rankMaintainer: String { say("rank.maintainer") }
    /// Maintainers and up
    public static var rankMaintainers: String { say("rank.maintainers") }
    /// Minimal access
    public static var rankMinimal: String { say("rank.minimal") }
    /// Nobody
    public static var rankNobody: String { say("rank.nobody") }
    /// Owner
    public static var rankOwner: String { say("rank.owner") }
    /// Owners
    public static var rankOwners: String { say("rank.owners") }
    /// Planner
    public static var rankPlanner: String { say("rank.planner") }
    /// Reporter
    public static var rankReporter: String { say("rank.reporter") }
    /// Change access to “{reach}”?
    public static func reachAsk(reach: String) -> String { say("reach.ask", ["reach": reach]) }
    /// Seen by everybody signed in on this server.
    public static var reachInternal: String { say("reach.internal") }
    /// Seen by its members only.
    public static var reachPrivate: String { say("reach.private") }
    /// Seen by anybody, without signing in.
    public static var reachPublic: String { say("reach.public") }
    /// Mitigated another way
    public static var reasonControl: String { say("reason.control") }
    /// False positive
    public static var reasonMistake: String { say("reason.mistake") }
    /// Acceptable risk
    public static var reasonRisk: String { say("reason.risk") }
    /// Only used in tests
    public static var reasonTests: String { say("reason.tests") }
    /// Not applicable
    public static var reasonUnrelated: String { say("reason.unrelated") }
    /// The changelog is built from commits that have a Changelog: line. You can edit the text before publishing.
    public static var releaseChangelogText: String { say("release.changelogText") }
    /// Files
    public static var releaseCode: String { say("release.code") }
    /// Release published
    public static var releaseCreated: String { say("release.created") }
    /// Default branch
    public static var releaseDefaultBranch: String { say("release.defaultBranch") }
    /// Delete release
    public static var releaseDelete: String { say("release.delete") }
    /// Delete this release?
    public static var releaseDeleteAsk: String { say("release.deleteAsk") }
    /// The tag stays.
    public static var releaseDeleteText: String { say("release.deleteText") }
    /// Release deleted
    public static var releaseDeleted: String { say("release.deleted") }
    /// Downloads
    public static var releaseDownloads: String { say("release.downloads") }
    /// Edit release
    public static var releaseEdit: String { say("release.edit") }
    /// {count} files
    public static func releaseFiles(count: Int) -> String { say("release.files", count: count, [:]) }
    /// Build from changelog
    public static var releaseFromChangelog: String { say("release.fromChangelog") }
    /// List commits since the last release
    public static var releaseFromCommits: String { say("release.fromCommits") }
    /// Latest
    public static var releaseLatest: String { say("release.latest") }
    /// Leads to
    public static var releaseLinkKind: String { say("release.linkKind") }
    /// Name
    public static var releaseLinkName: String { say("release.linkName") }
    /// Add a link
    public static var releaseLinkNew: String { say("release.linkNew") }
    /// Remove link
    public static var releaseLinkRemove: String { say("release.linkRemove") }
    /// New release
    public static var releaseNew: String { say("release.new") }
    /// No commits with a Changelog: line
    public static var releaseNoChangelog: String { say("release.noChangelog") }
    /// No commits since the last release
    public static var releaseNoCommits: String { say("release.noCommits") }
    /// What's new
    public static var releaseNotes: String { say("release.notes") }
    /// Publish
    public static var releasePublish: String { say("release.publish") }
    /// Source code
    public static var releaseSource: String { say("release.source") }
    /// Tag
    public static var releaseTag: String { say("release.tag") }
    /// If there is no such tag yet, it is made from this branch.
    public static var releaseTagHint: String { say("release.tagHint") }
    /// Choose a tag
    public static var releaseTagPick: String { say("release.tagPick") }
    /// Upcoming
    public static var releaseUpcoming: String { say("release.upcoming") }
    /// No releases yet
    public static var releasesEmpty: String { say("releases.empty") }
    /// A release is a tag with notes and files to download.
    public static var releasesEmptyText: String { say("releases.emptyText") }
    /// Releases
    public static var releasesTitle: String { say("releases.title") }
    /// Activate
    public static var residentActivate: String { say("resident.activate") }
    /// Sees and changes everything on the instance.
    public static var residentAdminText: String { say("resident.adminText") }
    /// Deactivated
    public static var residentAsleep: String { say("resident.asleep") }
    /// Ban
    public static var residentBan: String { say("resident.ban") }
    /// Ban {name}?
    public static func residentBanAsk(name: String) -> String { say("resident.banAsk", ["name": name]) }
    /// They can’t sign in, and their issues, merge requests and comments are hidden.
    public static var residentBanText: String { say("resident.banText") }
    /// Banned
    public static var residentBanned: String { say("resident.banned") }
    /// Block
    public static var residentBlock: String { say("resident.block") }
    /// Block {name}?
    public static func residentBlockAsk(name: String) -> String { say("resident.blockAsk", ["name": name]) }
    /// They can’t sign in or use Git. Everything they made stays.
    public static var residentBlockText: String { say("resident.blockText") }
    /// Blocked
    public static var residentBlocked: String { say("resident.blocked") }
    /// Bot
    public static var residentBot: String { say("resident.bot") }
    /// Set it now
    public static var residentByHand: String { say("resident.byHand") }
    /// At least 8 characters. The email counts as confirmed.
    public static var residentByHandText: String { say("resident.byHandText") }
    /// Link by email
    public static var residentByLetter: String { say("resident.byLetter") }
    /// GitLab emails a link, and the person sets a password themselves.
    public static var residentByLetterText: String { say("resident.byLetterText") }
    /// Joined
    public static var residentCreated: String { say("resident.created") }
    /// Deactivate
    public static var residentDeactivate: String { say("resident.deactivate") }
    /// Deactivate {name}?
    public static func residentDeactivateAsk(name: String) -> String { say("resident.deactivateAsk", ["name": name]) }
    /// The account takes no seat and gets no emails. It wakes up at the next sign-in.
    public static var residentDeactivateText: String { say("resident.deactivateText") }
    /// Delete account
    public static var residentDelete: String { say("resident.delete") }
    /// Delete the account of {name}?
    public static func residentDeleteAsk(name: String) -> String { say("resident.deleteAsk", ["name": name]) }
    /// Personal projects are deleted. Issues, merge requests and comments stay, signed by Ghost User. This can’t be undone.
    public static var residentDeleteText: String { say("resident.deleteText") }
    /// Being deleted
    public static var residentDeleted: String { say("resident.deleted") }
    /// Turn off two-factor
    public static var residentDropFactor: String { say("resident.dropFactor") }
    /// Turn off two-factor sign-in for {name}?
    public static func residentDropFactorAsk(name: String) -> String { say("resident.dropFactorAsk", ["name": name]) }
    /// A password will be enough to sign in. Make sure it is really them asking.
    public static var residentDropFactorText: String { say("resident.dropFactorText") }
    /// Email
    public static var residentEmail: String { say("resident.email") }
    /// External
    public static var residentExternal: String { say("resident.external") }
    /// Sees only the projects they are added to.
    public static var residentExternalText: String { say("resident.externalText") }
    /// Two-factor sign-in
    public static var residentFactor: String { say("resident.factor") }
    /// Two-factor is off
    public static var residentFactorDropped: String { say("resident.factorDropped") }
    /// Group
    public static var residentGroup: String { say("resident.group") }
    /// Let in
    public static var residentLetIn: String { say("resident.letIn") }
    /// Personal projects limit
    public static var residentLimit: String { say("resident.limit") }
    /// Can create groups
    public static var residentMakesGroups: String { say("resident.makesGroups") }
    /// Never
    public static var residentNever: String { say("resident.never") }
    /// New account
    public static var residentNew: String { say("resident.new") }
    /// Note
    public static var residentNote: String { say("resident.note") }
    /// Only administrators see it.
    public static var residentNoteText: String { say("resident.noteText") }
    /// In no project or group
    public static var residentNowhere: String { say("resident.nowhere") }
    /// Password
    public static var residentPassword: String { say("resident.password") }
    /// Member of
    public static var residentPlaces: String { say("resident.places") }
    /// Project
    public static var residentProject: String { say("resident.project") }
    /// Refuse {name}?
    public static func residentRefuseAsk(name: String) -> String { say("resident.refuseAsk", ["name": name]) }
    /// The account is deleted. The person gets an email about it.
    public static var residentRefuseText: String { say("resident.refuseText") }
    /// Last active
    public static var residentSeen: String { say("resident.seen") }
    /// Unban
    public static var residentUnban: String { say("resident.unban") }
    /// Unblock
    public static var residentUnblock: String { say("resident.unblock") }
    /// Username
    public static var residentUsername: String { say("resident.username") }
    /// Waiting
    public static var residentWaiting: String { say("resident.waiting") }
    /// Delete with everything
    public static var residentWhole: String { say("resident.whole") }
    /// Issues, merge requests, comments and groups where nobody else is an owner go too. This can’t be undone. Type {name} to go on.
    public static func residentWholeText(name: String) -> String { say("resident.wholeText", ["name": name]) }
    /// Active
    public static var residentsActive: String { say("residents.active") }
    /// Everybody
    public static var residentsAll: String { say("residents.all") }
    /// Blocked
    public static var residentsBlocked: String { say("residents.blocked") }
    /// Bots
    public static var residentsBots: String { say("residents.bots") }
    /// External
    public static var residentsExternal: String { say("residents.external") }
    /// Nobody here
    public static var residentsNone: String { say("residents.none") }
    /// Without two-factor
    public static var residentsOpen: String { say("residents.open") }
    /// Name, username or email
    public static var residentsSearch: String { say("residents.search") }
    /// Waiting to be let in
    public static var residentsWaiting: String { say("residents.waiting") }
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
    /// On the machine
    public static var runnerCommand: String { say("runner.command") }
    /// Delete runner
    public static var runnerDelete: String { say("runner.delete") }
    /// Delete this runner?
    public static var runnerDeleteAsk: String { say("runner.deleteAsk") }
    /// Its machine can't take jobs any more.
    public static var runnerDeleteText: String { say("runner.deleteText") }
    /// Remove from project
    public static var runnerDetach: String { say("runner.detach") }
    /// Remove the runner from this project?
    public static var runnerDetachAsk: String { say("runner.detachAsk") }
    /// Protected branches only
    public static var runnerGuarded: String { say("runner.guarded") }
    /// Jobs of other branches go to other runners.
    public static var runnerGuardedText: String { say("runner.guardedText") }
    /// Jobs
    public static var runnerJobs: String { say("runner.jobs") }
    /// Job timeout
    public static var runnerLimit: String { say("runner.limit") }
    /// This project only
    public static var runnerLocked: String { say("runner.locked") }
    /// It can't be added to other projects.
    public static var runnerLockedText: String { say("runner.lockedText") }
    /// Never connected
    public static var runnerNew: String { say("runner.new") }
    /// New runner
    public static var runnerNewOne: String { say("runner.newOne") }
    /// Offline
    public static var runnerOffline: String { say("runner.offline") }
    /// Online
    public static var runnerOnline: String { say("runner.online") }
    /// Pause
    public static var runnerPause: String { say("runner.pause") }
    /// Paused
    public static var runnerPaused: String { say("runner.paused") }
    /// Resume
    public static var runnerResume: String { say("runner.resume") }
    /// Last contact {time}
    public static func runnerSeen(time: String) -> String { say("runner.seen", ["time": time]) }
    /// Stale
    public static var runnerStale: String { say("runner.stale") }
    /// A job goes to a runner that has all of its tags. Separated by commas.
    public static var runnerTagsHint: String { say("runner.tagsHint") }
    /// Job timeout, seconds
    public static var runnerTimeout: String { say("runner.timeout") }
    /// At least 600. Empty means as the project says.
    public static var runnerTimeoutText: String { say("runner.timeoutText") }
    /// Runner
    public static var runnerTitle: String { say("runner.title") }
    /// Takes jobs without tags
    public static var runnerUntagged: String { say("runner.untagged") }
    /// Version
    public static var runnerVersion: String { say("runner.version") }
    /// Machines that do the jobs.
    public static var runnersAbout: String { say("runners.about") }
    /// No runners yet
    public static var runnersEmpty: String { say("runners.empty") }
    /// Group
    public static var runnersGroup: String { say("runners.group") }
    /// Whole instance
    public static var runnersInstance: String { say("runners.instance") }
    /// This project
    public static var runnersProject: String { say("runners.project") }
    /// Runners
    public static var runnersTitle: String { say("runners.title") }
    /// API fuzzing
    public static var scannerApi: String { say("scanner.api") }
    /// Code
    public static var scannerCode: String { say("scanner.code") }
    /// Containers
    public static var scannerContainers: String { say("scanner.containers") }
    /// Fuzz testing
    public static var scannerFuzzing: String { say("scanner.fuzzing") }
    /// Secrets
    public static var scannerSecrets: String { say("scanner.secrets") }
    /// Delete the schedule “{name}”?
    public static func scheduleDeleteAsk(name: String) -> String { say("schedule.deleteAsk", ["name": name]) }
    /// Last pipeline
    public static var scheduleLast: String { say("schedule.last") }
    /// What is it for
    public static var scheduleName: String { say("schedule.name") }
    /// New schedule
    public static var scheduleNew: String { say("schedule.new") }
    /// Next {time}
    public static func scheduleNext(time: String) -> String { say("schedule.next", ["time": time]) }
    /// Off
    public static var scheduleOff: String { say("schedule.off") }
    /// On
    public static var scheduleOn: String { say("schedule.on") }
    /// Take over
    public static var scheduleOwn: String { say("schedule.own") }
    /// It runs with the rights of {name}, and only they can change it.
    public static func scheduleOwnText(name: String) -> String { say("schedule.ownText", ["name": name]) }
    /// Repeat
    public static var schedulePace: String { say("schedule.pace") }
    /// Run now
    public static var scheduleRun: String { say("schedule.run") }
    /// Time zone
    public static var scheduleZone: String { say("schedule.zone") }
    /// A pipeline that starts by itself: nightly builds, reports.
    public static var schedulesAbout: String { say("schedules.about") }
    /// No schedules yet
    public static var schedulesEmpty: String { say("schedules.empty") }
    /// Schedules
    public static var schedulesTitle: String { say("schedules.title") }
    /// Everything through the API
    public static var scopeApi: String { say("scope.api") }
    /// Kubernetes through the agent
    public static var scopeCluster: String { say("scope.cluster") }
    /// GitLab Duo
    public static var scopeDuo: String { say("scope.duo") }
    /// Create runners
    public static var scopeNewRunner: String { say("scope.newRunner") }
    /// Read through the API
    public static var scopeReadApi: String { say("scope.readApi") }
    /// Read the code
    public static var scopeReadCode: String { say("scope.readCode") }
    /// Pull images
    public static var scopeReadImages: String { say("scope.readImages") }
    /// Download packages
    public static var scopeReadPackages: String { say("scope.readPackages") }
    /// Manage runners
    public static var scopeRunner: String { say("scope.runner") }
    /// Change the code
    public static var scopeWriteCode: String { say("scope.writeCode") }
    /// Push images
    public static var scopeWriteImages: String { say("scope.writeImages") }
    /// Publish packages
    public static var scopeWritePackages: String { say("scope.writePackages") }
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
    /// GitLab won't show it again.
    public static var secretText: String { say("secret.text") }
    /// Copy it now
    public static var secretTitle: String { say("secret.title") }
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
    /// Archive project
    public static var setupArchive: String { say("setup.archive") }
    /// Archive this project?
    public static var setupArchiveAsk: String { say("setup.archiveAsk") }
    /// It can be read, but not changed. It can be brought back.
    public static var setupArchiveText: String { say("setup.archiveText") }
    /// Delete group
    public static var setupDeleteGroup: String { say("setup.deleteGroup") }
    /// Delete project
    public static var setupDeleteProject: String { say("setup.deleteProject") }
    /// Everything in it goes too. Type {name} to confirm.
    public static func setupDeleteText(name: String) -> String { say("setup.deleteText", ["name": name]) }
    /// Deletion started
    public static var setupDeleted: String { say("setup.deleted") }
    /// Email notifications
    public static var setupEmails: String { say("setup.emails") }
    /// Will be deleted {day}
    public static func setupGoing(day: String) -> String { say("setup.going", ["day": day]) }
    /// Default branch
    public static var setupMainBranch: String { say("setup.mainBranch") }
    /// New subgroups by
    public static var setupMakesGroups: String { say("setup.makesGroups") }
    /// New projects by
    public static var setupMakesProjects: String { say("setup.makesProjects") }
    /// Turn off mentions of the group
    public static var setupMentions: String { say("setup.mentions") }
    /// Move to another group
    public static var setupMove: String { say("setup.move") }
    /// Move to {place}?
    public static func setupMoveAsk(place: String) -> String { say("setup.moveAsk", ["place": place]) }
    /// Its address changes: clones, images and packages have to be set up for the new one.
    public static var setupMoveText: String { say("setup.moveText") }
    /// Move to
    public static var setupMoveTo: String { say("setup.moveTo") }
    /// Project moved
    public static var setupMoved: String { say("setup.moved") }
    /// Name
    public static var setupName: String { say("setup.name") }
    /// No description
    public static var setupNoAbout: String { say("setup.noAbout") }
    /// People may ask for access
    public static var setupRequests: String { say("setup.requests") }
    /// Keep it
    public static var setupRestore: String { say("setup.restore") }
    /// Deletion cancelled
    public static var setupRestored: String { say("setup.restored") }
    /// Don't share projects with other groups
    public static var setupShareLock: String { say("setup.shareLock") }
    /// Topics
    public static var setupTopics: String { say("setup.topics") }
    /// Separated by commas.
    public static var setupTopicsHint: String { say("setup.topicsHint") }
    /// Require two-factor sign-in
    public static var setupTwoFactor: String { say("setup.twoFactor") }
    /// Unarchive project
    public static var setupUnarchive: String { say("setup.unarchive") }
    /// Bring this project back?
    public static var setupUnarchiveAsk: String { say("setup.unarchiveAsk") }
    /// It can be changed again.
    public static var setupUnarchiveText: String { say("setup.unarchiveText") }
    /// Default
    public static var setupUsual: String { say("setup.usual") }
    /// Info
    public static var severityInfo: String { say("severity.info") }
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
    /// HTTPS only
    public static var siteHTTPS: String { say("site.HTTPS") }
    /// Domains
    public static var siteDomains: String { say("site.domains") }
    /// No site here yet
    public static var siteEmpty: String { say("site.empty") }
    /// A job named pages publishes one.
    public static var siteEmptyText: String { say("site.emptyText") }
    /// Other versions
    public static var siteOthers: String { say("site.others") }
    /// Published {time}
    public static func sitePublished(time: String) -> String { say("site.published", ["time": time]) }
    /// Take the site down
    public static var siteRemove: String { say("site.remove") }
    /// Take this site down?
    public static var siteRemoveAsk: String { say("site.removeAsk") }
    /// It comes back with the next pages job.
    public static var siteRemoveText: String { say("site.removeText") }
    /// Its own domain
    public static var siteUnique: String { say("site.unique") }
    /// The site doesn't share a domain with other sites of the group.
    public static var siteUniqueText: String { say("site.uniqueText") }
    /// Not verified
    public static var siteUnverified: String { say("site.unverified") }
    /// Verified
    public static var siteVerified: String { say("site.verified") }
    /// Pages
    public static var sitesTitle: String { say("sites.title") }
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
    /// Always
    public static var squashAlways: String { say("squash.always") }
    /// Never
    public static var squashNever: String { say("squash.never") }
    /// Allowed
    public static var squashOff: String { say("squash.off") }
    /// On by default
    public static var squashOn: String { say("squash.on") }
    /// Code
    public static var stageCode: String { say("stage.code") }
    /// From the first commit to a merge request.
    public static var stageCodeText: String { say("stage.codeText") }
    /// Issue
    public static var stageIssue: String { say("stage.issue") }
    /// From creating an issue to giving it a milestone or putting it on a board.
    public static var stageIssueText: String { say("stage.issueText") }
    /// Plan
    public static var stagePlan: String { say("stage.plan") }
    /// From a milestone or a board to the first commit that mentions the issue.
    public static var stagePlanText: String { say("stage.planText") }
    /// Review
    public static var stageReview: String { say("stage.review") }
    /// From opening a merge request to merging it.
    public static var stageReviewText: String { say("stage.reviewText") }
    /// Staging
    public static var stageStaging: String { say("stage.staging") }
    /// From merging to the first deployment to production.
    public static var stageStagingText: String { say("stage.stagingText") }
    /// Test
    public static var stageTest: String { say("stage.test") }
    /// From the start of a merge request's last pipeline to its end.
    public static var stageTestText: String { say("stage.testText") }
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
    /// Terraform can keep what it knows about your servers here.
    public static var statesAbout: String { say("states.about") }
    /// No states yet
    public static var statesEmpty: String { say("states.empty") }
    /// A tap downloads the state. It may hold passwords.
    public static var statesHint: String { say("states.hint") }
    /// Terraform states
    public static var statesTitle: String { say("states.title") }
    /// Waiting for approval
    public static var statusBlocked: String { say("status.blocked") }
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
    /// Sync with iCloud
    public static var storageCloud: String { say("storage.cloud") }
    /// Appearance, tabs, the home screen, queries and filters are the same on all your devices. Accounts and tokens never leave this one; the lock, the icon and notifications are set on each.
    public static var storageCloudText: String { say("storage.cloudText") }
    /// Export settings
    public static var storageExport: String { say("storage.export") }
    /// Everything you have set, your own code themes too. Accounts and tokens stay out of the file.
    public static var storageExportText: String { say("storage.exportText") }
    /// Ponpoko settings
    public static var storageFile: String { say("storage.file") }
    /// Import settings
    public static var storageImport: String { say("storage.import") }
    /// Settings imported
    public static var storageImported: String { say("storage.imported") }
    /// Kept for offline
    public static var storageKept: String { say("storage.kept") }
    /// This file has no Ponpoko settings in it
    public static var storageNotFile: String { say("storage.notFile") }
    /// Reset settings
    public static var storageReset: String { say("storage.reset") }
    /// Put every setting back to how it was at first? Accounts and drafts stay.
    public static var storageResetAsk: String { say("storage.resetAsk") }
    /// Screens you have opened are kept on this device, so they open at once and without a connection.
    public static var storageText: String { say("storage.text") }
    /// From “{from}” to “{to}”
    public static func streamFromTo(from: String, to: String) -> String { say("stream.fromTo", ["from": from, "to": to]) }
    /// Half of the work goes through a step within this time. GitLab counts the last 180 days here.
    public static var streamHalfYear: String { say("stream.halfYear") }
    /// The longest
    public static var streamLongest: String { say("stream.longest") }
    /// Your plan of GitLab shows only the numbers of a step, without a list of what went through it.
    public static var streamNoList: String { say("stream.noList") }
    /// nothing yet
    public static var streamNothing: String { say("stream.nothing") }
    /// Half of the work goes through a step within this time.
    public static var streamText: String { say("stream.text") }
    /// Value stream
    public static var streamTitle: String { say("stream.title") }
    /// went through: {number}
    public static func streamWent(number: String) -> String { say("stream.went", ["number": number]) }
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
    /// For everyone
    public static var talkForAll: String { say("talk.forAll") }
    /// Internal note
    public static var talkInside: String { say("talk.inside") }
    /// Only members of the project will see it.
    public static var talkInsideText: String { say("talk.insideText") }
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
    /// Delete the state {name}?
    public static func terraDeleteAsk(name: String) -> String { say("terra.deleteAsk", ["name": name]) }
    /// Terraform forgets what it has built. The servers stay as they are.
    public static var terraDeleteText: String { say("terra.deleteText") }
    /// Lock
    public static var terraLock: String { say("terra.lock") }
    /// Locked
    public static var terraLocked: String { say("terra.locked") }
    /// Locked by {name}
    public static func terraLockedBy(name: String) -> String { say("terra.lockedBy", ["name": name]) }
    /// Unlock
    public static var terraUnlock: String { say("terra.unlock") }
    /// Version {number}
    public static func terraVersion(number: String) -> String { say("terra.version", ["number": number]) }
    /// Failed {count} times on {branch} in two weeks
    public static func testsBefore(count: Int, branch: String) -> String { say("tests.before", count: count, ["branch": branch]) }
    /// Couldn't be read
    public static var testsBroken: String { say("tests.broken") }
    /// Failed
    public static var testsFailed: String { say("tests.failed") }
    /// {count} failed
    public static func testsFailedCount(count: Int) -> String { say("tests.failedCount", count: count, [:]) }
    /// Job
    public static var testsJob: String { say("tests.job") }
    /// The test wrote nothing
    public static var testsNoOutput: String { say("tests.noOutput") }
    /// None like that
    public static var testsNone: String { say("tests.none") }
    /// Output
    public static var testsOutput: String { say("tests.output") }
    /// Passed
    public static var testsPassed: String { say("tests.passed") }
    /// {count} passed
    public static func testsPassedCount(count: Int) -> String { say("tests.passedCount", count: count, [:]) }
    /// Name of a test
    public static var testsSearch: String { say("tests.search") }
    /// Skipped
    public static var testsSkipped: String { say("tests.skipped") }
    /// Time
    public static var testsTime: String { say("tests.time") }
    /// Tests
    public static var testsTitle: String { say("tests.title") }
    /// Development
    public static var tierDevelopment: String { say("tier.development") }
    /// Other
    public static var tierOther: String { say("tier.other") }
    /// Production
    public static var tierProduction: String { say("tier.production") }
    /// Staging
    public static var tierStaging: String { say("tier.staging") }
    /// Testing
    public static var tierTesting: String { say("tier.testing") }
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
    /// Expires
    public static var tokenEnds: String { say("token.ends") }
    /// GitLab allows a year at most.
    public static var tokenEndsText: String { say("token.endsText") }
    /// No expiry date
    public static var tokenForever: String { say("token.forever") }
    /// Login
    public static var tokenLogin: String { say("token.login") }
    /// Created
    public static var tokenMade: String { say("token.made") }
    /// Name
    public static var tokenName: String { say("token.name") }
    /// Never
    public static var tokenNever: String { say("token.never") }
    /// New token
    public static var tokenNew: String { say("token.new") }
    /// New expiry date
    public static var tokenNewEnd: String { say("token.newEnd") }
    /// Password
    public static var tokenPassword: String { say("token.password") }
    /// Renew
    public static var tokenRenew: String { say("token.renew") }
    /// A new token is made. The old one stops working at once.
    public static var tokenRenewText: String { say("token.renewText") }
    /// Revoke
    public static var tokenRevoke: String { say("token.revoke") }
    /// Revoke “{name}”?
    public static func tokenRevokeAsk(name: String) -> String { say("token.revokeAsk", ["name": name]) }
    /// Whatever uses it stops working at once.
    public static var tokenRevokeText: String { say("token.revokeText") }
    /// What it may do
    public static var tokenScopes: String { say("token.scopes") }
    /// Until {day}
    public static func tokenUntil(day: String) -> String { say("token.until", ["day": day]) }
    /// Never used
    public static var tokenUnused: String { say("token.unused") }
    /// Used {time}
    public static func tokenUsed(time: String) -> String { say("token.used", ["time": time]) }
    /// Token
    public static var tokenWord: String { say("token.word") }
    /// {count} ahead in the train
    public static func trainAhead(count: Int) -> String { say("train.ahead", count: count, [:]) }
    /// Added to the merge train
    public static var trainBoarded: String { say("train.boarded") }
    /// Nobody is waiting
    public static var trainEmpty: String { say("train.empty") }
    /// Merge requests added to the train are checked together with everything ahead of them and go in one by one.
    public static var trainEmptyText: String { say("train.emptyText") }
    /// First in the train
    public static var trainFirst: String { say("train.first") }
    /// Merged
    public static var trainGone: String { say("train.gone") }
    /// Goes into {branch} when its turn comes
    public static func trainInto(branch: String) -> String { say("train.into", ["branch": branch]) }
    /// Add to merge train
    public static var trainJoin: String { say("train.join") }
    /// Add to train when it passes
    public static var trainJoinLater: String { say("train.joinLater") }
    /// Joins the train after the pipeline
    public static var trainLater: String { say("train.later") }
    /// Remove from train
    public static var trainLeave: String { say("train.leave") }
    /// Remove from the merge train?
    public static var trainLeaveAsk: String { say("train.leaveAsk") }
    /// Everyone behind it will be checked again.
    public static var trainLeaveText: String { say("train.leaveText") }
    /// Removed from the train
    public static var trainLeft: String { say("train.left") }
    /// Merging
    public static var trainMerging: String { say("train.merging") }
    /// Nothing merged yet
    public static var trainNoneGone: String { say("train.noneGone") }
    /// {count} in the merge train
    public static func trainOthers(count: Int) -> String { say("train.others", count: count, [:]) }
    /// Merge now, past the train
    public static var trainPass: String { say("train.pass") }
    /// Everyone in the train will be checked again.
    public static var trainPassText: String { say("train.passText") }
    /// Skipped the train
    public static var trainPassed: String { say("train.passed") }
    /// Number {n} in the merge train
    public static func trainPlace(n: String) -> String { say("train.place", ["n": n]) }
    /// Starting over
    public static var trainStale: String { say("train.stale") }
    /// The merge request is checked together with everything ahead of it, then merged.
    public static var trainText: String { say("train.text") }
    /// Merge train
    public static var trainTitle: String { say("train.title") }
    /// Waiting
    public static var trainWaiting: String { say("train.waiting") }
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
    /// Delete the trigger “{name}”?
    public static func triggerDeleteAsk(name: String) -> String { say("trigger.deleteAsk", ["name": name]) }
    /// Whoever uses it can't start pipelines any more.
    public static var triggerDeleteText: String { say("trigger.deleteText") }
    /// Who will use it, for example a bot in a chat.
    public static var triggerHint: String { say("trigger.hint") }
    /// New trigger
    public static var triggerNew: String { say("trigger.new") }
    /// A token another service starts a pipeline with.
    public static var triggersAbout: String { say("triggers.about") }
    /// No triggers yet
    public static var triggersEmpty: String { say("triggers.empty") }
    /// Triggers
    public static var triggersTitle: String { say("triggers.title") }
    /// Committed in between
    public static var twinBetween: String { say("twin.between") }
    /// Changes in {count} files
    public static func twinChanges(count: Int) -> String { say("twin.changes", count: count, [:]) }
    /// Image
    public static var twinImage: String { say("twin.image") }
    /// New in the log
    public static var twinNews: String { say("twin.news") }
    /// What the log didn't say last time. A tap shows the line in its place.
    public static var twinNewsText: String { say("twin.newsText") }
    /// The log says nothing new
    public static var twinNoNews: String { say("twin.noNews") }
    /// It hasn't passed yet
    public static var twinNone: String { say("twin.none") }
    /// Neither on {ref} nor on the main branch lately.
    public static func twinNoneText(ref: String) -> String { say("twin.noneText", ["ref": ref]) }
    /// Ran elsewhere
    public static var twinPlace: String { say("twin.place") }
    /// Runner
    public static var twinRunner: String { say("twin.runner") }
    /// The same commit: the code hasn't changed. Try running it again.
    public static var twinSame: String { say("twin.same") }
    /// Shows it in the log
    public static var twinShow: String { say("twin.show") }
    /// Since it last passed
    public static var twinTitle: String { say("twin.title") }
    /// Runner version
    public static var twinVersion: String { say("twin.version") }
    /// Incident
    public static var typeIncident: String { say("type.incident") }
    /// An incident is something broken right now.
    public static var typeIncidentHint: String { say("type.incidentHint") }
    /// Issue
    public static var typeIssue: String { say("type.issue") }
    /// Task
    public static var typeTask: String { say("type.task") }
    /// Type
    public static var typeTitle: String { say("type.title") }
    /// Check for updates
    public static var updateCheck: String { say("update.check") }
    /// Opens the release with the new ipa
    public static var updateHow: String { say("update.how") }
    /// Version {version} is out
    public static func updateNew(version: String) -> String { say("update.new", ["version": version]) }
    /// yours
    public static var updateYours: String { say("update.yours") }
    /// A masked value needs at least 8 characters and no spaces.
    public static var variableBadMask: String { say("variable.badMask") }
    /// Copy value
    public static var variableCopy: String { say("variable.copy") }
    /// Delete {name}?
    public static func variableDeleteAsk(name: String) -> String { say("variable.deleteAsk", ["name": name]) }
    /// All environments
    public static var variableEverywhere: String { say("variable.everywhere") }
    /// Expand references
    public static var variableExpands: String { say("variable.expands") }
    /// $NAME in the value stands for another variable.
    public static var variableExpandsText: String { say("variable.expandsText") }
    /// File
    public static var variableFile: String { say("variable.file") }
    /// The job gets a path to a file with this text.
    public static var variableFileText: String { say("variable.fileText") }
    /// Hidden for good
    public static var variableHidden: String { say("variable.hidden") }
    /// New value
    public static var variableHiddenPrompt: String { say("variable.hiddenPrompt") }
    /// Nobody sees the value again: it can only be replaced.
    public static var variableHiddenText: String { say("variable.hiddenText") }
    /// Key
    public static var variableKey: String { say("variable.key") }
    /// Masked
    public static var variableMasked: String { say("variable.masked") }
    /// Stars in logs. The value can still be read in settings.
    public static var variableMaskedText: String { say("variable.maskedText") }
    /// New variable
    public static var variableNew: String { say("variable.new") }
    /// Visible
    public static var variablePlain: String { say("variable.plain") }
    /// A job can print the value.
    public static var variablePlainText: String { say("variable.plainText") }
    /// Protected
    public static var variableProtected: String { say("variable.protected") }
    /// Only for protected branches and tags.
    public static var variableProtectedText: String { say("variable.protectedText") }
    /// Environment
    public static var variableScope: String { say("variable.scope") }
    /// * means all. review/* means every environment of the folder.
    public static var variableScopeHint: String { say("variable.scopeHint") }
    /// In logs
    public static var variableSeen: String { say("variable.seen") }
    /// Show value
    public static var variableShow: String { say("variable.show") }
    /// Jobs read them: addresses, passwords, keys.
    public static var variablesAbout: String { say("variables.about") }
    /// No variables yet
    public static var variablesEmpty: String { say("variables.empty") }
    /// Variables
    public static var variablesTitle: String { say("variables.title") }
    /// Account
    public static var watchAccount: String { say("watch.account") }
    /// iPhone isn’t nearby
    public static var watchAway: String { say("watch.away") }
    /// It’s needed to sign in here. Open Ponpoko on it and try again.
    public static var watchAwayText: String { say("watch.awayText") }
    /// {count} files
    public static func watchFiles(count: Int) -> String { say("watch.files", count: count, [:]) }
    /// Sign in on iPhone
    public static var watchSignIn: String { say("watch.signIn") }
    /// Your account will appear here by itself.
    public static var watchSignInText: String { say("watch.signInText") }
    /// Comment, if needed
    public static var weaknessComment: String { say("weakness.comment") }
    /// Confirm
    public static var weaknessConfirm: String { say("weakness.confirm") }
    /// Confirmed
    public static var weaknessConfirmed: String { say("weakness.confirmed") }
    /// Needs triage
    public static var weaknessDetected: String { say("weakness.detected") }
    /// Dismiss
    public static var weaknessDismiss: String { say("weakness.dismiss") }
    /// Dismissed
    public static var weaknessDismissed: String { say("weakness.dismissed") }
    /// Found
    public static var weaknessFound: String { say("weakness.found") }
    /// No longer found
    public static var weaknessGone: String { say("weakness.gone") }
    /// The last scan of the default branch didn’t find it. If it is fixed, mark it as resolved.
    public static var weaknessGoneText: String { say("weakness.goneText") }
    /// Create an issue
    public static var weaknessIssue: String { say("weakness.issue") }
    /// Vulnerability: {name}
    public static func weaknessIssueTitle(name: String) -> String { say("weakness.issueTitle", ["name": name]) }
    /// Package
    public static var weaknessPackage: String { say("weakness.package") }
    /// Reason
    public static var weaknessReason: String { say("weakness.reason") }
    /// Back to triage
    public static var weaknessReopen: String { say("weakness.reopen") }
    /// Reset the filter
    public static var weaknessReset: String { say("weakness.reset") }
    /// Resolve
    public static var weaknessResolve: String { say("weakness.resolve") }
    /// Resolved
    public static var weaknessResolved: String { say("weakness.resolved") }
    /// Scanner
    public static var weaknessScanner: String { say("weakness.scanner") }
    /// Solution
    public static var weaknessSolution: String { say("weakness.solution") }
    /// State
    public static var weaknessState: String { say("weakness.state") }
    /// Vulnerability
    public static var weaknessTitle: String { say("weakness.title") }
    /// Where
    public static var weaknessWhere: String { say("weakness.where") }
    /// Work on it
    public static var weaknessWork: String { say("weakness.work") }
    /// {count} vulnerabilities
    public static func weaknessesCount(count: Int) -> String { say("weaknesses.count", count: count, [:]) }
    /// No vulnerabilities
    public static var weaknessesNone: String { say("weaknesses.none") }
    /// The scanners of the default branch have found nothing.
    public static var weaknessesNoneText: String { say("weaknesses.noneText") }
    /// Vulnerabilities
    public static var weaknessesTitle: String { say("weaknesses.title") }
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
    /// What a filter you saved in the app lets through.
    public static var widgetsFilterAbout: String { say("widgets.filter.about") }
    /// Save a filter in the app and choose it here
    public static var widgetsFilterChoose: String { say("widgets.filter.choose") }
    /// Filter
    public static var widgetsFilterTitle: String { say("widgets.filter.title") }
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
