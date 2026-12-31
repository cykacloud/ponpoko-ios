import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// One merge request: what it is and whether it can be merged. What it changes, its commits and its pipelines are pages
/// under it; a wide screen shows the changes next to it.
public struct MergeRequestScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var iid: Int
    var part: MergeRequestPart?
    @State private var review: Review?
    @State private var sheet: MergeRequestSheet?

    public init(_ project: ProjectID, _ iid: Int, _ part: MergeRequestPart? = nil) { self.project = project; self.iid = iid; self.part = part }

    public var body: some View {
        ZStack {
            if let review {
                Showing(review.whole, retry: review.load) { whole in
                    switch part {
                    case nil: MergeRequestPage(review: review, whole: whole, sheet: $sheet)
                    case .changes: ChangesPage(review: review, sheet: $sheet)
                    case .commits: CommitsPage(review: review)
                    case .pipelines: PipelinesPage(review: review, whole: whole)
                    case .conflicts: ConflictsScreen(review: review)
                    case .owners: OwnersPage(review: review)
                    }
                }
                .sheet(item: $sheet) { SheetView(sheet: $0, review: review) }
                .task(id: review.whole.value == nil) {
                    // `-sheet merge` at launch is for scripts/shots.sh
                    guard part == nil, review.whole.value != nil, let name = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["sheet"] as? String else { return }
                    sheet = [MergeRequestSheet.comment, .merge, .finish, .title].first { $0.id == name }
                }
                .keeping(part == nil ? review.topics : [], every: review.mr?.state == "opened" && part == nil ? 45 : nil) { if part == nil || review.whole.value == nil { await review.load(); await review.settle() } }
            } else { Backdrop() }
        }
        .ownBar()
        .onAppear { if review == nil { review = .of(project, iid, session, work) } }
    }
}

private struct MergeRequestPage: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var review: Review
    var whole: Review.Whole
    @Binding var sheet: MergeRequestSheet?
    @State private var wide = false
    @State private var errand: Errand?
    @State private var translating = false

    private var mr: MergeRequest { whole.mr }

    var body: some View {
        HStack(spacing: 0) {
            overview.frame(maxWidth: wide ? 440 : .infinity)
            if wide {
                Divider().ignoresSafeArea()
                ChangesView(review: review, sheet: $sheet)
            }
        }
        .onGeometryChange(for: Bool.self) { $0.size.width > 1000 } action: { wide = $0 }
        .screen("!\(review.iid)")
        .visited(.mergeRequest(ProjectID(path: review.path), review.iid), mr.title)
        .navigationSubtitle(review.path.split(separator: "/").last.map(String.init) ?? "")
        .toolbar { ToolbarItem { menu(mr) } }
        .sheet(item: $errand) { ErrandSheet($0) }
        .commentBar(session.canWrite) { sheet = .comment } beside: {
            if mr.state == "opened" {
                if review.written > 0 || wide {
                    FinishButton(review: review) { sheet = .finish }
                } else if let a = review.approvals, a.userHasApproved == true || a.userCanApprove == true { ApproveButton(review: review, mine: a.userHasApproved == true) }
            }
        }
    }

    private var overview: some View {
        let state = ReviewState(mr.state, draft: mr.draft == true)
        return Grouped(glow: state.color) {
            Section {
                OldNote(from: review.whole.from, failure: review.whole.failure)
                Header(mr: mr)
            }
            .pageHead()
            if mr.state == "opened" { MergePart(review: review, whole: whole) { sheet = .merge } }
            Section {
                if !wide { door(T.mrChangesTab, .fileDiff, .blue, .changes) { if let files = review.files.value { stats(files) } else { Text(mr.changesCount ?? "") } } }
                door(T.mrCommits, .gitCommit, .indigo, .commits) { Text(review.commits.value.map { String($0.count) } ?? "") }
                if !whole.pipelines.isEmpty { door(T.mrPipelines, .rocket, .teal, .pipelines) { Text(String(whole.pipelines.count)) } }
            }
            Section {
                if let text = mr.description, !text.allSatisfy(\.isWhitespace) {
                    ProseView(text, in: review.place, tick: session.canWrite ? { task, on in Task { _ = await review.set(["description": .string(Prose.tick(text, task: task, on))]) } } : nil).padding(.vertical, 4).translates($translating, text)
                }
                SubjectCheers(review.talk).listRowSeparator(.hidden)
            }
            PeoplePart(review: review, mr: mr)
            Conversation(review.talk, place: review.place, open: review.talk.open)
        }
        .follows(review.talk)
        // what was written without a connection has gone out
        .onChange(of: review.unsent.count) { was, now in if now < was { Task { await review.load() } } }
        .refreshable { await review.load() }
        .task(id: mr.sha) { await review.loadFiles(); await review.loadCommits() }
        // after the files, and anew when somebody has approved
        .task(id: Owned(sha: mr.sha, files: review.files.value?.count, approved: (review.approvals?.approvedBy ?? []).map(\.user.id))) { if mr.state == "opened" { await review.loadOwners() } }
    }

    private struct Owned: Hashable { var sha: String?; var files: Int?; var approved: [Int] }

    private func stats(_ files: [DiffFile]) -> some View {
        HStack(spacing: 8) { Text(String(files.count)); if let painted = review.painted { Changes(painted.map(\.diff.added).reduce(0, +), painted.map(\.diff.removed).reduce(0, +)) } }
    }

    private func door(_ title: String, _ icon: Icon, _ color: Color, _ part: MergeRequestPart, @ViewBuilder _ value: () -> some View) -> some View {
        NavigationLink(value: Place.mergeRequestPart(review.project, review.iid, part)) { HStack { TileLabel(title, icon, color); value().foregroundStyle(.secondary).monospacedDigit() } }.accessibilityElement(children: .combine)
    }

    private func menu(_ mr: MergeRequest) -> some View {
        Menu {
            if work.thinks { Button { errand = .sum(review.talk.subject, mr.title, mr.description, files: review.files.value ?? [], review.talk.discussions) } label: { Label(T.pocketSum, .sparkles) } }
            if mr.description?.isEmpty == false { Button { translating = true } label: { Label(T.pocketTranslate, .language) } }
            if session.server.duo == true { NavigationLink(value: Place.duo(.mergeRequest(mr.id))) { Label(T.duoExplain, .duo) } }
            if let url = URL(string: mr.webUrl) { WebActions(url) }
            NavigationLink(value: Place.project(ProjectID(path: review.path))) { Label(T.mrOpenProject, .folders) }
            Button { UIPasteboard.general.string = mr.reference; Haptics.tap() } label: { Label(T.commonCopyRef, .hash) }
            Button { UIPasteboard.general.string = mr.sourceBranch; Haptics.tap() } label: { Label(T.mrCopyBranch, .gitBranch) }
            if session.canWrite, mr.state != "merged" {
                Divider()
                Button { sheet = .title } label: { Label(T.mrEditTitle, .pencil) }
                Button { sheet = .description } label: { Label(T.mrEditDescription, .fileText) }
                if mr.state == "opened" {
                    Button { Task { await review.setDraft(mr.draft != true) } } label: { Label(mr.draft == true ? T.mrReady : T.mrToDraft, mr.draft == true ? .gitPullRequest : .gitPullRequestDraft) }
                    Button(role: .destructive) { Task { _ = await review.set(["state_event": "close"], done: T.mrClosedDone) } } label: { Label(T.mrClose, .gitPullRequestClosed) }
                } else if mr.state == "closed" {
                    Button { Task { _ = await review.set(["state_event": "reopen"]) } } label: { Label(T.mrReopen, .gitPullRequest) }
                }
            }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

}

struct ApproveButton: View {
    var review: Review
    var mine: Bool
    @State private var busy = false
    var body: some View {
        let button = Button { busy = true; Task { await review.approve(!mine); busy = false } } label: { Text(mine ? T.mrUnapprove : T.mrApprove).fontWeight(.semibold) }.disabled(busy)
        if mine { button } else { button.buttonStyle(.glassProminent).tint(Theme.ok) }
    }
}

struct FinishButton: View {
    var review: Review
    var action: () -> Void
    var body: some View {
        Button(action: action) { Text(review.written == 0 ? T.mrFinish : "\(T.mrFinish) · \(review.written)").fontWeight(.semibold) }.buttonStyle(.glassProminent).tint(Theme.accent)
    }
}

/// The changes on a page of their own.
private struct ChangesPage: View {
    @Environment(Session.self) private var session
    var review: Review
    @Binding var sheet: MergeRequestSheet?
    var body: some View {
        ChangesView(review: review, sheet: $sheet)
            .screen(T.mrChangesTab)
            .navigationSubtitle(Text(verbatim: "!\(review.iid)"))
            .toolbar {
                if session.canWrite, review.mr?.state == "opened" {
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) { FinishButton(review: review) { sheet = .finish } }
                }
            }
    }
}

private struct CommitsPage: View {
    var review: Review
    var body: some View {
        Feed {
            if let list = review.commits.value { ForEach(list) { CommitRow($0, project: review.project) } } else if let failure = review.commits.failure { Trouble(failure, retry: review.loadCommits) } else { Skeleton() }
        }
        .refreshable { await review.loadCommits() }
        .screen(T.mrCommits)
        .navigationSubtitle(Text(verbatim: "!\(review.iid)"))
        .task { await review.loadCommits() }
    }
}

private struct PipelinesPage: View {
    var review: Review
    var whole: Review.Whole
    var body: some View {
        Feed {
            ForEach(whole.pipelines) { PipelineRow($0, project: review.path) }
            if whole.pipelines.isEmpty { Blank(.rocket, T.pipelinesEmpty) }
        }
        .refreshable { await review.load() }
        .screen(T.mrPipelines)
        .navigationSubtitle(Text(verbatim: "!\(review.iid)"))
    }
}

private struct SheetView: View {
    @Environment(Session.self) private var session
    var sheet: MergeRequestSheet
    var review: Review

    /// The line itself is being changed, not talked about.
    @State private var fixes = false

    var body: some View { sheetView(sheet) }

    private func fix(_ file: DiffFile, _ new: Int?) -> (String, () -> Void)? {
        // a branch of another project, or a line that is no longer there, can't be written to from here
        guard new != nil, !file.deletedFile, let mr = review.mr, mr.sourceProjectId == nil || mr.sourceProjectId == mr.projectId, review.line(file, new) != nil else { return nil }
        return (T.mrFixLine, { fixes = true })
    }

    @ViewBuilder private func sheetView(_ sheet: MergeRequestSheet) -> some View {
        let id = "\(review.project.raw)!\(review.iid)"
        switch sheet {
        case .comment: Composer(T.talkComment, key: "comment \(id)", place: review.place, talk: review.talk) { await review.talk.say($0) }
        case .merge: MergeSheet(review: review)
        case .finish: FinishSheet(review: review)
        case .title: LineEditor(title: T.mrEditTitle, text: review.mr?.title ?? "") { await review.set(["title": .string($0)]) }
        case .description: Composer(T.mrEditDescription, start: review.mr?.description ?? "", place: review.place) { await review.set(["description": .string($0)]) }
        case let .line(file, old, new):
            let position = review.position(file, old: old, new: new)
            let name = "\(file.newPath.split(separator: "/").last ?? "")\((new ?? old).map { ":\($0)" } ?? "")"
            if fixes, let new, let was = review.line(file, new) { LineFix(review: review, file: file, number: new, was: was) } else if session.server.has(.draftReviews) {
                Composer(name, key: "line \(id) \(sheet.id)", place: review.place, talk: review.talk, other: (T.mrAddToReview, { await review.draft($0, at: position) }), aside: fix(file, new)) { await review.talk.start($0, at: position) }
            } else {
                Composer(name, key: "line \(id) \(sheet.id)", place: review.place, talk: review.talk, aside: fix(file, new)) { await review.talk.start($0, at: position) }
            }
        }
    }
}

enum MergeRequestSheet: Identifiable {
    case comment, merge, finish, title, description
    case line(DiffFile, old: Int?, new: Int?)
    var id: String {
        switch self {
        case .comment: "comment"
        case .merge: "merge"
        case .finish: "finish"
        case .title: "title"
        case .description: "description"
        case let .line(f, o, n): "\(f.id) \(o ?? 0) \(n ?? 0)"
        }
    }
}

private struct Header: View {
    var mr: MergeRequest
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            StatePill(mr.state, draft: mr.draft == true)
            Text(mr.title).font(.title.weight(.bold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                Avatar(mr.author, size: 28)
                Text("\(Text(mr.author?.name ?? "").foregroundStyle(.primary).fontWeight(.medium)) · \(Ago.words(mr.createdAt))").font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 6) {
                Image(icon: .gitBranch).imageScale(.small)
                Text(mr.sourceBranch).truncationMode(.middle)
                Image(icon: .arrowRight).imageScale(.small)
                Text(mr.targetBranch).layoutPriority(1)
            }
            .font(Mono.footnote).foregroundStyle(.secondary).lineLimit(1)
            .accessibilityElement(children: .combine)
            if let labels = mr.labels, !labels.isEmpty { Flow { ForEach(labels, id: \.name) { LabelChip($0) } } }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Who looks at it and who does it.
private struct PeoplePart: View {
    @Environment(Session.self) private var session
    var review: Review
    var mr: MergeRequest
    @State private var picking: Field?
    enum Field: String, Identifiable { case reviewers, assignees, labels; var id: String { rawValue } }

    var body: some View {
        Section {
            row(T.mrReviewers, .eye, .indigo, .reviewers) { people(mr.reviewers) }
            row(T.mrAssignees, .userFilled, .green, .assignees) { people(mr.assignees) }
            row(T.mrLabels, .tag, .orange, .labels) { Text(mr.labels.map { $0.isEmpty ? T.commonNone : String($0.count) } ?? "") }
            if let m = mr.milestone { TileLabel(T.mrMilestone, .flag, .red, value: m.title) }
        }
        .sheet(item: $picking) { field in
            switch field {
            case .reviewers: PeoplePicker(T.mrReviewers, project: review.project, chosen: mr.reviewers ?? []) { await review.set(["reviewer_ids": .list($0.map { .int($0.id) })]) }
            case .assignees: PeoplePicker(T.mrAssignees, project: review.project, chosen: mr.assignees ?? []) { await review.set(["assignee_ids": .list($0.map { .int($0.id) })]) }
            case .labels: LabelsPicker(project: review.project, chosen: (mr.labels ?? []).map(\.name)) { await review.set(["labels": .string($0.joined(separator: ","))]) }
            }
        }
    }

    @ViewBuilder private func people(_ list: [User]?) -> some View {
        if let list, !list.isEmpty { if list.count == 1 { Text(list[0].name).lineLimit(1) }; Faces(list, size: 26) } else { Text(T.commonNobody) }
    }
    @ViewBuilder private func row(_ title: String, _ icon: Icon, _ color: Color, _ field: Field, @ViewBuilder _ value: () -> some View) -> some View {
        let label = TileRow(title, icon, color) { HStack(spacing: 8) { value() } }
        if session.canWrite { Button { picking = field } label: { label.contentShape(.rect) }.foregroundStyle(.primary) } else { label }
    }
}
