import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// One merge request. A wide screen shows the talk and the changes side by side.
public struct MergeRequestScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var iid: Int
    @State private var review: Review?

    public init(_ project: ProjectID, _ iid: Int) { self.project = project; self.iid = iid }

    public var body: some View {
        ZStack { if let review { MergeRequestPage(review: review) } else { Backdrop() } }
            .screen("!\(iid)")
            .ownBar()
            .onAppear { if review == nil { review = Review(project, iid, session, work) } }
    }
}

private struct MergeRequestPage: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Bindable var review: Review
    // `-tab changes` at launch is for scripts/shots.sh
    @State private var tab = UserDefaults.standard.string(forKey: "tab") == "changes" ? Tab.changes : .talk
    @State private var sheet: MergeRequestSheet?

    enum Tab: Hashable { case talk, changes, commits, pipelines }
    var body: some View {
        Showing(review.whole, retry: review.load) { whole in
            GeometryReader { g in
                if g.size.width > 1000 {
                    HStack(spacing: 0) {
                        talk(whole).safeAreaBar(edge: .bottom) { if session.canWrite { bar(whole.mr, wide: true) } }.frame(width: min(480, g.size.width * 0.4))
                        Theme.border.frame(width: 0.5).ignoresSafeArea()
                        switch tab {
                        case .talk, .changes: ChangesView(review: review, sheet: $sheet)
                        case .commits: commits
                        case .pipelines: pipelines(whole)
                        }
                    }
                    .topBar { HStack { Spacer(); chips(whole, wide: true).fixedSize(horizontal: true, vertical: false) } }
                } else {
                    ZStack {
                        switch tab {
                        case .talk: talk(whole)
                        case .changes: ChangesView(review: review, sheet: $sheet)
                        case .commits: commits
                        case .pipelines: pipelines(whole)
                        }
                    }
                    .topBar { chips(whole, wide: false) }
                    .safeAreaBar(edge: .bottom) { if session.canWrite { bar(whole.mr, wide: false) } }
                }
            }
            .background { Backdrop() }
        }
        .toolbar { ToolbarItem { if let mr = review.mr { menu(mr) } } }
        .sheet(item: $sheet, content: sheetView)
        .task(id: review.whole.value == nil) {
            // `-sheet merge` at launch is for scripts/shots.sh
            guard review.whole.value != nil, let name = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["sheet"] as? String else { return }
            sheet = [MergeRequestSheet.comment, .merge, .finish, .title].first { $0.id == name }
        }
        .keeping(review.topics, every: review.mr?.state == "opened" ? 45 : nil) { await review.load(); await review.settle() }
    }

    private func chips(_ whole: Review.Whole, wide: Bool) -> some View {
        Chips(wide ? Binding { tab == .talk ? .changes : tab } set: { tab = $0 } : $tab, (wide ? [] : [.init(.talk, T.mrTalk, count: review.talk.open)])
            + [.init(.changes, T.mrChangesTab, count: Int(whole.mr.changesCount ?? "")), .init(.commits, T.mrCommits, count: review.commits.value?.count), .init(.pipelines, T.mrPipelines, count: whole.pipelines.count)])
    }

    // MARK: talk

    private func talk(_ whole: Review.Whole) -> some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                OldNote(from: review.whole.from, failure: review.whole.failure)
                HeaderCard(mr: whole.mr, project: review.path)
                if whole.mr.state == "opened" { MergeCard(review: review, whole: whole) { sheet = .merge } }
                if let text = whole.mr.description, !text.allSatisfy(\.isWhitespace) {
                    Card { ProseView(text, in: review.place, tick: session.canWrite ? { task, on in Task { _ = await review.set(["description": .string(Prose.tick(text, task: task, on))]) } } : nil) }
                }
                Timeline(talk: review.talk, place: review.place)
            }
            .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 24)
            .page()
        }
        .refreshable { await review.load() }
    }

    private var commits: some View {
        GlassList {
            if let list = review.commits.value {
                ForEach(list) { CommitRow($0, project: review.project) }
            } else if let failure = review.commits.failure { Trouble(failure, retry: review.loadCommits) } else { Skeleton() }
        }
        .task { await review.loadCommits() }
    }

    private func pipelines(_ whole: Review.Whole) -> some View {
        GlassList {
            ForEach(whole.pipelines) { PipelineRow($0, project: review.path) }
            if whole.pipelines.isEmpty { Blank(.rocket, T.pipelinesEmpty) }
        }
        .refreshable { await review.load() }
    }

    // MARK: what can be done

    private func bar(_ mr: MergeRequest, wide: Bool) -> some View {
        HStack(spacing: 10) {
            Button { sheet = .comment } label: { Label(T.talkComment, .message, size: 18).frame(maxWidth: .infinity) }.glassButton(.large)
            if mr.state == "opened" {
                if !review.drafts.isEmpty || tab == .changes && !wide {
                    Button { sheet = .finish } label: {
                        HStack(spacing: 7) {
                            IconView(.send, size: 18)
                            Text(T.mrFinish)
                            if !review.drafts.isEmpty { Text(String(review.drafts.count)).monospacedDigit().opacity(0.8) }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .mainButton()
                } else if let a = review.approvals, a.userHasApproved == true || a.userCanApprove == true {
                    let mine = a.userHasApproved == true
                    Button { Task { await review.approve(!mine) } } label: { Label(mine ? T.mrUnapprove : T.mrApprove, mine ? .x : .check, size: 18).frame(maxWidth: .infinity) }.glassButton(.large)
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .page()
    }

    private func menu(_ mr: MergeRequest) -> some View {
        Menu {
            if let url = URL(string: mr.webUrl) { WebActions(url) }
            Button { UIPasteboard.general.string = mr.reference; Haptics.tap() } label: { MenuLabel(T.commonCopyRef, .hash) }
            Button { UIPasteboard.general.string = mr.sourceBranch; Haptics.tap() } label: { MenuLabel(T.mrCopyBranch, .gitBranch) }
            if session.canWrite, mr.state != "merged" {
                Divider()
                Button { sheet = .title } label: { MenuLabel(T.mrEditTitle, .pencil) }
                Button { sheet = .description } label: { MenuLabel(T.mrEditDescription, .fileText) }
                if mr.state == "opened" {
                    Button { Task { await review.setDraft(mr.draft != true) } } label: { MenuLabel(mr.draft == true ? T.mrReady : T.mrToDraft, mr.draft == true ? .gitPullRequest : .gitPullRequestDraft) }
                    Button(role: .destructive) { Task { _ = await review.set(["state_event": "close"], done: T.mrClosedDone) } } label: { MenuLabel(T.mrClose, .gitPullRequestClosed, bad: true) }
                } else if mr.state == "closed" {
                    Button { Task { _ = await review.set(["state_event": "reopen"]) } } label: { MenuLabel(T.mrReopen, .gitPullRequest) }
                }
            }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    @ViewBuilder private func sheetView(_ sheet: MergeRequestSheet) -> some View {
        let id = "\(review.project.raw)!\(review.iid)"
        switch sheet {
        case .comment: Composer(T.talkComment, key: "comment \(id)", place: review.place) { await review.talk.say($0) }
        case .merge: MergeSheet(review: review)
        case .finish: FinishSheet(review: review)
        case .title: LineEditor(title: T.mrEditTitle, text: review.mr?.title ?? "") { await review.set(["title": .string($0)]) }
        case .description: Composer(T.mrEditDescription, start: review.mr?.description ?? "", place: review.place) { await review.set(["description": .string($0)]) }
        case let .line(file, old, new):
            let position = review.position(file, old: old, new: new)
            let name = "\(file.newPath.split(separator: "/").last ?? "")\((new ?? old).map { ":\($0)" } ?? "")"
            if session.server.has(.draftReviews) {
                Composer(name, key: "line \(id) \(sheet.id)", place: review.place, other: (T.mrAddToReview, { await review.draft($0, at: position) })) { await review.talk.start($0, at: position) }
            } else {
                Composer(name, key: "line \(id) \(sheet.id)", place: review.place) { await review.talk.start($0, at: position) }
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

struct LineEditor: View {
    @Environment(\.dismiss) private var dismiss
    var title: String
    @State var text: String
    var save: (String) async -> Bool
    @State private var busy = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            GlassList { TextField(title, text: $text, axis: .vertical).focused($focused).lineLimit(1...6) }
                .screen(title)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { CloseButton() }
                    ToolbarItem(placement: .confirmationAction) {
                        ConfirmButton(T.commonSave, busy: busy) { busy = true; Task { if await save(text) { dismiss() }; busy = false } }.disabled(text.allSatisfy(\.isWhitespace))
                    }
                }
        }
        .presentationDetents([.medium])
        .onAppear { focused = true }
    }
}

private struct HeaderCard: View {
    var mr: MergeRequest
    var project: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink(value: Place.project(ProjectID(path: project))) {
                HStack(spacing: 5) { Text(project).lineLimit(1).truncationMode(.head); IconView(.chevronRight, size: 14, relativeTo: .footnote) }
                    .font(Onest.footnote.weight(.medium)).foregroundStyle(Theme.text2).frame(minHeight: 28).contentShape(.rect)
            }
            .buttonStyle(.plain)
            Text(mr.title).font(Onest.title2.weight(.bold)).foregroundStyle(Theme.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Flow(spacing: 8) {
                StatePill(mr.state, draft: mr.draft == true)
                HStack(spacing: 5) {
                    Text(mr.sourceBranch).lineLimit(1).truncationMode(.middle)
                    IconView(.arrowRight, size: 13, relativeTo: .caption)
                    Text(mr.targetBranch).lineLimit(1)
                }
                .font(Mono.caption).foregroundStyle(Theme.text2).padding(.horizontal, 9).padding(.vertical, 4).background(Theme.text.opacity(0.06), in: .capsule)
                .accessibilityElement(children: .combine)
            }
            HStack(spacing: 8) {
                Avatar(mr.author, size: 26)
                Text("\(Text(mr.author?.name ?? "").fontWeight(.semibold).foregroundStyle(Theme.text)) · \(Ago.words(mr.createdAt))").font(Onest.footnote).foregroundStyle(Theme.text2)
            }
            .accessibilityElement(children: .combine)
            if let people = mr.reviewers, !people.isEmpty { crowd(T.mrReviewers, people) }
            if let people = mr.assignees, !people.isEmpty, people.map(\.id) != [mr.author?.id] { crowd(T.mrAssignees, people) }
            if let labels = mr.labels, !labels.isEmpty { Flow { ForEach(labels, id: \.name) { LabelChip($0) } } }
            if let m = mr.milestone { Meta(m.title, .flag) }
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func crowd(_ title: String, _ people: [User]) -> some View {
        HStack(spacing: 8) {
            Text(title).font(Onest.footnote).foregroundStyle(Theme.text2)
            Faces(people, size: 24)
            if people.count == 1 { Text(people[0].name).font(Onest.footnote.weight(.medium)).foregroundStyle(Theme.text).lineLimit(1) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Threads and GitLab's own remarks in the order they came, with the quiet ones folded.
private struct Timeline: View {
    @Environment(Session.self) private var session
    var talk: Talk
    var place: Whereabouts
    @State private var showsAll = false

    var body: some View {
        let threads = talk.discussions
        let quiet = threads.count { $0.notes.first?.system == true }
        if !threads.isEmpty {
            HStack {
                Text(T.mrActivity).font(Onest.headline).accessibilityAddTraits(.isHeader)
                if talk.open > 0 { Pill(String(talk.open), .messageCircle, color: Theme.warn).accessibilityLabel(T.mrOpenThreads(count: talk.open)) }
                Spacer()
                if quiet > 0 { Button(showsAll ? T.mrHideQuiet : T.mrShowQuiet) { withAnimation(.snappy) { showsAll.toggle() } }.font(Onest.footnote.weight(.medium)).tint(Theme.accent).frame(minHeight: 34) }
            }
            .padding(.horizontal, 4).padding(.top, 6)
            ForEach(threads) { thread in
                if let first = thread.notes.first {
                    if first.system { if showsAll { SystemLine(first).padding(.horizontal, 4) } } else { Card { ThreadView(thread, in: talk, place: place) } }
                }
            }
        } else if let failure = talk.failure, talk.asked { Trouble(failure, retry: talk.load) }
    }
}
