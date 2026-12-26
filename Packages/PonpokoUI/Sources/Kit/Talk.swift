import Design
import GitLabAPI
import Markup
import Observation
import SwiftUI
import Texts

/// What people say under a merge request or an issue.
@Observable
public final class Talk {
    public let subject: Calls.Subject
    public private(set) var discussions: [Discussion] = []
    public private(set) var failure: Failure?
    public private(set) var asked = false
    public private(set) var cheers: Cheers?
    /// How many comments were written here since the page opened: each brings the page to its end.
    public private(set) var written = 0
    @ObservationIgnored private let session: Session
    @ObservationIgnored private let work: Workspace

    public init(_ subject: Calls.Subject, _ session: Session, _ work: Workspace) { self.subject = subject; self.session = session; self.work = work }

    public var open: Int { discussions.count { $0.resolvable && !$0.resolved } }
    public var project: ProjectID { switch subject { case let .mergeRequest(p, _), let .issue(p, _): p } }

    private var key: String { switch subject { case let .mergeRequest(p, n): "talk \(p.raw)!\(n)"; case let .issue(p, n): "talk \(p.raw)#\(n)" } }

    public func load() async {
        if !asked, discussions.isEmpty, let (old, _) = await session.kept(key, as: [Discussion].self) { discussions = old }
        do {
            discussions = try await session.gitlab.all(Calls.discussions(subject))
            failure = nil
            session.keep(discussions, as: key)
        } catch is CancellationError { return } catch { failure = error as? Failure ?? .unreadable("\(error)") }
        asked = true
        if let found = try? await session.gitlab.cheers(session.path(of: project), subject) { cheers = found }
    }

    /// Shown at once, then as the server has it.
    public func cheer(_ thing: String, note: Int?, _ name: String) {
        guard var all = cheers else { return }
        let me = session.me.username
        var list = note.map { all.notes[$0] ?? [] } ?? all.own
        if let i = list.firstIndex(where: { $0.name == name }) {
            if list[i].people.contains(me) { list[i].people.removeAll { $0 == me } } else { list[i].people.append(me) }
            if list[i].people.isEmpty { list.remove(at: i) }
        } else { list.append(Cheers.One(name: name, people: [me])) }
        if let note { all.notes[note] = list } else { all.own = list }
        withAnimation(.snappy) { cheers = all }
        Task { [session] in
            let done = await work.act(nil) { try await session.gitlab.cheer(thing, name) }
            if let found = try? await session.gitlab.cheers(session.path(of: project), subject) { cheers = found } else if !done { cheers = nil }
        }
    }

    /// True when it was sent, or left to be sent when there is a connection.
    public func say(_ text: String, in thread: Discussion? = nil) async -> Bool {
        if !Reach.shared.online {
            session.post.leave(.comment(on: subject, thread: thread?.id, text: text))
            work.notice = Notice(T.postLater, .wifiOff)
            if thread == nil { written += 1 }
            return true
        }
        let sent = await change { [subject, gitlab = session.gitlab] in
            if let thread { _ = try await gitlab.get(Calls.reply(subject, thread.id, text)) } else { _ = try await gitlab.get(Calls.comment(subject, text)) }
        }
        if sent, thread == nil { written += 1 }
        return sent
    }
    public func start(_ text: String, at position: Position?) async -> Bool {
        await change { [subject, gitlab = session.gitlab] in _ = try await gitlab.get(Calls.discuss(subject, text, at: position)) }
    }
    public func edit(_ note: Note, _ text: String) async -> Bool {
        await change { [subject, gitlab = session.gitlab] in _ = try await gitlab.get(Calls.edit(subject, note: note.id, text)) }
    }
    public func delete(_ note: Note) async { await change { [subject, gitlab = session.gitlab] in _ = try await gitlab.run(Calls.delete(subject, note: note.id)) } }
    public func resolve(_ thread: Discussion, _ yes: Bool) async { await change { [subject, gitlab = session.gitlab] in _ = try await gitlab.run(Calls.resolve(subject, thread.id, yes)) } }
    public func apply(_ suggestion: Suggestion) async { await change(T.talkApplied) { [gitlab = session.gitlab] in _ = try await gitlab.run(Calls.apply(suggestion: suggestion.id)) } }

    @discardableResult private func change(_ done: String? = nil, _ work: () async throws -> Void) async -> Bool {
        guard await self.work.act(done, work) else { return false }
        await load()
        return true
    }
}

/// A thread: what was said first, the answers, and a place to answer.
public struct ThreadView: View {
    @Environment(Session.self) private var session
    var talk: Talk
    var thread: Discussion
    var place: Whereabouts
    /// Set where the thread stands under its line and needn't say which.
    var showsLine: Bool
    @State private var replying = false
    @State private var editing: Note?
    @State private var deleting: Note?
    @State private var opened = false

    public init(_ thread: Discussion, in talk: Talk, place: Whereabouts, showsLine: Bool = true) { self.thread = thread; self.talk = talk; self.place = place; self.showsLine = showsLine }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if showsLine, let p = thread.notes.first?.position, let path = p.newPath ?? p.oldPath {
                HStack(spacing: 6) {
                    IconView(.fileCode, size: 15, relativeTo: .caption)
                    Text("\(path.split(separator: "/").last ?? "")\((p.newLine ?? p.oldLine).map { ":\($0)" } ?? "")").font(Mono.caption).lineLimit(1).truncationMode(.head)
                }
                .foregroundStyle(Theme.text2)
            }
            if thread.resolved, !opened {
                Button { withAnimation(.snappy) { opened = true } } label: {
                    HStack(spacing: 8) {
                        IconView(.circleCheck, size: 18).foregroundStyle(Theme.ok)
                        Text(Prose.summary(thread.notes.first?.body ?? "", most: 90)).lineLimit(1).foregroundStyle(Theme.text2)
                        Spacer(minLength: 0)
                        IconView(.chevronDown, size: 15).foregroundStyle(Theme.text3)
                    }
                    .font(.subheadline).frame(minHeight: 34).contentShape(.rect)
                }
                .buttonStyle(.plain).accessibilityHint(T.talkResolved)
            } else {
                ForEach(thread.notes.filter { !$0.system }) { note in
                    NoteView(note: note, place: place, talk: talk, edit: { editing = note }, delete: { deleting = note })
                }
                ForEach(session.post.waiting(on: talk.subject, thread: thread.id)) { letter in if case let .comment(_, _, text) = letter.what { LetterView(letter: letter, text: text, place: place) } }
                if session.canWrite { actions }
            }
        }
        .sheet(isPresented: $replying) { Composer(T.talkReply, key: "reply \(thread.id)", place: place) { await talk.say($0, in: thread) } }
        .sheet(item: $editing) { note in Composer(T.talkEdit, start: note.body, place: place) { await talk.edit(note, $0) } }
        .confirmationDialog(T.talkDeleteAsk, isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } }, titleVisibility: .visible, presenting: deleting) { note in
            Button(T.commonDelete, role: .destructive) { Task { await talk.delete(note) } }
        }
    }

    private var actions: some View {
        Flow(spacing: 8) {
            Button { replying = true } label: { Label(T.talkReply, .arrowBackUp) }.softButton(.small)
            if thread.resolvable {
                Button { Task { await talk.resolve(thread, !thread.resolved); opened = false } } label: {
                    Label(thread.resolved ? T.talkReopen : T.talkResolve, thread.resolved ? .history : .check)
                }
                .softButton(.small)
            }
        }
    }
}

private struct NoteView: View {
    @Environment(Session.self) private var session
    var note: Note
    var place: Whereabouts
    var talk: Talk
    var edit: () -> Void
    var delete: () -> Void
    @State private var reacting = false
    private var gid: String { "gid://gitlab/Note/\(note.id)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                Avatar(note.author, size: 28)
                VStack(alignment: .leading, spacing: 0) {
                    Text(note.author.name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text).lineLimit(1)
                    Text(Ago.words(note.createdAt)).font(.caption).foregroundStyle(Theme.text3)
                }
                Spacer(minLength: 0)
                if note.internal == true { Pill(T.talkInternal, .eyeOff, color: Theme.warn) }
                Menu {
                    if session.canWrite, talk.cheers != nil {
                        ControlGroup { ForEach(["thumbsup", "heart", "rocket", "eyes"], id: \.self) { name in Button(Emoji.named(name) ?? name) { talk.cheer(gid, note: note.id, name) } } }.controlGroupStyle(.compactMenu)
                        Button { reacting = true } label: { Label(T.talkReact, .smile) }
                    }
                    Button { UIPasteboard.general.string = note.body } label: { Label(T.commonCopy, .copy) }
                    if note.author.id == session.me.id, session.canWrite {
                        Button(action: edit) { Label(T.commonEdit, .pencil) }
                        Button(role: .destructive, action: delete) { Label(T.commonDelete, .trash) }
                    }
                } label: { IconView(.dots, size: 18).foregroundStyle(Theme.text3).frame(width: 38, height: 34).contentShape(.rect) }
                    .accessibilityLabel(T.commonMore)
                    .popover(isPresented: $reacting) { EmojiPicker { talk.cheer(gid, note: note.id, $0); reacting = false }.presentationCompactAdaptation(.popover) }
            }
            ProseView(text, in: place)
            ForEach(note.suggestions ?? []) { SuggestionView(suggestion: $0, path: note.position?.newPath ?? "", talk: talk) }
            if let cheers = talk.cheers?.notes[note.id], !cheers.isEmpty { CheerRow(cheers: cheers, adds: true) { talk.cheer(gid, note: note.id, $0) } }
        }
    }

    /// The suggestions of a note are drawn apart, with a button to apply each.
    private var text: String {
        note.suggestions?.isEmpty == false ? note.body.replacing(/```suggestion[^\n]*\n(?s:.*?)```/, with: "") : note.body
    }
}

private struct SuggestionView: View {
    @Environment(Session.self) private var session
    var suggestion: Suggestion
    var path: String
    var talk: Talk
    @State private var busy = false

    var body: some View {
        let theme = Look.shared.code, m = CodeMeasure()
        let diff = Diff(from: suggestion.fromContent ?? "", to: suggestion.toContent ?? "")
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                IconView(.wand, size: 16).foregroundStyle(Theme.accent)
                Text(T.talkSuggestion).font(.footnote.weight(.semibold))
                Spacer()
                if suggestion.applied == true { Pill(T.talkApplied, .check, color: Theme.ok) } else if suggestion.appliable == true, session.canWrite {
                    Button { busy = true; Task { await talk.apply(suggestion); busy = false } } label: { if busy { ProgressView() } else { Text(T.talkApply) } }.softButton(.small).disabled(busy)
                }
            }
            .padding(10)
            ForEach(diff.hunks) { hunk in
                ForEach(hunk.lines) { line in
                    HStack(alignment: .top, spacing: 8) {
                        Text(line.kind == .added ? "+" : line.kind == .removed ? "−" : " ").foregroundStyle(line.kind == .added ? Theme.ok : Theme.bad)
                        Text(Paint.flat(line.text)).foregroundStyle(theme.ink).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .font(Font(m.font)).padding(.horizontal, 10).padding(.vertical, 2)
                    .background(line.kind == .added ? CodeTheme.added : line.kind == .removed ? CodeTheme.removed : .clear)
                }
            }
        }
        .padding(.bottom, 6)
        .background(theme.paper, in: .rect(cornerRadius: 14))
        .clipShape(.rect(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.border) }
    }
}

/// "added 2 commits", "approved this merge request": what GitLab itself noted.
public struct SystemLine: View {
    var note: Note
    public init(_ note: Note) { self.note = note }

    private var icon: Icon {
        let b = note.body
        if b.hasPrefix("approved") { return .check }
        if b.hasPrefix("added"), b.contains("commit") { return .gitCommit }
        if b.contains("label") { return .tag }
        if b.contains("assigned") || b.contains("review") { return .user }
        if b.hasPrefix("mentioned") { return .at }
        if b.contains("branch") { return .gitBranch }
        if b.contains("milestone") { return .flag }
        if b.hasPrefix("merged") { return .gitMerge }
        if b.contains("title") || b.contains("description") { return .pencil }
        return .activity
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            IconView(icon, size: 15, relativeTo: .footnote).foregroundStyle(Theme.text3).frame(width: 28).alignmentGuide(.firstTextBaseline) { $0.height * 0.8 }
            Text("\(Text(note.author.name).fontWeight(.semibold).foregroundStyle(Theme.text)) \(Prose.summary(note.body.split(separator: "\n").first.map(String.init) ?? "", most: 160)) · \(Ago.words(note.createdAt))")
                .foregroundStyle(Theme.text2)
        }
        .font(.footnote)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Where a comment is written: Markdown buttons over the keyboard, a look at the result, and a draft that survives.
public struct Composer: View {
    @Environment(\.dismiss) private var dismiss
    var title: String
    var place: Whereabouts
    var send: (String) async -> Bool
    /// Another way to send, as "add to the review".
    var other: (String, (String) async -> Bool)?
    @State private var text: String
    @State private var selection: TextSelection?
    @State private var preview = false
    @State private var busy = false
    @FocusState private var focused: Bool
    private let key: String?
    private static var drafts: [String: String] = [:]

    public init(_ title: String, start: String = "", key: String? = nil, place: Whereabouts, other: (String, (String) async -> Bool)? = nil, send: @escaping (String) async -> Bool) {
        self.title = title
        self.place = place
        self.send = send
        self.other = other
        self.key = key
        _text = State(initialValue: key.flatMap { Self.drafts[$0] } ?? start)
    }

    private var empty: Bool { text.allSatisfy(\.isWhitespace) }

    public var body: some View {
        NavigationStack {
            SwiftUI.Group {
                if preview {
                    ScrollView { ProseView(text, in: place).padding(18) }
                } else {
                    TextEditor(text: $text, selection: $selection)
                        .font(.body).scrollContentBackground(.hidden).focused($focused).padding(.horizontal, 13)
                        .overlay(alignment: .topLeading) { if text.isEmpty { Text(T.talkPlaceholder).font(.body).foregroundStyle(Theme.text3).padding(.horizontal, 18).padding(.top, 8).allowsHitTesting(false) } }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Theme.bg)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem { Button { preview.toggle(); focused = !preview } label: { Image(icon: preview ? .pencil : .eye) }.accessibilityLabel(preview ? T.commonEdit : T.talkPreview).disabled(empty) }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.talkSend, busy: busy) { go(send) }.disabled(empty) }
            }
            .safeAreaBar(edge: .bottom) {
                VStack(spacing: 10) {
                    if let other {
                        Button { go(other.1) } label: { Label(other.0, .checklist).frame(maxWidth: .infinity) }.softButton(.large).disabled(empty || busy).padding(.horizontal, 16)
                    }
                    if !preview { tools }
                }
                .padding(.bottom, 8)
            }
        }
        .presentationDetents(other == nil ? [.medium, .large] : [.large])
        .interactiveDismissDisabled(busy)
        .onAppear { focused = true }
        .onChange(of: text) { if let key { Self.drafts[key] = text } }
    }

    private func go(_ how: @escaping (String) async -> Bool) {
        busy = true
        Task {
            if await how(text) { if let key { Self.drafts[key] = nil }; dismiss() }
            busy = false
        }
    }

    private var tools: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                tool("**B**", T.talkBold) { wrap("**") }
                tool("*I*", T.talkItalic) { wrap("*") }
                icon(.code, T.commonCode) { wrap("`") }
                icon(.link, T.talkLink) { wrap("[", "](https://)") }
                icon(.list, T.talkList) { prefix("- ") }
                icon(.checkbox, T.commonTask) { prefix("- [ ] ") }
                icon(.message2, T.talkQuote) { prefix("> ") }
                icon(.at, T.talkMention) { wrap("@", "") }
                icon(.wand, T.talkSuggestion) { wrap("```suggestion:-0+0\n", "\n```") }
            }
            .padding(.horizontal, 6)
        }
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 16)
    }
    private func tool(_ label: LocalizedStringKey, _ name: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Text(label).font(.body).frame(width: 42, height: 42) }.buttonStyle(.plain).accessibilityLabel(name)
    }
    private func icon(_ icon: Icon, _ name: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { IconView(icon, size: 19).frame(width: 42, height: 42).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(name)
    }

    private var range: Range<String.Index> {
        guard case let .selection(r)? = selection?.indices, r.upperBound <= text.endIndex else { return text.endIndex..<text.endIndex }
        return r
    }

    /// Puts signs around what is selected and leaves the cursor between them.
    private func wrap(_ open: String, _ close: String? = nil) {
        let r = range, inside = String(text[r]), start = text.distance(from: text.startIndex, to: r.lowerBound) + open.count
        text.replaceSubrange(r, with: open + inside + (close ?? open))
        let a = text.index(text.startIndex, offsetBy: start)
        selection = TextSelection(range: a..<text.index(a, offsetBy: inside.count))
    }
    private func prefix(_ sign: String) {
        let at = range.lowerBound, line = text[..<at].lastIndex(of: "\n").map(text.index(after:)) ?? text.startIndex
        let cursor = text.distance(from: text.startIndex, to: at) + sign.count
        text.insert(contentsOf: sign, at: line)
        selection = TextSelection(insertionPoint: text.index(text.startIndex, offsetBy: cursor))
    }
}

/// The name over the threads, how many are open, and a switch for GitLab's own remarks.
private struct TalkHeader: View {
    var open: Int
    var quiet: Bool
    @Binding var showsAll: Bool
    public init(open: Int, quiet: Bool, showsAll: Binding<Bool>) { self.open = open; self.quiet = quiet; _showsAll = showsAll }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(T.mrActivity).font(.title2.weight(.bold)).foregroundStyle(.primary).accessibilityAddTraits(.isHeader)
            if open > 0 { Text(String(open)).font(.title3.weight(.semibold)).foregroundStyle(Theme.warn).accessibilityLabel(T.mrOpenThreads(count: open)) }
            Spacer()
            if quiet { Button(showsAll ? T.mrHideQuiet : T.mrShowQuiet) { withAnimation(.snappy) { showsAll.toggle() } }.font(.subheadline) }
        }
        .textCase(nil)
        .listRowInsets(.init(top: 8, leading: 4, bottom: 8, trailing: 4))
    }
}

/// Everything said under a merge request or an issue, as sections of its page.
public struct Conversation: View {
    @Environment(Session.self) private var session
    var talk: Talk
    var place: Whereabouts
    var open: Int
    @State private var showsAll = false
    fileprivate static let end = "the end of the talk"
    public init(_ talk: Talk, place: Whereabouts, open: Int = 0) { self.talk = talk; self.place = place; self.open = open }

    public var body: some View {
        if !talk.discussions.isEmpty || !session.post.waiting(on: talk.subject, thread: nil).isEmpty {
            Section {} header: { TalkHeader(open: open, quiet: talk.discussions.contains { $0.notes.first?.system == true }, showsAll: $showsAll) }.listSectionSpacing(0)
            ForEach(talk.discussions) { ThreadSection($0, in: talk, place: place, showsAll: showsAll) }
            WaitingLetters(talk, place: place)
            Section { Color.clear.frame(height: 1).id(Self.end).accessibilityHidden(true) }.listRowBackground(Color.clear).listRowInsets(.init()).listSectionSpacing(0)
        } else if let failure = talk.failure, talk.asked { Trouble(failure, retry: talk.load) }
    }
}

public extension View {
    /// Shows a person the comment they have just written.
    func follows(_ talk: Talk?) -> some View {
        ScrollViewReader { page in
            onChange(of: talk?.written) { old, _ in
                guard old != nil else { return }
                withAnimation { page.scrollTo(Conversation.end, anchor: .bottom) }
            }
        }
    }
}

/// One thread as a group of the page's list; GitLab's own remarks stand on the ground between them.
private struct ThreadSection: View {
    var talk: Talk
    var thread: Discussion
    var place: Whereabouts
    var showsAll: Bool
    public init(_ thread: Discussion, in talk: Talk, place: Whereabouts, showsAll: Bool) { self.thread = thread; self.talk = talk; self.place = place; self.showsAll = showsAll }
    public var body: some View {
        if let first = thread.notes.first {
            if !first.system { Section { ThreadView(thread, in: talk, place: place).padding(.vertical, 4) }.listSectionSpacing(12) } else if showsAll {
                Section { SystemLine(first) }.listRowBackground(Color.clear).listRowInsets(.init(top: 0, leading: 4, bottom: 0, trailing: 4)).listSectionSpacing(12)
            }
        }
    }
}

/// One line, or a few: a title.
public struct LineEditor: View {
    @Environment(\.dismiss) private var dismiss
    var title: String
    @State private var text: String
    var save: (String) async -> Bool
    @State private var busy = false
    @FocusState private var focused: Bool
    public init(title: String, text: String, save: @escaping (String) async -> Bool) { self.title = title; _text = State(initialValue: text); self.save = save }

    public var body: some View {
        NavigationStack {
            Grouped { TextField(title, text: $text, axis: .vertical).focused($focused).lineLimit(1...6) }
                .screen(title)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { CloseButton() }
                    ToolbarItem(placement: .confirmationAction) {
                        ConfirmButton(T.commonSave, busy: busy) { busy = true; Task { if await save(text) { dismiss() }; busy = false } }.disabled(text.allSatisfy(\.isWhitespace))
                    }
                }
        }
        .presentationDetents([.medium])
        .onAppear { focused = true }
    }
}
