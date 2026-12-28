import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// One line written anew, right from the changes: a word misspelt doesn't need the whole file.
struct LineFix: View {
    @Environment(\.dismiss) private var dismiss
    var review: Review
    var file: DiffFile
    var number: Int
    var was: String
    @State private var now: String
    @State private var message = ""
    @State private var busy = false
    @FocusState private var writing: Bool

    init(review: Review, file: DiffFile, number: Int, was: String) { self.review = review; self.file = file; self.number = number; self.was = was; _now = State(initialValue: was) }

    private var name: String { file.newPath.split(separator: "/").last.map(String.init) ?? file.newPath }
    private var usual: String { T.mrFixMessage(file: name) }

    var body: some View {
        NavigationStack {
            Grouped {
                Section {
                    TextField(T.mrFixLine, text: $now, axis: .vertical).font(Mono.body).lineLimit(2...12).autocorrectionDisabled().textInputAutocapitalization(.never).focused($writing)
                } header: { Text(verbatim: "\(name):\(number)") } footer: { Text(now.isEmpty ? T.mrFixGone : T.mrFixText) }
                Part(T.commitMessage) { TextField(usual, text: $message, axis: .vertical).lineLimit(1...4) }
                if now != was { Section { Button { go(commits: false) } label: { Label(T.mrFixKeep, .fileDiff) }.disabled(busy) } }
            }
            .screen(T.mrFixLine)
            .navigationSubtitle(review.mr?.sourceBranch ?? "")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.commitTitle, busy: busy) { go(commits: true) }.disabled(now == was) }
            }
        }
        .interactiveDismissDisabled(busy)
        // the sheet this one takes the place of still holds the keyboard for a moment
        .task { try? await Task.sleep(for: .milliseconds(500)); writing = true }
    }

    private func go(commits: Bool) {
        busy = true
        Task { if await review.fix(file, line: number, was: was, now: now, message.isEmpty ? usual : message, commits: commits) { dismiss() }; busy = false }
    }
}
