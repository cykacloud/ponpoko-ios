import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

public struct BranchesScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(Router.self) private var router
    var project: ProjectID
    @State private var pages = Pages<Branch>()
    @State private var search = ""
    @State private var making: Start?
    @State private var deleting: Branch?
    private struct Start: Identifiable { var id: String }
    public init(_ project: ProjectID) { self.project = project }

    private var main: String { pages.items.first { $0.default == true }?.name ?? "main" }

    public var body: some View {
        Grouped {
            ForEach(pages.items) { b in
                NavigationLink(value: Place.tree(project, ref: b.name, path: "")) { row(b) }
                    .contextMenu { actions(b) }
                    .swipeActions {
                        if session.canWrite, b.default != true, b.protected != true { Button(role: .destructive) { deleting = b } label: { Label(T.commonDelete, .trash) } }
                    }
                    .accessibilityElement(children: .combine)
            }
            ListEnd(pages, retry: load) { Blank(.gitBranch, T.searchNothing) }
        }
        .refreshable { await load() }
        .finds($search)
        .screen(T.projectBranches)
        .toolbar { if session.canWrite { ToolbarItem { Button { making = Start(id: main) } label: { Image(icon: .plus) }.accessibilityLabel(T.branchNew) } } }
        .sheet(item: $making) { from in NewBranch(project: project, from: from.id) { await load() } }
        .confirmationDialog(T.branchDeleteAsk(name: deleting?.name ?? ""), isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } }, titleVisibility: .visible, presenting: deleting) { b in
            Button(T.commonDelete, role: .destructive) { delete(b) }
        } message: { b in if b.merged != true { Text(T.branchNotMerged) } }
        .task(id: Key(search: search, changes: session.changes)) { if !search.isEmpty { guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return } }; await load() }
    }
    private struct Key: Hashable { var search: String; var changes: Int }

    private func row(_ b: Branch) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(b.name).lineLimit(2).truncationMode(.middle)
                Spacer(minLength: 0)
                if b.protected == true { Image(icon: .lock).imageScale(.small).foregroundStyle(.secondary).accessibilityLabel(T.branchProtected) }
                if b.default == true { Pill(T.branchDefault, color: Theme.accent) } else if b.merged == true { Pill(T.stateMerged, color: Theme.merged) }
            }
            if let c = b.commit { Text([c.title, c.authoredDate.map { Ago.words($0) }].compactMap(\.self).joined(separator: " · ")).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
        }
    }

    @ViewBuilder private func actions(_ b: Branch) -> some View {
        Button { UIPasteboard.general.string = b.name; Haptics.tap() } label: { Label(T.branchCopy, .copy) }
        Button { router.open(.commits(project, ref: b.name)) } label: { Label(T.projectCommits, .history) }
        if b.name != main { Button { router.open(.compare(project, from: main, to: b.name)) } label: { Label(T.branchCompare(name: main), .compare) } }
        if session.canWrite {
            Button { making = Start(id: b.name) } label: { Label(T.branchFrom, .gitBranch) }
            if b.default != true, b.protected != true { Button(role: .destructive) { deleting = b } label: { Label(T.commonDelete, .trash) } }
        }
    }

    private func delete(_ b: Branch) {
        Task {
            let (project, gitlab) = (project, session.gitlab)
            if await work.act(nil, { _ = try await gitlab.run(Calls.deleteBranch(project, b.name)) }) { withAnimation { pages.items.removeAll { $0.id == b.id } } }
        }
    }

    private func load() async {
        let (project, search) = (project, search)
        await pages.load(search.isEmpty ? "branches \(project.raw)" : nil, session) { try await Slice($0.page(Calls.branches(project, search: search.isEmpty ? nil : search), Int($1 ?? "1") ?? 1)) }
    }
}

struct NewBranch: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    @State var from: String
    var done: () async -> Void
    @State private var name = ""
    @State private var choosing = false
    @State private var busy = false
    @FocusState private var typing: Bool

    init(project: ProjectID, from: String, done: @escaping () async -> Void) { self.project = project; _from = State(initialValue: from); self.done = done }

    var body: some View {
        NavigationStack {
            Grouped {
                TextField(T.branchName, text: $name).textInputAutocapitalization(.never).autocorrectionDisabled().focused($typing).onSubmit(make)
                    .onChange(of: name) { let clean = Self.clean(name); if clean != name { name = clean } }
                Button { choosing = true } label: { LabeledContent(T.branchSource) { HStack(spacing: 4) { Text(from).lineLimit(1).truncationMode(.middle); Image(icon: .chevronUpDown).imageScale(.small) } } }.foregroundStyle(.primary)
            }
            .screen(T.branchNew)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonDone, busy: busy, action: make).disabled(name.isEmpty) }
            }
            .sheet(isPresented: $choosing) { BranchPicker(T.branchSource, project: project, chosen: from, withTags: true) { from = $0 } }
        }
        .presentationDetents([.medium])
        .onAppear { typing = true }
    }

    /// Git takes no spaces in a name, and a phone's keyboard gives them all the time.
    static func clean(_ name: String) -> String { name.replacing(" ", with: "-").filter { !"~^:?*[\\".contains($0) } }

    private func make() {
        guard !name.isEmpty, !busy else { return }
        busy = true
        Task {
            let (project, name, from, gitlab) = (project, name, from, session.gitlab)
            if await work.act(T.branchMade, { _ = try await gitlab.get(Calls.createBranch(project, name, from: from)) }) { await done(); dismiss() }
            busy = false
        }
    }
}

public struct TagsScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @Environment(Router.self) private var router
    var project: ProjectID
    @State private var pages = Pages<Tag>()
    @State private var search = ""
    @State private var making = false
    @State private var deleting: Tag?
    public init(_ project: ProjectID) { self.project = project }

    public var body: some View {
        Grouped {
            ForEach(pages.items) { tag in
                NavigationLink(value: Place.tree(project, ref: tag.name, path: "")) { row(tag) }
                    .contextMenu {
                        Button { UIPasteboard.general.string = tag.name; Haptics.tap() } label: { Label(T.tagCopy, .copy) }
                        Button { router.open(.commits(project, ref: tag.name)) } label: { Label(T.projectCommits, .history) }
                        if let i = pages.items.firstIndex(of: tag), i + 1 < pages.items.count { Button { router.open(.compare(project, from: pages.items[i + 1].name, to: tag.name)) } label: { Label(T.branchCompare(name: pages.items[i + 1].name), .compare) } }
                        if session.canWrite, tag.protected != true { Button(role: .destructive) { deleting = tag } label: { Label(T.commonDelete, .trash) } }
                    }
                    .swipeActions { if session.canWrite, tag.protected != true { Button(role: .destructive) { deleting = tag } label: { Label(T.commonDelete, .trash) } } }
                    .accessibilityElement(children: .combine)
            }
            ListEnd(pages, retry: load) { Blank(.tag, search.isEmpty ? T.tagsEmpty : T.searchNothing) }
        }
        .refreshable { await load() }
        .finds($search)
        .screen(T.projectTags)
        .toolbar { if session.canWrite { ToolbarItem { Button { making = true } label: { Image(icon: .plus) }.accessibilityLabel(T.tagNew) } } }
        .sheet(isPresented: $making) { NewTag(project: project) { await load() } }
        .confirmationDialog(T.tagDeleteAsk(name: deleting?.name ?? ""), isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } }, titleVisibility: .visible, presenting: deleting) { tag in
            Button(T.commonDelete, role: .destructive) {
                Task {
                    let (project, gitlab) = (project, session.gitlab)
                    if await work.act(nil, { _ = try await gitlab.run(Calls.deleteTag(project, tag.name)) }) { withAnimation { pages.items.removeAll { $0.id == tag.id } } }
                }
            }
        }
        .task(id: search) { if !search.isEmpty { guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return } }; await load() }
    }

    private func row(_ tag: Tag) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(tag.name).font(.headline).lineLimit(1)
                if tag.protected == true { Image(icon: .lock).imageScale(.small).foregroundStyle(.secondary).accessibilityLabel(T.branchProtected) }
                Spacer(minLength: 0)
                if let date = tag.createdAt ?? tag.commit?.createdAt { Text(Ago.words(date)).font(.subheadline).foregroundStyle(.secondary) }
            }
            let text = tag.message.flatMap { $0.isEmpty ? nil : $0 } ?? tag.commit?.title ?? ""
            if !text.isEmpty { Text(text).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
        }
    }

    private func load() async {
        let (project, search) = (project, search)
        await pages.load(search.isEmpty ? "tags \(project.raw)" : nil, session) { try await Slice($0.page(Calls.tags(project, search: search.isEmpty ? nil : search), Int($1 ?? "1") ?? 1)) }
    }
}

private struct NewTag: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var done: () async -> Void
    @State private var name = ""
    @State private var message = ""
    @State private var at: String?
    @State private var choosing = false
    @State private var busy = false
    @FocusState private var typing: Bool

    init(project: ProjectID, done: @escaping () async -> Void) { self.project = project; self.done = done }

    var body: some View {
        NavigationStack {
            Grouped {
                Section {
                    TextField(T.tagName, text: $name).textInputAutocapitalization(.never).autocorrectionDisabled().focused($typing).onChange(of: name) { let clean = NewBranch.clean(name); if clean != name { name = clean } }
                    Button { choosing = true } label: { LabeledContent(T.tagAt) { HStack(spacing: 4) { Text(at ?? "").lineLimit(1).truncationMode(.middle); Image(icon: .chevronUpDown).imageScale(.small) } } }.foregroundStyle(.primary)
                }
                Section { TextField(T.tagMessage, text: $message, axis: .vertical).lineLimit(3...8) }
            }
            .screen(T.tagNew)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commonDone, busy: busy, action: make).disabled(name.isEmpty || at == nil) }
            }
            .sheet(isPresented: $choosing) { BranchPicker(T.tagAt, project: project, chosen: at) { at = $0 } }
            .task { if at == nil { at = (try? await session.gitlab.get(Calls.project(project)).defaultBranch) ?? "main" } }
        }
        .presentationDetents([.medium, .large])
        .onAppear { typing = true }
    }

    private func make() {
        guard let at, !name.isEmpty, !busy else { return }
        busy = true
        Task {
            let (project, name, message, gitlab) = (project, name, message, session.gitlab)
            if await work.act(T.tagMade, { _ = try await gitlab.run(Calls.createTag(project, name, at: at, message: message.isEmpty ? nil : message)) }) { await done(); dismiss() }
            busy = false
        }
    }
}

/// What one branch has and another hasn't.
public struct CompareScreen: View {
    private enum Part: Hashable { case commits, changes }
    private enum Side: String, Identifiable { case from, to; var id: String { rawValue } }
    @Environment(Session.self) private var session
    var project: ProjectID
    @State private var from: String?
    @State private var to: String?
    @State private var found = Loaded<Comparison>()
    @State private var part = Part.commits
    @State private var choosing: Side?
    /// The commit both grew from: what is compared with the second one.
    @State private var root: String?

    public init(_ project: ProjectID, from: String?, to: String?) { self.project = project; _from = State(initialValue: from); _to = State(initialValue: to) }

    public var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                sides.padding(16)
                if let c = found.value {
                    if c.commits.isEmpty, c.diffs.isEmpty { Blank(.compare, T.compareSame).padding(.top, 40) } else {
                        Segments($part, [(.commits, T.compareCommits(count: c.commits.count)), (.changes, T.compareFiles(count: c.diffs.count))]).padding(.bottom, 16).frame(maxWidth: .infinity)
                        if part == .commits {
                            VStack(spacing: 0) {
                                ForEach(c.commits.reversed()) { commit in
                                    CommitRow(commit, project: project).buttonStyle(.plain).padding(.horizontal, 16).padding(.vertical, 12)
                                    if commit.id != c.commits.first?.id { Divider().padding(.leading, 60) }
                                }
                            }
                            .background(Theme.surface, in: .rect(cornerRadius: 24, style: .continuous)).padding(.horizontal, 16)
                        } else { DiffList(c.diffs).environment(\.versions, Versions(project, old: root ?? from, new: to)) }
                    }
                } else if let failure = found.failure, !found.busy { Trouble(failure, retry: load).padding(.top, 40) } else if from != nil, to != nil { ProgressView().controlSize(.large).frame(maxWidth: .infinity).padding(60) }
            }
            .padding(.bottom, 24)
            .page(1100)
        }
        .splitsDiff()
        .background { Backdrop() }
        .screen(T.compareTitle)
        .sheet(item: $choosing) { side in BranchPicker(side == .from ? T.compareBase : T.compareHead, project: project, chosen: side == .from ? from : to, withTags: true) { if side == .from { from = $0 } else { to = $0 } } }
        .task(id: [from, to]) { await load() }
    }

    private var sides: some View {
        HStack(spacing: 12) {
            VStack(spacing: 0) {
                side(T.compareBase, from, .from)
                Divider().padding(.leading, 16)
                side(T.compareHead, to, .to)
            }
            Button { Haptics.tap(); withAnimation(.snappy) { (from, to) = (to, from) } } label: { Image(icon: .compare).font(.body.weight(.medium)).rotationEffect(.degrees(90)).reach() }
                .buttonStyle(.plain).foregroundStyle(Theme.accent).accessibilityLabel(T.compareSwap).padding(.trailing, 8)
        }
        .background(Theme.surface, in: .rect(cornerRadius: 24, style: .continuous))
    }

    private func side(_ title: String, _ name: String?, _ side: Side) -> some View {
        Button { choosing = side } label: {
            HStack { Text(title).foregroundStyle(.secondary); Spacer(minLength: 12); Text(name ?? T.mrChoose).foregroundStyle(name == nil ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.primary)).lineLimit(1).truncationMode(.middle) }.padding(.horizontal, 16).frame(minHeight: 48).contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func load() async {
        if from == nil || to == nil {
            let main = try? await session.gitlab.get(Calls.project(project)).defaultBranch
            if from == nil, main != to { from = main; if to != nil { return } }
        }
        guard let from, let to else { return }
        found.value = nil
        let project = project
        await found.load("compare \(project.raw) \(from) \(to)", session) { try await $0.get(Calls.compare(project, from: from, to: to)) }
        root = try? await session.gitlab.get(Calls.root(project, of: from, and: to)).id
    }
}
