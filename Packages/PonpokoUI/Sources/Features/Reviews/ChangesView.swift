import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts
import Vault

/// The files of a merge request, with threads under their lines. A tap on a line starts one.
struct ChangesView: View {
    @Environment(Session.self) private var session
    @Environment(\.dynamicTypeSize) private var type
    var review: Review
    @Binding var sheet: MergeRequestSheet?
    @State private var listing = false

    private struct Key: Hashable { var files: [String]; var theme: String }
    private struct Moment: Hashable { var sha: String?; var word: Date? }
    private var canTalk: Bool { session.canWrite && review.mr?.state == "opened" }

    var body: some View {
        let theme = Look.shared.code
        let threads = review.hanging, drafts = review.hangingDrafts, unsent = review.hangingUnsent
        let hangs = Set(threads.keys).union(drafts.keys).union(unsent.keys)
        let news = review.since.value ?? nil, since = review.showsSince && news != nil
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                    if news != nil {
                        Segments(Binding { review.showsSince } set: { review.showsSince = $0 }, [(false, T.mrAllChanges), (true, T.mrSince)]).padding(.bottom, 12)
                    }
                    if since, let painted = review.paintedSince {
                        if let word = review.lastWord { Text(T.mrSinceText(time: Ago.words(word))).font(.footnote).foregroundStyle(Theme.text2).padding(.horizontal, 16).padding(.bottom, 10) }
                        if painted.isEmpty { Blank(.gitMerge, T.mrSinceNone).padding(.top, 40) }
                        ForEach(painted) { file in
                            // where its lines stand in the whole change, for comments
                            let places = places(file, hangs)
                            DiffFileView(file, folded: Binding { review.folded["since " + file.id] ?? file.startsFolded } set: { review.folded["since " + file.id] = $0 }, hangs: Set(places.keys), tap: canTalk ? { line in
                                if let key = review.spot(file.file, line.new) { sheet = .line(file.file, old: key.old, new: key.new) } else { Haptics.failed() }
                            } : nil) { EmptyView() } under: { key in if let key = places[key] { under(key, threads, drafts, unsent) } }
                        }
                    } else if let painted = review.painted {
                        summary(painted)
                        ForEach(painted) { file in
                            DiffFileView(file, folded: Binding { review.folded[file.id] ?? (file.startsFolded || review.isSeen(file.file)) } set: { review.folded[file.id] = $0 },
                                         hangs: hangs, tap: canTalk ? { line in sheet = .line(file.file, old: line.old, new: line.new) } : nil) {
                                seen(file.file)
                            } under: { key in
                                under(key, threads, drafts, unsent)
                            }
                            .environment(\.versions, Versions(review.project, old: review.mr?.diffRefs?.baseSha, new: review.mr?.diffRefs?.headSha))
                            .id(file.id)
                        }
                    } else if let failure = review.files.failure, !review.files.busy { Trouble(failure, retry: review.loadFiles).padding(.top, 60) } else {
                        ProgressView().controlSize(.large).frame(maxWidth: .infinity).padding(.top, 120)
                    }
                }
                .padding(.bottom, 24)
            }
            .refreshable { await review.loadFiles(); await review.loadSince() }
            .splitsDiff()
            .sheet(isPresented: $listing) {
                FileList(review: review) { id in
                    listing = false
                    review.folded[id] = false
                    withAnimation { proxy.scrollTo(id, anchor: .top) }
                }
            }
        }
        .task(id: review.mr?.sha) { await review.loadFiles() }
        .task(id: Moment(sha: review.mr?.sha, word: review.lastWord)) { await review.loadSince() }
        .task(id: Key(files: ((review.since.value ?? nil) ?? []).map { $0.id + String($0.diff.count) }, theme: theme.key)) { await review.paintSince(theme) }
        .task(id: Key(files: (review.files.value ?? []).map { $0.id + String($0.diff.count) }, theme: theme.key)) { await review.paint(theme) }
    }

    private func under(_ key: LineKey, _ threads: [LineKey: [Discussion]], _ drafts: [LineKey: [DraftNote]], _ unsent: [LineKey: [Letter]]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(threads[key] ?? []) { ThreadView($0, in: review.talk, place: review.place, showsLine: false) }
            ForEach(drafts[key] ?? []) { DraftView(draft: $0, review: review) }
            ForEach(unsent[key] ?? []) { UnsentView(letter: $0, place: review.place) }
        }
        .padding(13)
    }

    /// Lines of the newer change that something hangs on, by what they are in the whole one.
    private func places(_ file: PaintedFile, _ hangs: Set<LineKey>) -> [LineKey: LineKey] {
        let here = Dictionary(hangs.filter { $0.path == file.file.newPath && $0.new != nil }.map { ($0.new, $0) }) { a, _ in a }
        var out: [LineKey: LineKey] = [:]
        if !here.isEmpty { for line in file.diff.hunks.flatMap(\.lines) { if let new = line.new, let key = here[new] { out[LineKey(path: file.file.newPath, old: line.old, new: line.new)] = key } } }
        return out
    }

    private func summary(_ painted: [PaintedFile]) -> some View {
        let large = type.isAccessibilitySize
        let line = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return line {
            HStack(spacing: 8) {
                Button { listing = true } label: { Label(T.mrFiles(count: painted.count), .listDetails).lineLimit(1).fixedSize() }.softButton(.small)
                if !large { Changes(painted.map(\.diff.added).reduce(0, +), painted.map(\.diff.removed).reduce(0, +)) }
            }
            if large { Changes(painted.map(\.diff.added).reduce(0, +), painted.map(\.diff.removed).reduce(0, +)) } else { Spacer(minLength: 0) }
            SplitsButton()
            Text(T.mrSeen(all: String(painted.count), seen: String(review.seenCount))).font(.caption).foregroundStyle(Theme.text2).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16).padding(.bottom, 10)
    }

    private func seen(_ file: DiffFile) -> some View {
        let on = review.isSeen(file)
        return Button { Haptics.tap(); withAnimation(.snappy) { review.toggleSeen(file) } } label: {
            IconView(on ? .squareCheckFilled : .square, size: 22).foregroundStyle(on ? Theme.accent : Theme.text3).frame(width: 38, height: 44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(T.mrMarkSeen).accessibilityAddTraits(.isToggle).accessibilityValue(on ? T.commonDone : "")
    }
}

/// A comment that waits for the review to be sent.
private struct DraftView: View {
    var draft: DraftNote
    var review: Review
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Pill(T.mrDraftNote, .clock, color: Theme.warn)
                Spacer()
                Button { Task { await review.drop(draft) } } label: { IconView(.trash, size: 17).foregroundStyle(Theme.text3).reach() }.buttonStyle(.plain).accessibilityLabel(T.commonDelete).room(38, 34)
            }
            ProseView(draft.note, in: review.place)
        }
    }
}

private struct FileList: View {
    var review: Review
    var open: (String) -> Void
    @State private var search = ""

    var body: some View {
        NavigationStack {
            Grouped {
                ForEach((review.painted ?? []).filter { search.isEmpty || $0.file.newPath.localizedCaseInsensitiveContains(search) }) { file in
                    Button { open(file.id) } label: {
                        HStack(spacing: 11) {
                            IconView(file.file.newFile ? .filePlus : file.file.deletedFile ? .fileMinus : .fileDiff, size: 20)
                                .foregroundStyle(file.file.newFile ? Theme.ok : file.file.deletedFile ? Theme.bad : Theme.text3)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(file.file.newPath.split(separator: "/").last.map(String.init) ?? "").font(.subheadline.weight(.medium)).foregroundStyle(Theme.text)
                                Text(file.file.newPath).font(Mono.caption).foregroundStyle(Theme.text2).truncationMode(.head)
                            }
                            .lineLimit(1)
                            Spacer(minLength: 0)
                            if review.isSeen(file.file) { IconView(.eye, size: 16).foregroundStyle(Theme.accent) }
                            Changes(file.diff.added, file.diff.removed)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .finds($search)
            .screen(T.mrFilesTitle)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
        .presentationDetents([.medium, .large])
    }
}
