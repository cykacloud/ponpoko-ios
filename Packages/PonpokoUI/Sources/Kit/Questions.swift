import Design
import GitLabAPI
import SwiftUI
import Texts
import Vault

/// A thing a question in GLQL has found. The question chose what is known of it: with `fields` they are shown in their
/// order, without them the usual ones.
public struct AnswerRow: View {
    @Environment(Session.self) private var session
    @Environment(\.openURL) private var openURL
    var item: Found.Item
    var fields: [Found.Field]
    public init(_ item: Found.Item, fields: [Found.Field] = []) { self.item = item; self.fields = fields }

    public var body: some View {
        let url = item.address.flatMap { session.instance.resolve($0) }
        if let url, let place = Place(url: url, on: session.instance) {
            PlaceLink(place, web: url) { row }.accessibilityElement(children: .combine)
        } else if let url { Button { openURL(url) } label: { row }.accessibilityElement(children: .combine) } else { row.accessibilityElement(children: .combine) }
    }

    private var row: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            FoundMark(item).font(.title3).frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title).font(.body).foregroundStyle(.primary).lineLimit(3)
                if fields.isEmpty {
                    if !item.about.isEmpty { Text(item.about).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
                    if case let .labels(labels) = item.value("labels") { chips(labels) }
                } else { Flow(spacing: 8) { ForEach(fields.filter { !["title", "state", "id"].contains($0.key) }) { value($0) } } }
            }
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.leading)
        .contentShape(.rect)
    }

    private func chips(_ labels: [GitLabAPI.Label]) -> some View { Flow(spacing: 4) { ForEach(labels.prefix(4), id: \.name) { LabelChip($0) } } }

    @ViewBuilder private func value(_ field: Found.Field) -> some View {
        switch item.value(field) {
        case .none: EmptyView()
        case let .text(s): plain(s)
        case let .word(s): plain(Status(s).word)
        case let .people(p): HStack(spacing: 4) { Faces(p, size: 20); if p.count == 1 { plain(p[0].name) } }
        case let .labels(l): ForEach(l.prefix(6), id: \.name) { LabelChip($0) }
        case let .day(d): Meta(Day.words(d), .calendar)
        case let .moment(d): Meta(Ago.words(d), .clock)
        case let .yes(on): if on { plain(field.label) }
        case let .length(n): Meta(Ago.length(Double(n)), .clock)
        case let .done(n, all): Meta("\(n)/\(all)", .checklist)
        }
    }
    private func plain(_ s: String) -> some View { Text(s).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
}

/// A ```glql block in a description or a wiki, answered in its place as on GitLab's own pages.
struct QuestionBlock: View {
    @Environment(Session.self) private var session
    var text: String
    var place: Whereabouts
    @State private var found = Loaded<Found>()

    private var space: Space? { place.project.map { .project(ProjectID(path: $0)) } ?? place.wiki ?? place.group.map(Space.group) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title = setting("title") { Text(title).font(.headline).accessibilityAddTraits(.isHeader) }
            if !session.server.has(.glql) {
                CodeBlock(text, language: "glql")
                Meta(T.questionsOld, .infoCircle)
            } else if let found = found.value {
                if found.items.isEmpty { Text(T.widgetsQuestionNone).foregroundStyle(.secondary) }
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(found.items.enumerated()), id: \.offset) { i, item in
                        if i > 0 { Divider().padding(.leading, 40) }
                        AnswerRow(item, fields: found.fields).buttonStyle(.plain)
                    }
                }
                if found.count > found.items.count { Text(T.questionsFirst(all: String(found.count), shown: String(found.items.count))).font(.footnote).foregroundStyle(.secondary) }
            } else if let failure = found.failure {
                CodeBlock(text, language: "glql")
                Meta(failure.words, failure.icon)
            } else { Skeleton(rows: 2) }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface2, in: .rect(cornerRadius: 16, style: .continuous))
        .task(id: text) {
            guard session.server.has(.glql) else { return }
            let whole = GLQL.whole(text, in: space)
            await found.load("glql \(whole)", session) { try await $0.get(Calls.glql(whole)) }
        }
    }

    private func setting(_ name: String) -> String? {
        text.split(separator: "\n").first { $0.hasPrefix(name + ":") }.map { $0.dropFirst(name.count + 1).trimmingCharacters(in: CharacterSet(charactersIn: " \"'")) }
    }
}

/// Everything a saved question finds.
public struct QuestionScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var pages = Pages<Found.Item>()
    @State private var count: Int?
    @State private var editing = false
    @State private var asking = false
    private var first: Question
    public init(_ question: Question) { first = question }

    // it may have been changed since it was opened
    private var question: Question { session.questions.first { $0.id == first.id } ?? first }

    public var body: some View {
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(pages.items) { AnswerRow($0) }
            ListEnd(pages, retry: load) { Blank(.checks, T.widgetsQuestionNone) }
        }
        .refreshable { await load() }
        .screen(question.name)
        .navigationSubtitle(count.map { T.questionsCount(count: $0) } ?? question.glql.space?.raw ?? "")
        .toolbar {
            ToolbarItem {
                Menu {
                    Button { editing = true } label: { Label(T.commonEdit, .edit) }
                    Button { UIPasteboard.general.string = "```glql\n\(question.glql.block)\n```"; Haptics.tap(); work.notice = Notice(T.commonCopied, .copy) } label: { Label(T.questionsCopy, .copy) }
                    Divider()
                    Button(role: .destructive) { asking = true } label: { Label(T.questionsDelete, .trash) }
                } label: { Image(icon: .dots) }
                    .accessibilityLabel(T.commonMore)
            }
        }
        .confirmationDialog(T.questionsDeleteAsk, isPresented: $asking, titleVisibility: .visible) { Button(T.questionsDelete, role: .destructive) { let id = first.id; dismiss(); session.questions.removeAll { $0.id == id } } }
        .sheet(isPresented: $editing) { QuestionEditor(question) }
        .task(id: question.glql) { pages.clear(); await load() }
    }

    private func load() async {
        let block = question.glql.block
        await pages.load("glql \(block)", session) { gitlab, after in
            let found = try await gitlab.get(Calls.glql(block, after: after))
            count = found.count
            return Slice(found.items, next: found.next)
        }
    }
}

/// Makes a question or changes one, with its answer under it while it is written.
public struct QuestionEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @State private var question: Question
    @State private var found: Result<Found, Failure>?
    @State private var asked = false
    @State private var picking: Field?
    @FocusState private var focused: Bool
    private enum Field: String, Identifiable { case project, group; var id: String { rawValue } }
    private let isNew: Bool

    public init(_ question: Question? = nil) {
        isNew = question == nil
        _question = State(initialValue: question ?? Question(name: "", glql: GLQL("", sort: "updated desc")))
    }

    private struct Idea: Identifiable {
        var name: String, icon: Icon, text: String, sort: String?
        var id: String { text }
        static let all: [Idea] = [
            .init(name: T.questionsIdeaMine, icon: .userFilled, text: "type = Issue AND state = opened AND assignee = currentUser()", sort: "updated desc"),
            .init(name: T.questionsIdeaLate, icon: .alertTriangle, text: "type = Issue AND state = opened AND due < today()", sort: "due asc"),
            .init(name: T.questionsIdeaFree, icon: .circle, text: "type = Issue AND state = opened AND assignee = none", sort: "created desc"),
            .init(name: T.questionsIdeaClosed, icon: .circleCheckFilled, text: "type = Issue AND state = closed AND closed > -7d", sort: "updated desc"),
            .init(name: T.questionsIdeaReview, icon: .eye, text: "type = MergeRequest AND state = opened AND reviewer = currentUser()", sort: "updated desc"),
            .init(name: T.questionsIdeaAlone, icon: .gitPullRequest, text: "type = MergeRequest AND state = opened AND reviewer = none", sort: "created desc"),
            .init(name: T.questionsIdeaMerged, icon: .gitMerge, text: "type = MergeRequest AND state = merged AND merged > -7d", sort: "updated desc"),
            .init(name: T.questionsIdeaFailed, icon: .x, text: "type = Pipeline AND status = failed", sort: nil),
        ]
    }

    private var ready: Bool { !question.name.trimmingCharacters(in: .whitespaces).isEmpty && !question.glql.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && question.glql.space != nil }
    private var pipelines: Bool { question.glql.kind == .pipelines }

    public var body: some View {
        NavigationStack {
            Grouped {
                Section {
                    space(.project, T.pickProject, .folders, .blue)
                    space(.group, T.questionsGroup, .users, .indigo)
                } footer: { if pipelines, question.glql.space?.isGroup == true { Text(T.questionsProjectOnly) } }
                if isNew {
                    Part(T.questionsIdeas) {
                        Flow(spacing: 8) {
                            ForEach(Idea.all) { idea in
                                let on = question.glql.text == idea.text
                                Button { choose(idea) } label: { Label(idea.name, idea.icon).font(.subheadline.weight(.medium)).padding(.horizontal, 12).padding(.vertical, 8).background(on ? AnyShapeStyle(Theme.accent.opacity(0.2)) : AnyShapeStyle(Theme.surface2), in: .capsule).contentShape(.capsule) }
                                    .buttonStyle(.plain).foregroundStyle(on ? Theme.accent : .primary).accessibilityAddTraits(on ? .isSelected : [])
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section { TextField(T.questionsName, text: $question.name) }
                Section {
                    TextField("type = Issue AND state = opened", text: $question.glql.text, axis: .vertical).font(Mono.body).lineLimit(3...10).focused($focused).autocorrectionDisabled().textInputAutocapitalization(.never).keyboardType(.asciiCapable).accessibilityLabel(T.questionsText)
                    if !pipelines {
                        Picker(T.questionsSort, selection: $question.glql.sort) {
                            Text(T.questionsSortUpdated).tag(String?.some("updated desc")); Text(T.questionsSortCreated).tag(String?.some("created desc")); Text(T.questionsSortDue).tag(String?.some("due asc")); Text(T.questionsSortNone).tag(String?.none)
                        }
                    }
                } header: { Text(T.questionsText) } footer: { if let url = URL(string: "https://docs.gitlab.com/user/glql/") { Link(T.questionsDocs, destination: url).font(.footnote) } }
                answer
            }
            .screen(isNew ? T.questionsNew : T.questionsEdit)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonSave) { save() }.disabled(!ready) }
            }
            .sheet(item: $picking) { field in
                switch field {
                case .project: ProjectPicker(chosen: question.glql.space?.project?.raw) { question.glql.space = .project(ProjectID(path: $0.pathWithNamespace)); return true }
                case .group: GroupPicker(chosen: question.glql.space?.isGroup == true ? question.glql.space?.raw : nil) { question.glql.space = .group($0.fullPath); return true }
                }
            }
            .task(id: question.glql) { await ask() }
        }
    }

    private func space(_ field: Field, _ title: String, _ icon: Icon, _ color: Color) -> some View {
        let mine = question.glql.space.flatMap { $0.isGroup == (field == .group) ? $0.raw : nil }
        return Button { picking = field } label: {
            HStack { TileLabel(title, icon, color, value: mine?.split(separator: "/").last.map(String.init) ?? T.mrChoose); Image(icon: .chevronRight).font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true) }.contentShape(.rect)
        }
        .foregroundStyle(.primary)
    }

    @ViewBuilder private var answer: some View {
        switch found {
        case let .success(found)?:
            Part(T.questionsAnswer + " · " + T.questionsCount(count: found.count)) {
                ForEach(found.items.prefix(5)) { AnswerRow($0) }.allowsHitTesting(false)
                if found.items.isEmpty { Text(T.widgetsQuestionNone).foregroundStyle(.secondary) }
            }
        case let .failure(failure)?: Part(T.questionsAnswer) { Label(failure.words, failure.icon).foregroundStyle(.secondary) }
        case nil: if asked { Part(T.questionsAnswer) { Skeleton(rows: 2) } }
        }
    }

    private func choose(_ idea: Idea) {
        Haptics.tap()
        // a name the person wrote stays
        if question.name.isEmpty || Idea.all.contains(where: { $0.name == question.name }) { question.name = idea.name }
        question.glql.text = idea.text
        question.glql.sort = idea.sort
    }

    private func ask() async {
        guard question.glql.space != nil, question.glql.text.count > 5 else { found = nil; asked = false; return }
        guard (try? await Task.sleep(for: .milliseconds(500))) != nil else { return }
        asked = true
        do { found = try await .success(session.gitlab.get(Calls.glql(question.glql.block))) } catch is CancellationError {} catch { if !Task.isCancelled { found = .failure(error as? Failure ?? .offline) } }
    }

    private func save() {
        question.name = question.name.trimmingCharacters(in: .whitespaces)
        if pipelines { question.glql.sort = nil }
        if let i = session.questions.firstIndex(where: { $0.id == question.id }) { session.questions[i] = question } else { session.questions.append(question) }
        Haptics.done()
        dismiss()
    }
}

/// The saved questions in their order, for the settings and the home screen's arranging.
public struct QuestionsScreen: View {
    @Environment(Session.self) private var session
    @State private var editing: Question?
    @State private var making = false
    public init() {}
    public var body: some View {
        @Bindable var session = session
        Grouped {
            Section {
                ForEach(session.questions) { q in
                    Button { editing = q } label: { NamedRow(q.name, q.glql.space?.raw ?? "") { IconTile(.question, .cyan) } }.foregroundStyle(.primary)
                }
                .onMove { session.questions.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { session.questions.remove(atOffsets: $0) }
                Button { making = true } label: { Label(T.questionsNew, .plus) }
            } footer: { Text(T.questionsAbout) }
        }
        .screen(T.questionsTitle)
        .toolbar { if session.questions.count > 1 { ToolbarItem { EditButton() } } }
        .sheet(isPresented: $making) { QuestionEditor() }
        .sheet(item: $editing) { QuestionEditor($0) }
    }
}
