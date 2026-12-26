import Design
import Editor
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// The files that don't come together, and what to keep of each. The answer is a merge commit in the source branch.
struct ConflictsScreen: View {
    private struct Open: Identifiable { var file: Conflicts.File; var merge: Merge?; var choices: [Merge.Choice?]; var written: String?; var id: String { file.id }
        var left: Int { written != nil ? 0 : merge == nil ? 1 : choices.count { $0 == nil } }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var review: Review
    @State private var found = Loaded<Conflicts>()
    @State private var files: [Open] = []
    @State private var writing: Open?
    @State private var busy = false

    private var left: Int { files.reduce(0) { $0 + $1.left } }
    private var canResolve: Bool { session.canWrite && session.server.has(.resolveConflicts) }
    private var branches: (String, String) { (review.mr?.sourceBranch ?? "", review.mr?.targetBranch ?? "") }

    var body: some View {
        Showing(found, retry: load) { found in
            if files.isEmpty { ScrollView { empty(found).padding(.top, 80) }.background { Backdrop() } } else { list }
        }
        .screen(T.conflictsTitle)
        .navigationSubtitle(branches.0.isEmpty ? "" : "\(branches.0) → \(branches.1)")
        .toolbar { if let url = review.mr.flatMap({ URL(string: $0.webUrl) }) { ToolbarItem { Menu { Button { UIApplication.shared.open(url.appending(path: "conflicts")) } label: { Label(T.commonBrowser, .externalLink) } } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } } }
        .ownBar()
        .task { await load() }
        .sheet(item: $writing) { open in
            HandEditor(open.file.ours.split(separator: "/").last.map(String.init) ?? "", text: open.file.text ?? "", path: open.file.ours) { text in
                if let i = files.firstIndex(where: { $0.id == open.id }) {
                    if Merge.isMarked(text) { work.notice = Notice(T.conflictsMarksLeft, .alertTriangle, .bad) } else { files[i].written = text }
                }
            }
        }
    }

    @ViewBuilder private func empty(_ found: Conflicts) -> some View {
        switch found.status {
        case "no_conflicts": Blank(.circleCheck, T.conflictsNone)
        case "no_push_access": Blank(.lock, T.mrHasConflicts, T.conflictsNoPush)
        case "unchecked": Blank(.hourglass, T.conflictsUnchecked) { Button(T.commonRetry) { Task { await load() } }.softButton() }
        default: Blank(.conflict, T.mrHasConflicts, T.conflictsElsewhere)
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 32) {
                ForEach($files) { $open in
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(open.file.ours).font(.headline).lineLimit(2).truncationMode(.head)
                            Spacer()
                            if open.file.text != nil, canResolve { Button(T.conflictsHand) { writing = open }.softButton(.small) }
                        }
                        .padding(.horizontal, 20).padding(.bottom, 8)
                        if open.written != nil {
                            HStack { Label(T.conflictsWritten, .circleCheckFilled).foregroundStyle(Theme.ok); Spacer(); Button(T.conflictsAgain) { open.written = nil }.softButton(.small) }.padding(.horizontal, 20)
                        } else if let merge = open.merge {
                            MergePicker(merge, path: open.file.ours, mine: branches.0, theirs: branches.1, choices: $open.choices).disabled(!canResolve)
                        } else { Text(T.fileBinary).foregroundStyle(.secondary).padding(.horizontal, 20) }
                    }
                }
            }
            .padding(.vertical, 16)
            .page(1100)
        }
        .background(Color(uiColor: .systemBackground))
        .safeAreaInset(edge: .bottom) {
            SwiftUI.Group {
                if canResolve {
                    Button(action: send) { SwiftUI.Group { if busy { ProgressView().tint(.white) } else { Text(left == 0 ? T.conflictsCommit : T.conflictsLeft(count: left)).contentTransition(.numericText()) } }.frame(maxWidth: .infinity) }
                        .buttonStyle(.glassProminent).tint(Theme.accent).disabled(left > 0 || busy)
                } else {
                    Button { if let url = review.mr.flatMap({ URL(string: $0.webUrl) }) { UIApplication.shared.open(url.appending(path: "conflicts")) } } label: { Text(T.conflictsBrowser).frame(maxWidth: .infinity) }.buttonStyle(.glass)
                }
            }
            .controlSize(.large).fontWeight(.semibold).padding(.horizontal, 20).padding(.bottom, 8).frame(maxWidth: 560)
        }
    }

    private func load() async {
        let (review, session) = (review, session)
        await found.load("conflicts \(review.project.raw)!\(review.iid)", session) { try await $0.conflicts(session.path(of: review.project), review.iid) }
        guard let conflicts = found.value else { return }
        files = conflicts.files.map { file in
            let merge = file.text.map(Merge.init(marked:))
            return Open(file: file, merge: merge, choices: Array(repeating: nil, count: merge?.conflicts ?? 0))
        }
    }

    private func send() {
        busy = true
        Task {
            let (review, session) = (review, session)
            let answers: [(Conflicts.File, Conflicts.Answer)] = files.map { open in
                // whole sides go by their numbers; anything else as the text it makes
                if open.written == nil, let places = open.file.places, places.count == open.choices.count, !open.choices.contains(.both) {
                    return (open.file, .sides(zip(places, open.choices).map { ($0.id, $1 == .mine) }))
                }
                return (open.file, .text(open.written ?? open.merge?.text(open.choices) ?? ""))
            }
            if await work.act(T.conflictsDone, { try await session.gitlab.resolve(session.path(of: review.project), review.iid, answers, message: nil) }) {
                session.changes += 1
                await review.load()
                dismiss()
            }
            busy = false
        }
    }
}
