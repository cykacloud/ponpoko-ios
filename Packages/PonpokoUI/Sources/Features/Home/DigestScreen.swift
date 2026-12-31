import Design
import GitLabAPI
import Kit
import Rounds
import Signs
import SwiftUI
import Texts

/// What the person has done lately, sorted for telling others: at a stand-up, in a chat.
public struct DigestScreen: View {
    @Environment(\.dynamicTypeSize) private var type
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    @State private var span = Digest.Span.today
    @State private var digest = Loaded<Digest>()
    public init() {}

    public var body: some View {
        let ready = digest.value.map { !$0.items.isEmpty } ?? false
        Showing(digest, retry: load) { d in
            Grouped {
                if d.items.isEmpty { Section { Blank(.stand, T.digestEmpty, T.digestEmptyText) }.listRowBackground(Color.clear) }
                ForEach(Digest.Part.allCases, id: \.self) { part in
                    let own = d.items(part)
                    if !own.isEmpty { Part("\(part.title) · \(own.reduce(0) { $0 + (part == .commits ? $1.count : 1) })") { ForEach(own) { item in row(item, d) } } }
                }
                if !d.items.isEmpty { Section {} footer: { Text(T.digestAbout) } }
            }
            .refreshable { await load() }
        }
        .topBar { Segments($span, Digest.Span.allCases.map { ($0, name($0)) }) }
        .screen(T.digestTitle)
        .toolbar {
            if ready, let d = digest.value {
                ToolbarItem {
                    Menu {
                        Button { copy(d, markdown: false) } label: { Label(T.digestCopy, .copy) }
                        Button { copy(d, markdown: true) } label: { Label(T.digestCopyMarkdown, .code) }
                    } label: { Image(icon: .copy) }
                        .accessibilityLabel(T.commonCopy)
                }
                ToolbarItem { ShareLink(item: d.text(heading, markdown: false, on: session.instance)) { Image(icon: .share) }.accessibilityLabel(T.commonShare) }
            }
        }
        .task(id: span) { digest = Loaded(); await load() }
    }

    @ViewBuilder private func row(_ item: Digest.Item, _ d: Digest) -> some View {
        let line = HStack(alignment: .top, spacing: 12) {
            IconDisc(item.part.icon, item.part.color, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                let first = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
                first {
                    Text(d.reference(item)).lineLimit(1).truncationMode(.middle)
                    if !type.isAccessibilitySize { Spacer(minLength: 8) }
                    Text(Ago.words(item.at)).lineLimit(1).layoutPriority(1)
                }
                .font(.subheadline).foregroundStyle(.secondary)
                Text(item.part == .commits ? T.digestPushed(count: item.count, branch: item.title) : item.title).lineLimit(type.isAccessibilitySize ? 6 : 3).multilineTextAlignment(.leading)
                if item.part == .talked { Text(T.digestRemarks(count: item.count)).font(.subheadline).foregroundStyle(.secondary) }
            }
        }
        .contentShape(.rect).accessibilityElement(children: .combine)
        if let place = d.place(item) { NavigationLink(value: place) { line } } else { line }
    }

    private func name(_ span: Digest.Span) -> String {
        guard span == .before else { return span == .today ? T.digestToday : T.digestWeek }
        let dates = span.dates()
        return Calendar.current.isDateInYesterday(dates.start) ? T.digestYesterday : T.digestSince(day: dates.start.formatted(Date.FormatStyle(locale: T.locale).weekday(.abbreviated)))
    }
    private var heading: String {
        let day = Date.FormatStyle(locale: T.locale).day().month(.wide)
        return switch span { case .week: T.digestWeekHead; case .today: "\(name(span)), \(Date.now.formatted(day))"; case .before: "\(name(span)), \(span.dates().start.formatted(day))" }
    }

    private func copy(_ d: Digest, markdown: Bool) {
        UIPasteboard.general.string = d.text(heading, markdown: markdown, on: session.instance)
        work.notice = Notice(T.commonCopied, .check, .good)
        Haptics.done()
    }
    private func load() async {
        let (span, me) = (span, session.me.id)
        await digest.load("digest \(span.rawValue)", session) { try await $0.digest(of: me, in: span.dates()) }
    }
}

private extension Digest.Part {
    var icon: Icon { switch self { case .merged: .gitMerge; case .reviewed: .eye; case .opened: .plus; case .closed: .check; case .commits: .gitCommit; case .tags: .tag; case .talked: .message } }
    var color: Color { switch self { case .merged: .purple; case .reviewed: .indigo; case .opened: .green; case .closed: .blue; case .commits: .orange; case .tags: .pink; case .talked: .cyan } }
}
