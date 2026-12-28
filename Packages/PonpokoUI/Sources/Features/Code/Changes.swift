import Design
import Editor
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts
import Vault

/// What is changed and not committed: by branch when there are several, then the commit itself.
public struct ChangesSheet: View {
    @Environment(Session.self) private var session
    private let one: ChangeSet?
    var opened: ((Place) -> Void)?

    /// Without a set it shows whatever there is.
    public init(_ set: ChangeSet? = nil, opened: ((Place) -> Void)? = nil) { one = set; self.opened = opened }

    public var body: some View {
        NavigationStack {
            SwiftUI.Group {
                if let set = one ?? (session.desk.sets.count == 1 ? session.desk.sets.first : nil) { CommitForm(id: set.id, project: set.project, branch: set.branch, opened: opened) } else {
                    Grouped {
                        ForEach(session.desk.sets) { set in
                            NavigationLink { CommitForm(id: set.id, project: set.project, branch: set.branch, opened: opened) } label: {
                                NamedRow(set.project.split(separator: "/").last.map(String.init) ?? set.project, set.branch) { IconDisc(.gitBranch, Theme.accent, size: 36) } trail: { Text(set.files.count.formatted()).foregroundStyle(.secondary) }
                            }
                            .swipeActions { Button(role: .destructive) { withAnimation { session.desk.drop(set) } } label: { Label(T.changesDiscard, .trash) } }
                        }
                        if session.desk.sets.isEmpty { Blank(.fileDiff, T.changesNone) }
                    }
                    .screen(T.changesTitle)
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
    }
}

private struct CommitForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(Router.self) private var router: Router?
    var id: String
    var project: String
    var branch: String
    var opened: ((Place) -> Void)?

    @State private var message = ""
    @State private var newBranch = false
    @State private var name = ""
    @State private var opensRequest = true
    @State private var closed: Bool?
    @State private var lint: Lint?
    @State private var committing: Committing?
    @State private var merging = false
    @State private var asksDiscard = false
    /// How messages are written here, for the one to be suggested.
    @State private var recent: [String] = []
    @FocusState private var typing: Bool

    private var set: ChangeSet { session.desk.set(project, branch) }
    private var target: String { newBranch ? name : branch }

    var body: some View {
        let set = set
        Grouped {
            Section {
                TextField(set.suggestion, text: $message, axis: .vertical).lineLimit(2...10).focused($typing).accessibilityLabel(T.commitMessage)
            } header: { HStack { Text(T.commitMessage); Spacer(); SuggestButton($message) { .commit(set.files.map { f in (f.kind == .moved ? "\(f.was ?? "") → \(f.path)" : f.path, f.patch) }, like: recent) } } }
            Section {
                Toggle(T.commitNewBranch, isOn: $newBranch.animation()).disabled(closed == true)
                if newBranch {
                    TextField(T.branchName, text: $name).textInputAutocapitalization(.never).autocorrectionDisabled().onChange(of: name) { let clean = NewBranch.clean(name); if clean != name { name = clean } }
                    Toggle(T.commitOpensRequest, isOn: $opensRequest)
                } else { LabeledContent(T.commitBranch) { Text(branch).lineLimit(1).truncationMode(.middle) } }
            } footer: { if closed == true { Text(T.commitClosed(branch: branch)) } }
            if let lint, !lint.valid || !lint.warnings.isEmpty {
                Section {
                    ForEach(lint.errors + lint.warnings, id: \.self) { text in Label { Text(text).font(.subheadline) } icon: { Image(icon: lint.errors.contains(text) ? .circleXFilled : .alertTriangle).foregroundStyle(lint.errors.contains(text) ? Theme.bad : Theme.warn) } }
                } header: { Text(T.commitLint) }
            }
            Section {
                ForEach(set.files) { file in
                    NavigationLink { FileChangeScreen(file: file, discard: { discard(file) }) } label: { row(file) }
                        .swipeActions { Button(role: .destructive) { discard(file) } label: { Label(T.fileRevert, .undo) } }
                }
            } header: { Text(T.changesCount(count: set.files.count)) }
            Section { Button(T.changesDiscard, role: .destructive) { asksDiscard = true }.frame(maxWidth: .infinity) }
                .confirmationDialog(T.changesDiscardAsk, isPresented: $asksDiscard, titleVisibility: .visible) { Button(T.changesDiscard, role: .destructive) { session.desk.drop(set); dismiss() } }
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: commit) { SwiftUI.Group { if committing?.busy == true { ProgressView().tint(.white) } else { Text(newBranch ? T.commitTo(branch: name.isEmpty ? "…" : name) : T.commitTo(branch: branch)).lineLimit(2).truncationMode(.middle) } }.frame(maxWidth: .infinity) }
                .buttonStyle(.glassProminent).controlSize(.large).tint(Theme.accent).fontWeight(.semibold)
                .disabled(committing?.busy == true || target.isEmpty || set.isEmpty)
                .padding(.horizontal, 20).padding(.bottom, 8).frame(maxWidth: 560)
        }
        .screen(T.commitTitle)
        .navigationSubtitle(project.split(separator: "/").last.map(String.init) ?? project)
        .navigationDestination(isPresented: $merging) { if let committing { ClashScreen(committing: committing, branch: branch) { merging = false; _ = committing.settle(self.set); commit() } } }
        .task { await prepare() }
        .task(id: set.files.first { $0.path == ".gitlab-ci.yml" }?.after) {
            guard let text = set.files.first(where: { $0.path == ".gitlab-ci.yml" && !$0.gone })?.after else { lint = nil; return }
            lint = try? await session.gitlab.get(Calls.lint(ProjectID(path: project), text))
        }
        .onChange(of: message) { session.desk.change(project, branch) { $0.message = message } }
        .onChange(of: set.isEmpty) { if set.isEmpty, committing?.busy != true { dismiss() } }
    }

    private func row(_ file: FileChange) -> some View {
        HStack(spacing: 12) {
            ChangeMark(file.kind)
            VStack(alignment: .leading, spacing: 2) {
                Text(file.name).lineLimit(1).truncationMode(.middle)
                let folder = file.path.dropLast(file.name.count).dropLast()
                if file.kind == .moved { Text(T.changeFrom(path: file.was ?? "")).font(.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head) } else if !folder.isEmpty { Text(folder).font(.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head) }
            }
            Spacer(minLength: 0)
            Amount(file: file)
        }
        .accessibilityElement(children: .combine)
    }

    private func discard(_ file: FileChange) { withAnimation { session.desk.change(project, branch) { $0.drop(file) } } }

    private func prepare() async {
        message = set.message
        if name.isEmpty { name = "\(session.me.username)-patch-\(Int.random(in: 100...999))" }
        // a protected branch takes no commits from most people
        if let b = try? await session.gitlab.get(Calls.branch(ProjectID(path: project), branch)), b.canPush == false { closed = true; withAnimation { newBranch = true } }
        if work.thinks { recent = (try? await session.gitlab.page(Calls.commits(ProjectID(path: project), ref: branch), 1, size: 5).items.map(\.headline)) ?? [] }
    }

    private func commit() {
        let set = set, committing = committing ?? Committing(session)
        self.committing = committing
        typing = false
        let words = message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? set.suggestion : message.trimmingCharacters(in: .whitespacesAndNewlines)
        let (target, asks) = (target, newBranch && opensRequest)
        Task {
            var place: Place?
            let done = await work.act {
                guard let commit = try await committing.commit(set, message: words, to: target) else { return }
                let project = ProjectID(path: set.project)
                if asks, commit.id != Commit.empty.id {
                    let main = (try? await session.gitlab.get(Calls.project(project)).defaultBranch) ?? set.branch
                    let title = words.split(separator: "\n").first.map(String.init) ?? words
                    let mr = try await session.gitlab.get(Calls.createMergeRequest(project, from: target, to: set.branch.isEmpty ? main : set.branch, title: title, description: words.split(separator: "\n").dropFirst().joined(separator: "\n")))
                    place = .mergeRequest(project, mr.iid)
                }
            }
            guard done else { return }
            if !committing.clashes.isEmpty { merging = true; return }
            work.notice = Notice(place == nil ? T.commitDone : T.mrCreated, .check, .good)
            dismiss()
            if let place { if let opened { opened(place) } else { router?.open(place) } }
        }
    }
}

/// How much a file changed. Worked out off the main thread: a file may be long.
private extension FileChange {
    /// As `git diff` would have it.
    var patch: String {
        if gone { return "(deleted)" }
        return Diff(from: before ?? "", to: after ?? before ?? "").hunks.flatMap(\.lines).map { ($0.kind == .added ? "+" : $0.kind == .removed ? "-" : " ") + $0.text }.joined(separator: "\n")
    }
}

private struct Amount: View {
    var file: FileChange
    @State private var amount: (Int, Int)?
    var body: some View {
        ZStack { if let amount, amount.0 + amount.1 > 0 { Changes(amount.0, amount.1) } }
            .task(id: file) { amount = await Self.count(file.before ?? "", file.gone ? "" : file.after ?? file.before ?? "") }
    }
    @concurrent private static func count(_ old: String, _ new: String) async -> (Int, Int) { let d = Diff(from: old, to: new); return (d.added, d.removed) }
}

/// One file before and after, before anybody else sees it.
private struct FileChangeScreen: View {
    @Environment(\.dismiss) private var dismiss
    var file: FileChange
    var discard: () -> Void
    @State private var painted: PaintedFile?
    @State private var folded = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                if let painted { DiffFileView(painted, folded: $folded) } else { ProgressView().frame(maxWidth: .infinity).padding(60) }
            }
            .page(1100)
        }
        .splitsDiff()
        .background(Color(uiColor: .systemBackground))
        .screen(file.name)
        .toolbar { ToolbarItem { Button(role: .destructive) { discard(); dismiss() } label: { Image(icon: .undo) }.accessibilityLabel(T.fileRevert) } }
        .task { painted = await PaintedFile.paint(old: file.was, new: file.path, from: file.before ?? "", to: file.gone ? "" : file.after ?? file.before ?? "", theme: Look.shared.code) }
    }
}

/// Files that somebody else changed in the same places while they were changed here.
private struct ClashScreen: View {
    @Bindable var committing: Committing
    var branch: String
    var done: () -> Void
    @State private var writing: Committing.Clash?

    private var left: Int { committing.clashes.reduce(0) { $0 + $1.left } }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                Text(T.conflictsWhile).font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 20)
                ForEach($committing.clashes) { $clash in
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text(clash.file.path).font(.headline).lineLimit(2).truncationMode(.head)
                            Spacer()
                            if clash.merge != nil { Button(T.conflictsHand) { writing = clash }.softButton(.small) }
                        }
                        .padding(.horizontal, 20).padding(.bottom, 8)
                        if let written = clash.written {
                            HStack { Label(T.conflictsWritten, .circleCheckFilled).foregroundStyle(Theme.ok); Spacer(); Button(T.conflictsAgain) { clash.written = nil }.softButton(.small) }.padding(.horizontal, 20).id(written.count)
                        } else if let merge = clash.merge { MergePicker(merge, path: clash.file.path, mine: T.conflictsMine, theirs: T.conflictsTheirs(branch: branch), choices: $clash.choices) } else {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(clash.file.gone ? T.conflictsTheyChanged : T.conflictsTheyDeleted).font(.subheadline).foregroundStyle(.secondary)
                                Picker("", selection: $clash.stays) { Text(T.conflictsKeep).tag(Bool?.some(true)); Text(T.conflictsDelete).tag(Bool?.some(false)) }.pickerStyle(.segmented)
                            }
                            .padding(.horizontal, 20)
                        }
                    }
                }
            }
            .padding(.vertical, 16)
            .page(1100)
        }
        .background(Color(uiColor: .systemBackground))
        .screen(T.conflictsTitle)
        .safeAreaInset(edge: .bottom) {
            Button(action: done) { Text(left == 0 ? T.commitTitle : T.conflictsLeft(count: left)).frame(maxWidth: .infinity) }
                .buttonStyle(.glassProminent).controlSize(.large).tint(Theme.accent).fontWeight(.semibold).disabled(left > 0).padding(.horizontal, 20).padding(.bottom, 8).frame(maxWidth: 560)
        }
        .sheet(item: $writing) { clash in
            HandEditor(clash.file.name, text: clash.merge?.marked(mine: T.conflictsMine, theirs: branch) ?? "", path: clash.file.path) { text in
                if let i = committing.clashes.firstIndex(where: { $0.id == clash.id }), !Merge.isMarked(text) { committing.clashes[i].written = text }
            }
        }
    }
}
