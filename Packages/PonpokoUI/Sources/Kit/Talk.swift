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
    /// Somebody without an account wrote it by email, and every answer but an internal one goes to them.
    public var letter: String?
    @ObservationIgnored private let session: Session
    @ObservationIgnored private let work: Workspace

    public init(_ subject: Calls.Subject, _ session: Session, _ work: Workspace) { self.subject = subject; self.session = session; self.work = work }

    public var open: Int { discussions.count { $0.resolvable && !$0.resolved } }
    /// The path GraphQL finds the thing under: a project's, or a group's for an epic.
    func home() async throws -> String {
        switch subject { case let .mergeRequest(p, _), let .issue(p, _): try await session.path(of: p); case let .epic(g, _, _): g }
    }

    /// Who has said something here, the last ones first.
    var people: [User] {
        var seen: Set<String> = [session.me.username]
        return discussions.flatMap(\.notes).filter { !$0.system }.sorted { $0.createdAt > $1.createdAt }.map(\.author).filter { seen.insert($0.username).inserted }
    }

    private var key: String { Asked.talk(subject) }

    public func load() async {
        if !asked, discussions.isEmpty, let (old, _) = await session.kept(key, as: [Discussion].self) { discussions = old }
        do {
            discussions = try await session.gitlab.all(Calls.discussions(subject))
            failure = nil
            session.keep(discussions, as: key)
        } catch is CancellationError { return } catch { failure = error as? Failure ?? .unreadable("\(error)") }
        asked = true
        if let found = try? await session.gitlab.cheers(home(), subject) { cheers = found }
        if case let .epic(group, _, _) = subject { await session.emoji.look(in: group) } else if let path = try? await home() { await session.emoji.look(in: Whereabouts(project: path)) }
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
            if let found = try? await session.gitlab.cheers(home(), subject) { cheers = found } else if !done { cheers = nil }
        }
    }

    /// True when it was sent, or left to be sent when there is a connection.
    public func say(_ text: String, in thread: Discussion? = nil, inside: Bool = false) async -> Bool {
        if !Reach.shared.online {
            session.post.leave(inside ? .aside(on: subject, text: text) : .comment(on: subject, thread: thread?.id, text: text))
            work.notice = Notice(T.postLater, .wifiOff)
            if thread == nil { written += 1 }
            return true
        }
        var words: String?
        let sent = await change { [subject, gitlab = session.gitlab] in
            words = if let thread { try await gitlab.get(Calls.reply(subject, thread.id, text)).words } else { try await gitlab.get(Calls.comment(subject, text, inside: inside)).words }
        }
        if sent, thread == nil, words == nil { written += 1 }
        if sent { obeyed(text, words) }
        return sent
    }
    public func start(_ text: String, at position: Position?) async -> Bool {
        var words: String?
        let sent = await change { [subject, gitlab = session.gitlab] in words = try await gitlab.get(Calls.discuss(subject, text, at: position)).words }
        if sent { obeyed(text, words) }
        return sent
    }
    /// Commands change what is talked about, so its page and the lists load again. What the server says of them may be a refusal, in its own language.
    private func obeyed(_ text: String, _ words: String?) {
        if let words { work.notice = Notice(words.isEmpty ? T.commandDoneNote : words, .bolt) }
        if words != nil || text.contains(/(?m)^\/[a-z_]+/) { session.changes += 1 }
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
        .sheet(isPresented: $replying) { Composer(T.talkReply, key: "reply \(thread.id)", place: place, talk: talk, quiet: thread.notes.first?.internal == true) { await talk.say($0, in: thread) } }
        .sheet(item: $editing) { note in Composer(T.talkEdit, start: note.body, place: place, talk: talk) { await talk.edit(note, $0) } }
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
    @State private var translating = false
    private var gid: String { "gid://gitlab/Note/\(note.id)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                Avatar(note.author, size: 28)
                VStack(alignment: .leading, spacing: 0) {
                    Text(note.author.name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text).lineLimit(1)
                    Text(Ago.words(note.createdAt)).font(.caption).foregroundStyle(Theme.text2)
                }
                Spacer(minLength: 0)
                if note.internal == true { Pill(T.talkInternal, .eyeOff, color: Theme.warn) }
                Menu {
                    if session.canWrite, talk.cheers != nil {
                        ControlGroup { ForEach(["thumbsup", "heart", "rocket", "eyes"], id: \.self) { name in Button(Emoji.named(name) ?? name) { talk.cheer(gid, note: note.id, name) } } }.controlGroupStyle(.compactMenu)
                        Button { reacting = true } label: { Label(T.talkReact, .smile) }
                    }
                    Button { UIPasteboard.general.string = note.body } label: { Label(T.commonCopy, .copy) }
                    if note.author.id != session.me.id { Button { translating = true } label: { Label(T.pocketTranslate, .language) } }
                    if note.author.id == session.me.id, session.canWrite {
                        Button(action: edit) { Label(T.commonEdit, .pencil) }
                        Button(role: .destructive, action: delete) { Label(T.commonDelete, .trash) }
                    }
                } label: { IconView(.dots, size: 18).foregroundStyle(Theme.text3).reach() }
                    .accessibilityLabel(T.commonMore)
                    .popover(isPresented: $reacting) { EmojiPicker { talk.cheer(gid, note: note.id, $0); reacting = false }.presentationCompactAdaptation(.popover) }
                    .room(38, 34)
            }
            ProseView(text, in: place).translates($translating, text)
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
                        Text(line.kind == .added ? "+" : line.kind == .removed ? "−" : " ").foregroundStyle(line.kind == .added ? Look.shared.code.plus : Look.shared.code.minus)
                        Text(Paint.flat(line.text)).foregroundStyle(theme.ink).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .font(Font(m.font)).padding(.horizontal, 10).padding(.vertical, 2)
                    .background(line.kind == .added ? Look.shared.code.added : line.kind == .removed ? Look.shared.code.removed : .clear)
                }
            }
        }
        .padding(.bottom, 6)
        .background(theme.paper, in: .rect(cornerRadius: 14)).lit(by: theme)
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

/// Where a comment is written, and a draft of it survives.
public struct Composer: View {
    @Environment(\.dismiss) private var dismiss
    var title: String
    var place: Whereabouts
    var talk: Talk?
    var send: (String) async -> Bool
    /// Another way to send, as "add to the review".
    var other: (String, (String) async -> Bool)?
    /// Something else to do with what is commented on.
    var aside: (String, () -> Void)?
    @State private var text: String
    @State private var preview: Bool
    @State private var busy = false
    /// Sends it to the people of the project only; without this there is nobody to choose.
    var inside: ((String) async -> Bool)?
    @State private var within: Bool
    private let key: String?
    private static var drafts: [String: String] = [:]

    public init(_ title: String, start: String = "", key: String? = nil, place: Whereabouts, talk: Talk? = nil, other: (String, (String) async -> Bool)? = nil, aside: (String, () -> Void)? = nil, inside: ((String) async -> Bool)? = nil, quiet: Bool = false, previews: Bool = false, send: @escaping (String) async -> Bool) {
        self.title = title
        self.place = place
        self.talk = talk
        self.aside = aside
        self.send = send
        self.other = other
        self.key = key
        self.inside = inside
        _within = State(initialValue: quiet)
        _preview = State(initialValue: previews)
        _text = State(initialValue: key.flatMap { Self.drafts[$0] } ?? start)
    }

    private var empty: Bool { text.allSatisfy(\.isWhitespace) }

    public var body: some View {
        NavigationStack {
            Scribe($text, preview: preview, place: place, talk: talk) {
                if let other { Button { go(other.1) } label: { Label(other.0, .checklist).frame(maxWidth: .infinity) }.softButton(.large).disabled(empty || busy).padding(.horizontal, 16) }
            }
            .safeAreaBar(edge: .top) { readers }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                if let aside { ToolbarItem { Button(action: aside.1) { Image(icon: .cursor) }.accessibilityLabel(aside.0) } }
                ToolbarItem { Button { preview.toggle() } label: { Image(icon: preview ? .pencil : .eye) }.accessibilityLabel(preview ? T.commonEdit : T.talkPreview).disabled(empty) }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton(T.talkSend, busy: busy) { go(within ? inside ?? send : send) }.disabled(empty) }
            }
        }
        .presentationDetents(other == nil ? [.medium, .large] : [.large])
        .interactiveDismissDisabled(busy)
        .onChange(of: text) { if let key { Self.drafts[key] = text } }
    }

    /// Who will read it: an email can't be taken back, and what is meant for one's own people must not become one.
    @ViewBuilder private var readers: some View {
        if inside != nil || within || talk?.letter != nil {
            VStack(spacing: 8) {
                if inside != nil { Segments($within.animation(.snappy), [(false, talk?.letter == nil ? T.talkForAll : T.deskAnswer), (true, T.talkInside)]) }
                if within { reader(T.talkInsideText, .eyeOff, Theme.warn) } else if let letter = talk?.letter { reader(T.deskGoes(address: letter), .mail, Theme.accent) }
            }
            .padding(.bottom, 8)
        }
    }

    private func reader(_ words: String, _ icon: Icon, _ color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) { Image(icon: icon).foregroundStyle(color); Text(words).frame(maxWidth: .infinity, alignment: .leading) }
            .font(.footnote.weight(.medium)).padding(.horizontal, 12).padding(.vertical, 9)
            .background(color.opacity(0.16), in: .rect(cornerRadius: 12)).padding(.horizontal, 16)
            .accessibilityElement(children: .combine)
    }

    private func go(_ how: @escaping (String) async -> Bool) {
        busy = true
        Task {
            if await how(text) { if let key { Self.drafts[key] = nil }; dismiss() }
            busy = false
        }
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
            if open > 0 { Text(String(open)).font(.title3.weight(.semibold)).foregroundStyle(Theme.warn.ink).accessibilityLabel(T.mrOpenThreads(count: open)) }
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
        if !talk.discussions.isEmpty || !session.post.waiting(on: talk.subject, thread: nil).isEmpty || !session.post.ends(of: talk.subject).isEmpty {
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
            if !first.system {
                // what only one's own people read must not be taken for what everybody does
                let paper = first.internal == true ? Theme.warn.opacity(0.14) : nil
                Section { ThreadView(thread, in: talk, place: place).padding(.vertical, 4) }.listSectionSpacing(12).listRowBackground(paper.map { $0.background(Color(uiColor: .secondarySystemGroupedBackground)) })
            } else if showsAll {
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

/// Where a comment is written, in sight all the time, and what else there is to do beside it. It looks like the field it
/// leads to, which needs the whole screen, and on a phone it takes all the width that the button leaves.
private struct CommentBar<Beside: View>: View {
    @Environment(\.horizontalSizeClass) private var width
    var write: () -> Void
    var beside: Beside
    var body: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                Button(action: write) {
                    Text(T.talkField).foregroundStyle(.secondary).lineLimit(1)
                        .frame(maxWidth: width == .regular ? 320 : .infinity, alignment: .leading)
                        .padding(.horizontal, 20).frame(height: 48).contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .capsule)
                .accessibilityLabel(T.talkComment)
                if width == .regular { Spacer(minLength: 0) }
                beside.buttonStyle(.glass).buttonBorderShape(.capsule).controlSize(.large).lineLimit(1).fixedSize()
            }
        }
        .padding(.horizontal, 16).padding(.top, 8)
        // as in the system's own bars: larger letters would leave the field no room
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

public extension View {
    /// The field for a comment at the foot of the screen, with a button beside it.
    func commentBar(_ shown: Bool, write: @escaping () -> Void, @ViewBuilder beside: () -> some View) -> some View {
        let beside = beside()
        return safeAreaBar(edge: .bottom) { if shown { CommentBar(write: write, beside: beside) } }
    }
}
