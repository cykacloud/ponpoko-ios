import Design
import FoundationModels
import GitLabAPI
import Markup
import SwiftUI
import Texts
import Translation

/// Apple's own model, the one that lives on the device. What it reads never leaves it, so a private project may be read
/// too; and it is small, so it gets little to read and is never asked to decide anything.
public enum Pocket {
    /// Ready, may be some day (it is switched off in the system or still coming down), or never on this device.
    public enum State { case ready, later, never }
    public static var state: State {
        switch SystemLanguageModel.default.availability { case .available: .ready; case .unavailable(.deviceNotEligible): .never; case .unavailable: .later }
    }
    /// It doesn't write every language the app speaks. As soon as it learns one, it answers in it.
    static var speaks: Bool { SystemLanguageModel.default.supportsLocale(T.locale) }
    private static var language: String { speaks ? Locale(identifier: "en").localizedString(forIdentifier: T.locale.identifier) ?? "English" : "English" }

    /// The answer as it grows. What was refused is asked for in plain words, and what was too much is tried with half of
    /// the text.
    static func think(_ errand: Errand, _ show: (String) -> Void) async throws {
        var tries: [(most: Int, asForm: Bool)] = [(errand.most, false), (errand.most / 2, false)]
        // left to itself it copies half of the log into the answer: a form with two fields keeps it to the point, but
        // not every device lets it fill one in
        if errand.isTrouble { tries.insert((errand.most, true), at: 0) }
        for (n, one) in tries.enumerated() {
            do { return try await attempt(errand, one.most, asForm: one.asForm, show) } catch {
                #if DEBUG
                print("pocket: \(error)")
                #endif
                try Task.checkCancellation()
                if n == tries.count - 1 { throw error }
            }
        }
    }
    private static func attempt(_ errand: Errand, _ most: Int, asForm: Bool, _ show: (String) -> Void) async throws {
        // people's own words are told again here, not made up: Apple has a milder watch over that, and a log full of
        // "kill" and "abort" isn't taken for something else
        let how = errand.how + (errand.isTrouble && !asForm ? " One or two sentences with the reason, then at most three steps, each on a line that begins with \"- \". No headings, no preamble." : "") + (errand.translates ? " Answer in \(language)." : "")
        let session = LanguageModelSession(model: SystemLanguageModel(guardrails: .permissiveContentTransformations), instructions: how)
        let text = String(errand.what(most).prefix(most + 400)), options = GenerationOptions(samplingMode: .greedy, maximumResponseTokens: errand.length)
        if asForm {
            for try await part in session.streamResponse(to: text, generating: Cause.self, options: options) {
                show((part.content.why ?? "") + (part.content.steps ?? []).map { "\n- " + $0 }.joined().replacing(/^\n/, with: "\n\n"))
            }
        } else { for try await part in session.streamResponse(to: text, options: options) { show(part.content) } }
    }
}

@Generable
nonisolated struct Cause {
    @Guide(description: "One or two plain sentences: which command, test or step failed, and the reason the log gives for it") var why: String
    @Guide(description: "What to do about this very error, each in one short sentence", .maximumCount(3)) var steps: [String]
}

/// Something to be read and told in short.
public struct Errand: Identifiable {
    public let id = UUID()
    var title: String
    var how: String
    /// Not more letters than this, of what the model is to read.
    var most = 6000
    var length = 400
    /// A commit message stays in English, whatever the app speaks.
    var translates = true
    /// It tells why something went wrong, and what to do about it.
    var isTrouble = false
    var what: (Int) -> String

    /// Why a job has failed, by the end of its log.
    public static func explain(_ job: Job, log: @escaping (Int) -> String) -> Errand {
        Errand(title: T.pocketWhy, how: """
            A developer sends you the log of a CI job that failed. Tell them why. Copy file names, line numbers and error messages exactly as they are in the log. No general advice. If the log gives no reason, say that it doesn't.
            """, isTrouble: true) { most in
            let log = log(most)
            return "Job \"\(job.name)\", stage \(job.stage), failed\(job.failureReason.map { ": " + $0.replacing("_", with: " ") } ?? "").\(hint(log))\n\nLog:\n" + log
        }
    }
    /// What the shell's numbers mean is known without any model.
    private static func hint(_ log: String) -> String {
        guard let code = log.matches(of: /exit (?:code|status) (\d+)/).last.flatMap({ Int($0.1) }) else { return "" }
        return switch code {
        case 124: " Exit code 124: the command ran out of the time given to it."
        case 126: " Exit code 126: the file is there but may not be run."
        case 127: " Exit code 127: there is no such command on the runner."
        case 137: " Exit code 137: the process was killed, most often because it ran out of memory."
        case 139: " Exit code 139: the process crashed, reading memory that isn't its own."
        case 143: " Exit code 143: the process was told to stop from outside."
        default: ""
        }
    }

    /// A merge request or an issue with everything said under it.
    public static func sum(_ kind: Calls.Subject, _ title: String, _ text: String?, files: [DiffFile] = [], _ talk: [Discussion]) -> Errand {
        let isMerge = if case .mergeRequest = kind { true } else { false }
        return Errand(title: T.pocketShort, how: """
            You sum up a GitLab \(isMerge ? "merge request" : "issue") for a colleague who has no time to read it. It can be in any language. Three or four short sentences: what it is about, \(isMerge ? "what it changes" : "what was decided"), \
            what people argue about and what is left to do. Use only what is written there. Plain sentences, no preamble.
            """) { most in
            let said = talk.flatMap(\.notes).filter { !$0.system }.map { "\($0.author.name): \(Prose.summary($0.body, most: 400))" }
            let list = files.prefix(40).map { "- " + $0.newPath }.joined(separator: "\n")
            var out = "Title: \(title)\n\n" + String((text ?? "").prefix(most / 2))
            if !list.isEmpty { out += "\n\nChanged files:\n" + list.prefix(most / 6) }
            // the end of a talk says more than its beginning
            var room = most - out.count, last: [String] = []
            for line in said.reversed() { room -= line.count; if room < 0 { break }; last.append(line) }
            return last.isEmpty ? out : out + "\n\nComments:\n" + last.reversed().joined(separator: "\n")
        }
    }

    /// The first line of a commit from what has changed: `changes` are paths with their patches.
    public static func commit(_ changes: [(path: String, patch: String)], like before: [String] = []) -> Errand {
        Errand(title: T.pocketSuggest, how: """
            You write a git commit message for the diff the user sends. One line in the imperative mood, at most 72 characters, no full stop, no backticks, no quotes, nothing else. \
            \(before.isEmpty ? "" : "Write it the way the recent messages are written.")
            """, length: 60, translates: false) { most in
            (before.isEmpty ? "" : "Recent messages:\n" + before.prefix(5).joined(separator: "\n") + "\n\n") + "Diff:\n" + patches(changes, most)
        }
    }

    /// The description of a merge request from its commits and what they change.
    public static func describe(_ branch: String, _ commits: [String], _ changes: [(path: String, patch: String)]) -> Errand {
        Errand(title: T.pocketSuggest, how: """
            You write the description of a GitLab merge request from its commits and its diff. First one sentence about what it does. Then a list of the main changes, at most five points. \
            Markdown, no headings, no preamble, nothing that isn't in what the user sends.
            """) { most in "Branch: \(branch)\nCommits:\n" + commits.prefix(20).map { "- " + $0 }.joined(separator: "\n") + "\n\nDiff:\n" + patches(changes, most - 800) }
    }

    /// A fair part of every file: one large one shouldn't push the others out.
    private static func patches(_ changes: [(path: String, patch: String)], _ most: Int) -> String {
        let each = max(200, most / max(1, changes.count))
        var out = ""
        for c in changes where out.count < most { out += "--- \(c.path)\n" + c.patch.prefix(each) + "\n" }
        return out
    }
}

public extension Workspace {
    /// The device has the model, and the person wants its help.
    var thinks: Bool { preferences.thinks && Pocket.state == .ready }
}

/// What the model says about something, written before one's eyes.
public struct ErrandSheet: View {
    var errand: Errand
    @State private var text = ""
    @State private var failed = false
    @State private var busy = true
    @State private var run = 0
    @State private var translating = false

    public init(_ errand: Errand) { self.errand = errand }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if failed { Blank(.alertTriangle, T.pocketFailed, T.pocketFailedText) { Button { run += 1 } label: { Label(T.commonRetry, .refresh) }.softButton() } } else {
                        if text.isEmpty { Label { Text(T.duoThinking) } icon: { Image(icon: .sparkles).symbolEffect(.variableColor.iterative) }.foregroundStyle(.secondary) } else { ProseView(text, in: Whereabouts(project: nil)) }
                        if !busy {
                            Flow(spacing: 8) {
                                if !Pocket.speaks { Button { translating = true } label: { Label(T.pocketTranslate, .language) }.softButton() }
                                Button { run += 1 } label: { Label(T.pocketAgain, .refresh) }.softButton()
                                CopyButton(text)
                            }
                        }
                        Text(T.pocketNote).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.vertical, 12)
            }
            .screen(errand.title)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
            .translationPresentation(isPresented: $translating, text: text)
        }
        .presentationDetents([.medium, .large])
        .task(id: run) {
            (text, failed, busy) = ("", false, true)
            do { try await Pocket.think(errand) { text = $0 }; busy = false; Haptics.done() } catch is CancellationError {} catch { failed = true }
        }
    }
}

/// Writes into a field in the person's stead. What they have typed themselves is never touched.
public struct SuggestButton: View {
    @Environment(Workspace.self) private var work
    @Binding var text: String
    var errand: () -> Errand
    @State private var task: Task<Void, Never>?
    @State private var written = ""

    public init(_ text: Binding<String>, _ errand: @escaping () -> Errand) { _text = text; self.errand = errand }

    public var body: some View {
        if work.thinks, text.isEmpty || text == written || task != nil {
            Button {
                if let running = task { running.cancel(); task = nil; return }
                let errand = errand()
                task = Task {
                    do { try await Pocket.think(errand) { if !Task.isCancelled { written = $0; text = $0 } } } catch is CancellationError {} catch { work.notice = Notice(T.pocketFailed, .alertTriangle, .bad) }
                    if !Task.isCancelled { task = nil }
                }
            } label: { Label(task != nil ? T.duoStop : written.isEmpty ? T.pocketSuggest : T.pocketAgain, task != nil ? .playerStop : .sparkles).contentTransition(.symbolEffect(.replace)) }
                .softButton(.small).textCase(nil)
                .onDisappear { task?.cancel() }
        }
    }
}

public extension View {
    /// The system's own translator over the page. It works on the device; a language it doesn't have yet it offers to download.
    func translates(_ shown: Binding<Bool>, _ source: String) -> some View { translationPresentation(isPresented: shown, text: shown.wrappedValue ? Prose.words(source) : "") }
}
