import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// An issue: what it says, who does it and when, what it is made of, what it has to do with, and the talk under it.
public struct IssueScreen: View {
    /// What stands around the issue itself; any of it may be missing on a server.
    nonisolated struct Around: Codable, Sendable { var family: Family?; var links: [LinkedIssue]; var reviews: [MergeRequest]; var standing: Standing? }
    @Environment(\.dismiss) private var dismiss
    @Environment(Router.self) private var router
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var iid: Int
    @State private var issue = Loaded<Issue>()
    @State private var around = Loaded<Around>()
    @State private var story = Loaded<[Happening]>()
    @State private var easel: Easel
    @State private var talk: Talk?
    @State private var sheet: Sheet?
    @State private var deleting = false
    @State private var errand: Errand?
    private enum Sheet: String, Identifiable { case comment, title, text, assignees, labels, milestone, iteration, due, weight, time, link, move, branch; var id: String { rawValue } }

    public init(_ project: ProjectID, _ iid: Int) { self.project = project; self.iid = iid; _easel = State(initialValue: Easel(project, iid)) }

    private var path: String { issue.value.map { $0.references?.full == nil ? project.raw : $0.path } ?? project.raw }
    private var place: Whereabouts { Whereabouts(project: path) }

    public var body: some View {
        Showing(issue, retry: load) { issue in
            let open = issue.state == "opened"
            Grouped(glow: open ? Theme.ok : Theme.merged) {
                Section {
                    OldNote(from: self.issue.from, failure: self.issue.failure)
                    header(issue)
                }
                .pageHead()
                Section {
                    if let text = issue.description, !text.allSatisfy(\.isWhitespace) {
                        ProseView(text, in: place, tick: session.canWrite ? { task, on in Task { await set(["description": .string(Prose.tick(text, task: task, on))]) } } : nil).padding(.vertical, 4)
                    }
                    if let talk { SubjectCheers(talk).listRowSeparator(.hidden) }
                }
                DesignsPart(easel: easel)
                fields(issue, open: open)
                if let all = story.value { StoryPart(story: all, issue: issue.id, project: path, reload: loadStory) }
                if let family = around.value?.family, family.taskType != nil || !family.children.isEmpty { PartsSection(family: family, project: path, reload: load) }
                links
                reviews(issue, open: open)
                if let talk { Conversation(talk, place: place) }
            }
            .follows(talk)
            .refreshable { await load() }
            .commentBar(session.canWrite) { sheet = .comment } beside: {
                Button { Task { await set(["state_event": open ? "close" : "reopen"]) } } label: { Text(open ? T.issueClose : T.issueReopen).fontWeight(.semibold) }
            }
        }
        .screen("#\(iid)")
        .visited(.issue(ProjectID(path: path), iid), issue.value?.title)
        .navigationSubtitle(path.split(separator: "/").last.map(String.init) ?? "")
        .ownBar()
        .toolbar { ToolbarItem { menu } }
        .sheet(item: $sheet, content: sheets)
        .sheet(item: $errand) { ErrandSheet($0) }
        .designs(easel, session, work)
        .confirmationDialog(T.issueDeleteAsk, isPresented: $deleting, titleVisibility: .visible) { Button(T.commonDelete, role: .destructive) { Task { await delete() } } } message: { Text(T.commonNoReturn) }
        .keeping(issue.value.map { [.issueNotes($0.id)] } ?? [], every: 60, id: session.changes, load)
    }

    // MARK: what it says of itself

    private func header(_ issue: Issue) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let parent = around.value?.family?.parent { above(parent.title, "\(parent.type == "Epic" ? "&" : "#")\(parent.iid)", parent.type == "Epic" ? .epic : .circleDot, parent.webUrl) } else if let epic = issue.epic { above(epic.title, "&\(epic.iid)", .epic, epic.url) }
            Flow(spacing: 8) {
                issue.state == "opened" ? StatePill(T.stateOpen, .circleDot, Theme.ok) : StatePill(T.stateClosed, .circleCheckFilled, Theme.merged)
                if issue.issueType == "incident" { StatePill(T.typeIncident, .alertTriangle, Theme.bad) }
                if issue.confidential == true { StatePill(T.issueConfidential, .eyeOff, Theme.warn) }
            }
            Text(issue.title).font(.title.weight(.bold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                Avatar(issue.author, size: 28)
                Text("\(Text(issue.author?.name ?? "").foregroundStyle(.primary).fontWeight(.medium)) · \(Ago.words(issue.createdAt))").font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            if let labels = issue.labels, !labels.isEmpty { Flow { ForEach(labels, id: \.name) { LabelChip($0) } } }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// What the issue is a part of, as a way back up.
    @ViewBuilder private func above(_ title: String, _ number: String, _ icon: Icon, _ web: String?) -> some View {
        let label = HStack(spacing: 6) { Image(icon: icon).imageScale(.small); Text("\(number) \(title)").lineLimit(1); Image(icon: .chevronRight).imageScale(.small).foregroundStyle(.tertiary) }.font(.subheadline.weight(.medium)).foregroundStyle(.secondary).contentShape(.rect)
        if let url = session.instance.resolve(web), let place = Place(url: url, on: session.instance) { Button { router.open(place) } label: { label }.buttonStyle(.plain).accessibilityLabel(T.issuePartOf(name: title)) } else { label }
    }

    private func fields(_ issue: Issue, open: Bool) -> some View {
        Section {
            if issue.issueType == "incident" { SeverityRow(now: issue.severity.flatMap(Severity.init(rawValue:)) ?? .unknown) { await set($0) } }
            let standing = around.value?.standing
            if let standing, !standing.statuses.isEmpty { StatusRow(standing: standing) { await set($0, of: standing) } }
            row(T.mrAssignees, .userFilled, .green, .assignees) { if let people = issue.assignees, !people.isEmpty { if people.count == 1 { Text(people[0].name).lineLimit(1) }; Faces(people, size: 26) } else { Text(T.commonNobody) } }
            row(T.mrLabels, .tag, .orange, .labels) { Text(issue.labels.map { $0.isEmpty ? T.commonNone : String($0.count) } ?? "") }
            row(T.mrMilestone, .flag, .red, .milestone) { Text(issue.milestone?.title ?? T.commonNone).lineLimit(1) }
            if let standing, standing.iterates { row(T.issueIteration, .iteration, .blue, .iteration) { Text(standing.iteration?.name ?? T.commonNone).lineLimit(1) } }
            row(T.issueDue, .calendar, .pink, .due) { Text(issue.dueDate.map(Day.words) ?? T.commonNone).foregroundStyle(issue.dueDate.map(Day.isPast) == true && open ? AnyShapeStyle(Theme.bad) : AnyShapeStyle(.secondary)) }
            if issue.weight.isThere { row(T.issueWeight, .box, .brown, .weight) { Text(issue.weight.value.map(String.init) ?? T.commonNone) } }
            row(T.timeTitle, .stopwatch, .indigo, .time) { Text(time(issue.timeStats)).lineLimit(1) }
        }
    }

    private func time(_ stats: TimeStats?) -> String {
        guard let stats, (stats.timeEstimate ?? 0) + (stats.totalTimeSpent ?? 0) > 0 else { return T.commonNone }
        let spent = Hours.words(stats.totalTimeSpent ?? 0)
        return (stats.timeEstimate ?? 0) > 0 ? T.timeOf(all: Hours.words(stats.timeEstimate ?? 0), spent: spent) : spent
    }

    @ViewBuilder private func row(_ title: String, _ icon: Icon, _ color: Color, _ field: Sheet, @ViewBuilder _ value: () -> some View) -> some View {
        let label = HStack { TileLabel(title, icon, color); value().foregroundStyle(.secondary) }
        if session.canWrite { Button { sheet = field } label: { label.contentShape(.rect) }.foregroundStyle(.primary) } else { label }
    }

    // MARK: what it has to do with

    @ViewBuilder private var links: some View {
        let all = around.value?.links ?? []
        if !all.isEmpty || session.canWrite && around.value != nil {
            Part(T.linksTitle) {
                ForEach(all) { link in
                    PlaceLink(.issue(ProjectID(path: link.issue.path), link.issue.iid), web: URL(string: link.issue.webUrl)) {
                        NamedRow(link.issue.title, [link.type == "relates_to" ? nil : link.type == "blocks" ? T.linkBlocks : T.linkBlocked, link.issue.path == path ? "#\(link.issue.iid)" : "\(link.issue.path)#\(link.issue.iid)"].compactMap { $0 }.joined(separator: " · ")) { IssueMark(link.issue, size: 24) }
                    }
                    .swipeActions { if session.canWrite { Button(role: .destructive) { Task { await unlink(link) } } label: { Label(T.linkRemove, .x) } } }
                }
                if session.canWrite { Button { sheet = .link } label: { Label(T.linkAdd, .plus) } }
            }
        }
    }

    @ViewBuilder private func reviews(_ issue: Issue, open: Bool) -> some View {
        let all = around.value?.reviews ?? []
        if !all.isEmpty || session.canWrite && open && around.value != nil {
            Part(T.reviewsTitle) {
                ForEach(all) { BriefRow(Brief($0), showsProject: Brief($0).project != path) }
                if session.canWrite, open { Button { sheet = .branch } label: { Label(T.issueStart, .gitBranch) } }
            }
        }
    }

    // MARK: what can be done

    private var menu: some View {
        Menu {
            if let issue = issue.value {
                if work.thinks { Button { errand = .sum(.issue(project, iid), issue.title, issue.description, talk?.discussions ?? []) } label: { Label(T.pocketSum, .sparkles) } }
                if session.server.duo == true { Button { router.open(.duo(.issue(issue.id))) } label: { Label(T.duoExplain, .duo) } }
            }
            if let url = issue.value.flatMap({ URL(string: $0.webUrl) }) { WebActions(url) }
            Button { router.open(.project(ProjectID(path: path))) } label: { Label(T.mrOpenProject, .folders) }
            if let full = issue.value?.references?.full { Button { UIPasteboard.general.string = full } label: { Label(T.commonCopyRef, .hash) } }
            if session.canWrite, let issue = issue.value {
                Divider()
                Button { sheet = .title } label: { Label(T.mrEditTitle, .pencil) }
                Button { sheet = .text } label: { Label(T.mrEditDescription, .fileText) }
                if easel.mayAdd { Menu { AddDesignButtons(easel: easel) } label: { Label(T.designAdd, .photo) } }
                Divider()
                Button { Task { await follow(issue.subscribed != true) } } label: { Label(issue.subscribed == true ? T.issueUnfollow : T.issueFollow, .bell) }
                Button { Task { await work.act(T.issueTodoDone) { _ = try await session.gitlab.run(Calls.todo(project, issue: iid)) }; await work.count() } } label: { Label(T.issueTodo, .checkbox) }
                Button { Task { await set(["confidential": .bool(issue.confidential != true)]) } } label: { Label(issue.confidential == true ? T.issueMakePublic : T.issueMakeConfidential, issue.confidential == true ? .eye : .eyeOff) }
                Divider()
                Button { sheet = .move } label: { Label(T.issueMove, .move) }
                Button(role: .destructive) { deleting = true } label: { Label(T.issueDelete, .trash) }
            }
        } label: { Image(icon: .dots) }
            .accessibilityLabel(T.commonMore)
    }

    @ViewBuilder private func sheets(_ sheet: Sheet) -> some View {
        let value = issue.value
        switch sheet {
        case .comment: Composer(T.talkComment, key: "comment \(project.raw)#\(iid)", place: place, talk: talk) { await talk?.say($0) ?? false }
        case .title: LineEditor(title: T.mrEditTitle, text: value?.title ?? "") { await set(["title": .string($0)]) }
        case .text: Composer(T.mrEditDescription, start: value?.description ?? "", place: place) { await set(["description": .string($0)]) }
        case .assignees: PeoplePicker(T.mrAssignees, project: project, chosen: value?.assignees ?? []) { await set(["assignee_ids": .list($0.map { .int($0.id) })]) }
        case .labels: LabelsPicker(project: project, chosen: (value?.labels ?? []).map(\.name)) { await set(["labels": .string($0.joined(separator: ","))]) }
        // no milestone is number zero to the server
        case .milestone: MilestonePicker(in: .project(project), chosen: value?.milestone?.title) { await set(["milestone_id": .int($0?.id ?? 0)]) }
        case .iteration: IterationPicker(in: .project(project), chosen: around.value?.standing?.iteration?.id) { new in
            guard let standing = around.value?.standing, await work.act(nil, { try await session.gitlab.set(standing, iteration: new) }) else { return false }
            session.changes += 1
            return true
        }
        case .due: DayPicker(T.issueDue, chosen: value?.dueDate) { await set(["due_date": .string($0 ?? "")]) }
        case .weight: WeightPicker(chosen: value?.weight.value) { await set(["weight": $0.map { .int($0) } ?? .null]) }
        case .time: TimeSheet(stats: value?.timeStats, project: project, iid: iid) { await load() }
        case .link: LinkSheet(project: project, path: path, iid: iid, known: Set((around.value?.links ?? []).map(\.issue.id) + [value?.id ?? 0])) { await loadAround() }
        case .move: ProjectPicker(T.issueMove) { await move(to: $0) }
        case .branch: if let value { StartSheet(issue: value, project: project) { router.open(.mergeRequest(ProjectID(path: path), $0)) } }
        }
    }

    // MARK: asking the server

    private func load() async {
        let talk = talk ?? Talk(.issue(project, iid), session, work)
        self.talk = talk
        let (project, iid) = (project, iid)
        async let words: Void = talk.load()
        async let rest: Void = loadAround()
        async let designs: Void = easel.load(session)
        await issue.load("issue \(project.raw)#\(iid)", session) { gitlab in
            guard let one = try await gitlab.get(Calls.issue(project, iid)).first else { throw Failure.notFound }
            return one
        }
        await loadStory()
        _ = await (words, rest, designs)
    }

    /// A server without a timeline answers with an error, and then there is nothing to show.
    private func loadStory() async {
        guard let issue = issue.value, issue.issueType == "incident", let path = try? await session.path(of: project) else { return }
        await story.load("story \(issue.id)", session) { try await $0.happenings(path, issue: issue.id) }
    }

    private func loadAround() async {
        let (project, iid) = (project, iid)
        guard let path = try? await session.path(of: project) else { return }
        let paid = session.server.enterprise
        await around.load("around \(project.raw)#\(iid)", session) { gitlab in
            async let family = try? gitlab.family(path, iid)
            async let links = try? gitlab.get(Calls.links(project, issue: iid))
            async let reviews = try? gitlab.get(Calls.mergeRequests(project, issue: iid))
            async let standing = paid ? try? gitlab.standing(path, iid) : nil
            return await Around(family: family, links: links ?? [], reviews: reviews ?? [], standing: standing)
        }
    }

    private func set(_ severity: Severity) async {
        guard let path = try? await session.path(of: project) else { return }
        if await work.act(nil, { try await session.gitlab.set(severity, project: path, issue: iid) }) { session.changes += 1 } else { await load() }
    }

    /// A status that means the end closes the issue, and the other way round.
    private func set(_ status: WorkStatus, of standing: Standing) async {
        if await work.act(nil, { try await session.gitlab.set(standing, status: status) }) { session.changes += 1 } else { await load() }
    }

    @discardableResult private func set(_ fields: [String: JSON]) async -> Bool {
        let ok = await work.act(nil) { _ = try await session.gitlab.run(Calls.update(project, issue: iid, fields)) }
        // the count moves, and the page loads again with every list that shows the issue
        if ok { session.changes += 1 } else { await load() }
        return ok
    }

    private func follow(_ on: Bool) async {
        // 304 says it was so already
        await work.act(on ? T.issueFollowed : T.issueUnfollowed) { _ = try await session.gitlab.run(Calls.subscribe(project, issue: iid, on)) }
        await load()
    }

    private func unlink(_ link: LinkedIssue) async {
        await work.act(nil) { _ = try await session.gitlab.run(Calls.unlink(project, issue: iid, link.linkId)) }
        await loadAround()
    }

    private func move(to other: Project) async -> Bool {
        var moved: Issue?
        guard await work.act(T.issueMoved, { moved = try await session.gitlab.get(Calls.move(project, issue: iid, to: other.id)) }), let moved else { return false }
        session.changes += 1
        router.open(.issue(ProjectID(path: other.pathWithNamespace), moved.iid))
        return true
    }

    private func delete() async {
        guard await work.act(T.issueDeleted, { _ = try await session.gitlab.run(Calls.delete(project, issue: iid)) }) else { return }
        dismiss()
        session.changes += 1
    }
}
