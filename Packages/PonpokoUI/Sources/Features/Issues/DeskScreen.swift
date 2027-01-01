import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// What people without an account have written to the project by email. Each letter is an issue, and an answer under it is a letter back.
public struct DeskScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    @State private var pages = Pages<Issue>()
    @State private var home = Loaded<Project>()
    @State private var state = "opened"
    @State private var search = ""
    @State private var asked = ""

    public init(_ project: ProjectID) { self.project = project }
    private nonisolated struct Key: Hashable { var state: String; var asked: String; var changes: Int }

    public var body: some View {
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            if let address = home.value?.serviceDeskAddress, asked.isEmpty {
                Button { UIPasteboard.general.string = address; work.notice = Notice(T.deskCopied, .copy) } label: {
                    HStack(spacing: 12) {
                        IconTile(.mail, .teal)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(T.deskAddress).font(.subheadline).foregroundStyle(.secondary)
                            Text(address).font(Mono.footnote).foregroundStyle(.primary).lineLimit(2).truncationMode(.middle)
                        }
                        Spacer(minLength: 0)
                        Image(icon: .copy).foregroundStyle(Theme.accent)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityHint(T.commonCopy)
            }
            ForEach(pages.items) { LetterRow(issue: $0) }
            ListEnd(pages, retry: load) { if asked.isEmpty { Blank(.desk, T.deskEmpty, T.deskEmptyText) } else { Blank(.desk, T.searchNothing) } }
        }
        .refreshable { await load() }
        .looks(for: $search, prompt: T.deskSearch, $asked)
        .topBar { Segments($state, [("opened", T.reviewsOpen), ("closed", T.reviewsClosed), ("all", T.commonAll)]) }
        .screen(T.deskTitle)
        .task(id: Key(state: state, asked: asked, changes: session.changes)) { pages.clear(); await load() }
    }

    private func load() async {
        let (project, state, asked) = (project, state, asked)
        async let address: Void = home.load("desk \(project.raw)", session) { try await $0.get(Calls.project(project)) }
        await pages.load(asked.isEmpty ? "letters \(project.raw) \(state)" : nil, session) { try await Slice($0.page(Calls.letters(in: project, state: state, search: asked), Int($1 ?? "1") ?? 1)) }
        await address
    }
}

/// A letter: who has written and about what, and whether anybody has taken it up.
private struct LetterRow: View {
    var issue: Issue
    var body: some View {
        let open = issue.state == "opened", from = issue.serviceDeskReplyTo ?? issue.author?.name ?? "#\(issue.iid)"
        PlaceLink(.issue(ProjectID(path: issue.path), issue.iid), web: URL(string: issue.webUrl)) {
            FeedRow(issue.title, over: from, date: issue.updatedAt ?? issue.createdAt, text: issue.description, dim: !open) { Avatar(from, nil, size: 40) } foot: {
                HStack(alignment: .bottom, spacing: 8) {
                    Flow(spacing: 8) {
                        Meta("#\(issue.iid)", open ? .circleDot : .circleCheckFilled)
                        if let n = issue.userNotesCount, n > 0 { Meta(String(n), .message) } else if open { Mark(T.deskUnanswered, .clock, Theme.warn) }
                        ForEach((issue.labels ?? []).prefix(3), id: \.name) { LabelChip($0) }
                    }
                    if let people = issue.assignees, !people.isEmpty { Spacer(minLength: 0); Faces(people, size: 22) }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
