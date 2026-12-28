import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// A talk with GitLab Duo: about something that was open, or about anything.
public struct DuoScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var subject: Duo.Subject?
    @State private var talk: String?
    @State private var lines: [Duo.Message] = []
    @State private var text = ""
    @State private var thinking: Task<Void, Never>?
    @State private var opening = false
    @State private var showsTalks = false
    @FocusState private var focused: Bool

    public init(_ subject: Duo.Subject?) { self.subject = subject }

    public var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                ForEach(lines) { line in LineView(line: line) { again() } }
                if thinking != nil { Thinking() }
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .page(760)
        }
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .scrollDismissesKeyboard(.interactively)
        .overlay {
            if opening { ProgressView() } else if lines.isEmpty, thinking == nil { empty }
        }
        .background { Backdrop(.purple) }
        .safeAreaBar(edge: .bottom) { if session.canWrite { field } }
        .ownBar()
        .screen("GitLab Duo")
        .navigationSubtitle(about ?? "")
        .toolbar {
            if session.server.has(.duoTalks) { ToolbarItem { Button { showsTalks = true } label: { Image(icon: .history) }.accessibilityLabel(T.duoTalks) } }
            if !lines.isEmpty { ToolbarItem { Button { fresh() } label: { Image(icon: .edit) }.accessibilityLabel(T.duoNew) } }
        }
        .sheet(isPresented: $showsTalks) { TalksSheet(now: talk) { open($0) } gone: { if $0 == talk { fresh() } } }
        .onDisappear { thinking?.cancel(); thinking = nil }
    }

    private var about: String? {
        switch subject { case .issue: T.duoAboutIssue; case .mergeRequest: T.duoAboutMerge; case .job: T.duoAboutJob; case .vulnerability: T.duoAboutWeakness; case nil: nil }
    }
    /// What people ask first.
    private var starters: [String] {
        switch subject {
        case .issue: [T.duoAskSummary, T.duoAskNext]
        case .mergeRequest: [T.duoAskChanges, T.duoAskRisks]
        case .job: [T.duoAskWhy, T.duoAskFix]
        case .vulnerability: [T.duoAskDanger, T.duoAskFix]
        case nil: [T.duoAskCi, T.duoAskGit, T.duoAskReview]
        }
    }

    private var empty: some View {
        Blank(.duo, T.duoHello, T.duoHelloText) {
            VStack(spacing: 8) { ForEach(starters, id: \.self) { s in Button(s) { send(s) }.softButton() } }.disabled(!session.canWrite)
        }
    }

    private var field: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField(T.duoPrompt, text: $text, axis: .vertical).lineLimit(1...6).focused($focused).padding(.horizontal, 16).padding(.vertical, 12).glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
            if thinking != nil {
                Button { thinking?.cancel(); thinking = nil } label: { Image(icon: .playerStop).font(.body.weight(.semibold)).frame(width: 32, height: 32) }.buttonStyle(.glass).buttonBorderShape(.circle).accessibilityLabel(T.duoStop)
            } else {
                Button { send(text) } label: { Image(icon: .arrowUp).font(.body.weight(.semibold)).frame(width: 32, height: 32) }.buttonStyle(.glassProminent).buttonBorderShape(.circle).disabled(text.allSatisfy(\.isWhitespace)).accessibilityLabel(T.duoSend)
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 8).page(760)
    }

    private func send(_ words: String) {
        let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty, thinking == nil else { return }
        Haptics.tap()
        text = ""
        withAnimation { lines.append(Duo.Message(text: words, mine: true)) }
        ask(words)
    }
    /// The last question once more, after it has failed.
    private func again() {
        guard thinking == nil, let last = lines.last(where: \.mine) else { return }
        withAnimation { lines.removeAll { $0.trouble != nil } }
        ask(last.text)
    }

    private func ask(_ words: String) {
        let (gitlab, subject, talk, threads) = (session.gitlab, subject, talk, session.server.has(.duoTalks))
        thinking = Task {
            var answer: Duo.Message
            do {
                let asked = try await gitlab.ask(duo: words, about: subject, in: talk, threads: threads)
                if let new = asked.talk { self.talk = new }
                answer = try await wait(for: asked, gitlab)
            } catch is CancellationError { return } catch {
                if Task.isCancelled { return }
                answer = Duo.Message(text: "", mine: false, trouble: (error as? Failure)?.words ?? T.duoLost)
            }
            guard !Task.isCancelled else { return }
            withAnimation { lines.append(answer); thinking = nil }
            Haptics.done()
        }
    }

    /// The server thinks on its own, and says nothing when it is done: it is asked, more and more seldom, for three minutes.
    private func wait(for asked: Duo.Asked, _ gitlab: GitLab) async throws -> Duo.Message {
        let start = ContinuousClock.now
        var pause = 1.0
        while start.duration(to: .now) < .seconds(180) {
            try await Task.sleep(for: .seconds(pause))
            if let answer = try await gitlab.answer(duo: asked) { return answer }
            pause = min(pause * 1.2, 4)
        }
        return Duo.Message(text: "", mine: false, trouble: T.duoLost)
    }

    private func fresh() { thinking?.cancel(); thinking = nil; talk = nil; withAnimation { lines = [] } }
    private func open(_ one: Duo.Talk) {
        fresh()
        talk = one.id
        opening = true
        Task {
            await work.act(nil) { lines = try await session.gitlab.messages(talk: one.id) }
            opening = false
        }
    }
}

private struct LineView: View {
    var line: Duo.Message
    var again: () -> Void
    var body: some View {
        if line.mine {
            Text(line.text).textSelection(.enabled).padding(.horizontal, 16).padding(.vertical, 12).foregroundStyle(.white).background(Theme.accent.deep, in: .rect(cornerRadius: 20, style: .continuous))
                .frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 48)
        } else if let trouble = line.trouble {
            VStack(alignment: .leading, spacing: 8) {
                Label { Text(trouble) } icon: { Image(icon: .alertTriangle).foregroundStyle(Theme.warn) }.foregroundStyle(.secondary)
                Button(action: again) { Label(T.commonRetry, .refresh) }.softButton()
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                ProseView(line.text, in: Whereabouts(project: nil))
                CopyButton(line.text).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct Thinking: View {
    var body: some View {
        Label { Text(T.duoThinking) } icon: { Image(icon: .duo).symbolEffect(.variableColor.iterative) }.foregroundStyle(.secondary).accessibilityAddTraits(.updatesFrequently)
    }
}

/// The talks the server keeps.
private struct TalksSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var now: String?
    var open: (Duo.Talk) -> Void
    var gone: (String) -> Void
    @State private var pages = Pages<Duo.Talk>()

    var body: some View {
        NavigationStack {
            Grouped {
                Section {
                    ForEach(pages.items) { t in
                        Button { open(t); dismiss() } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(t.title.flatMap { $0.isEmpty ? nil : $0 } ?? T.duoUntitled).lineLimit(2)
                                    if let date = t.lastUpdatedAt { Text(Ago.words(date)).font(.footnote).foregroundStyle(.secondary) }
                                }
                                Spacer(minLength: 0)
                                if t.id == now { Image(icon: .check).foregroundStyle(Theme.accent) }
                            }
                            .contentShape(.rect)
                        }
                        .foregroundStyle(.primary)
                        .swipeActions { if session.canWrite { Button(role: .destructive) { Task { await forget(t) } } label: { Label(T.commonDelete, .trash) } } }
                    }
                    ListEnd(pages, retry: load) { Blank(.duo, T.duoNoTalks) }
                }
            }
            .screen(T.duoTalks)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
            .task { await load() }
        }
        .presentationDetents([.medium, .large])
    }

    private func load() async { await pages.load(nil, session) { gitlab, _ in try await Slice(gitlab.talks()) } }
    private func forget(_ t: Duo.Talk) async {
        guard await work.act(nil, { try await session.gitlab.forget(talk: t.id) }) else { return }
        withAnimation { pages.items.removeAll { $0.id == t.id } }
        gone(t.id)
    }
}
