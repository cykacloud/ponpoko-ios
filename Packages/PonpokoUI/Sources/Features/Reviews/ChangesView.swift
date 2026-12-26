import Design
import GitLabAPI
import Kit
import Markup
import SwiftUI
import Texts

/// The files of a merge request, with threads under their lines. A tap on a line starts one.
struct ChangesView: View {
    @Environment(Session.self) private var session
    var review: Review
    @Binding var sheet: MergeRequestSheet?
    @State private var listing = false

    private struct Key: Hashable { var files: [String]; var theme: String }

    var body: some View {
        let theme = Look.shared.code
        let threads = review.hanging, drafts = review.hangingDrafts
        let hangs = Set(threads.keys).union(drafts.keys)
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                    if let painted = review.painted {
                        summary(painted)
                        ForEach(painted) { file in
                            DiffFileView(file, folded: Binding { review.folded[file.id] ?? (file.startsFolded || review.isSeen(file.file)) } set: { review.folded[file.id] = $0 },
                                         hangs: hangs, tap: session.canWrite && review.mr?.state == "opened" ? { line in sheet = .line(file.file, old: line.old, new: line.new) } : nil) {
                                seen(file.file)
                            } under: { key in
                                VStack(alignment: .leading, spacing: 14) {
                                    ForEach(threads[key] ?? []) { ThreadView($0, in: review.talk, place: review.place, showsLine: false) }
                                    ForEach(drafts[key] ?? []) { DraftView(draft: $0, review: review) }
                                }
                                .padding(13)
                            }
                            .id(file.id)
                        }
                    } else if let failure = review.files.failure, !review.files.busy { Trouble(failure, retry: review.loadFiles).padding(.top, 60) } else {
                        ProgressView().controlSize(.large).frame(maxWidth: .infinity).padding(.top, 120)
                    }
                }
                .padding(.bottom, 24)
            }
            .refreshable { await review.loadFiles() }
            .sheet(isPresented: $listing) {
                FileList(review: review) { id in
                    listing = false
                    review.folded[id] = false
                    withAnimation { proxy.scrollTo(id, anchor: .top) }
                }
            }
        }
        .task(id: review.mr?.sha) { await review.loadFiles() }
        .task(id: Key(files: (review.files.value ?? []).map { $0.id + String($0.diff.count) }, theme: theme.id)) { await review.paint(theme) }
    }

    private func summary(_ painted: [PaintedFile]) -> some View {
        HStack(spacing: 10) {
            Button { listing = true } label: { Label(T.mrFiles(count: painted.count), .listDetails, size: 17) }.glassButton(.small)
            Changes(painted.map(\.diff.added).reduce(0, +), painted.map(\.diff.removed).reduce(0, +))
            Spacer(minLength: 0)
            Text(T.mrSeen(all: String(painted.count), seen: String(review.seenCount))).font(Onest.caption).foregroundStyle(Theme.text2).monospacedDigit()
        }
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
                Button { Task { await review.drop(draft) } } label: { IconView(.trash, size: 17).foregroundStyle(Theme.text3).frame(width: 38, height: 34).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(T.commonDelete)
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
            GlassList {
                ForEach((review.painted ?? []).filter { search.isEmpty || $0.file.newPath.localizedCaseInsensitiveContains(search) }) { file in
                    Button { open(file.id) } label: {
                        HStack(spacing: 11) {
                            IconView(file.file.newFile ? .filePlus : file.file.deletedFile ? .fileMinus : .fileDiff, size: 20)
                                .foregroundStyle(file.file.newFile ? Theme.ok : file.file.deletedFile ? Theme.bad : Theme.text3)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(file.file.newPath.split(separator: "/").last.map(String.init) ?? "").font(Onest.subheadline.weight(.medium)).foregroundStyle(Theme.text)
                                Text(file.file.newPath).font(Mono.caption).foregroundStyle(Theme.text3).truncationMode(.head)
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
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always))
            .screen(T.mrFilesTitle)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
        .presentationDetents([.medium, .large])
    }
}
