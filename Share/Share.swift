import GitLabAPI
import Glance
import Rounds
import Signs
import SwiftUI
import Texts
import UIKit
import Vault

/// The app in the system's share sheet.
@objc(ShareController)
final class ShareController: UIViewController {
    private let draft = Draft()

    override func viewDidLoad() {
        super.viewDidLoad()
        Tongues.here.settle()
        if let name = draft.outpost?.preferences.accent { Paint.shared.accent = .named(name) }
        let host = UIHostingController(rootView: ShareForm(draft: draft) { [weak self] in self?.extensionContext?.completeRequest(returningItems: nil) } cancel: { [weak self] in self?.extensionContext?.cancelRequest(withError: CancellationError()) })
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
        let items = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem } ?? []
        Task { await draft.load(items) }
    }
}

private struct ShareForm: View {
    @Bindable var draft: Draft
    var done: () -> Void
    var cancel: () -> Void

    var body: some View {
        NavigationStack {
            SwiftUI.Group {
                if draft.outpost == nil { ContentUnavailableView { Label(T.outsideNoGroup, .key) } description: { Text(T.outsideNoGroupText) } } else if draft.account == nil { ContentUnavailableView { Label(T.widgetsNobody, .user) } } else if case let .sent(words, url) = draft.state { sent(words, url) } else { form }
            }
            .navigationTitle(draft.kind == .issue ? T.widgetsNew : T.shareComment).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if case .sent = draft.state { ToolbarItem(placement: .confirmationAction) { Button(role: .confirm, action: done) } } else {
                    ToolbarItem(placement: .cancellationAction) { Button(role: .cancel, action: cancel) }
                    ToolbarItem(placement: .confirmationAction) { if case .sending = draft.state { ProgressView() } else { Button(role: .confirm) { Task { await draft.send() } }.disabled(!draft.ready).accessibilityLabel(draft.kind == .issue ? T.commonCreate : T.newsSend) } }
                }
            }
        }
        .tint(Theme.accent)
        .environment(\.locale, T.locale)
    }

    private var form: some View {
        Form {
            Section {
                Picker("", selection: $draft.kind) { Text(T.widgetsNew).tag(Draft.Kind.issue); Text(T.shareComment).tag(Draft.Kind.comment) }.pickerStyle(.segmented).labelsHidden().listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            }
            if case let .failed(failure) = draft.state { Section { Label(failure.words, failure.icon).foregroundStyle(Theme.bad) } }
            Section {
                if let accounts = draft.outpost?.book.accounts, accounts.count > 1 {
                    Picker(selection: Binding { draft.account?.id } set: { id in draft.account = accounts.first { $0.id == id } }) { ForEach(accounts) { a in Text("\(a.user.name) · \(a.demo ? T.settingsDemo : a.instance.name)").tag(UUID?.some(a.id)) } } label: { IconTile.row(T.settingsAccount, .user, .blue) } currentValueLabel: { Text(draft.account?.user.name ?? "").lineLimit(1) }
                }
                switch draft.kind {
                case .issue: NavigationLink { ProjectList(draft: draft) } label: { LabeledContent { Text(draft.project?.split(separator: "/").last.map(String.init) ?? T.mrChoose).lineLimit(1) } label: { IconTile.row(T.pickProject, .folders, .blue) } }
                case .comment: NavigationLink { TargetList(draft: draft) } label: { LabeledContent { Text(draft.target?.reference ?? T.mrChoose).lineLimit(1).truncationMode(.head) } label: { IconTile.row(T.shareTo, .message, .green) } }
                }
            }
            Section {
                if draft.kind == .issue { TextField(T.issueTitle, text: $draft.title, axis: .vertical).font(.headline) }
                TextField(draft.kind == .issue ? T.issueDescription : T.newsReplyHint, text: $draft.text, axis: .vertical).lineLimit(4...12).font(draft.asCode && draft.isLong ? .system(.footnote, design: .monospaced) : .body)
                if draft.isLong { Toggle(T.shareAsCode, isOn: $draft.asCode) }
            } footer: { if draft.isLong { Text(T.shareAsCodeAbout) } }
            if draft.loading { Section { ProgressView().frame(maxWidth: .infinity) } }
            if !draft.files.isEmpty {
                Section(T.shareFiles) {
                    ForEach(draft.files) { file in
                        HStack(spacing: 12) {
                            if let picture = file.picture { Image(uiImage: picture).resizable().scaledToFill().frame(width: 44, height: 44).clipShape(.rect(cornerRadius: 8, style: .continuous)).accessibilityHidden(true) } else { Image(icon: .fileText).font(.title2).foregroundStyle(.secondary).frame(width: 44, height: 44) }
                            VStack(alignment: .leading, spacing: 0) { Text(file.name).lineLimit(1).truncationMode(.middle); Text(file.data.count.formatted(.byteCount(style: .file).locale(T.locale))).font(.footnote).foregroundStyle(.secondary) }
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .onDelete { $0.map { draft.files[$0] }.forEach(draft.remove) }
                    if case let .sending(done, all) = draft.state, all > 0 { ProgressView(value: Double(done), total: Double(all)) { Text(T.shareSending(all: String(all), done: String(done))).font(.footnote).foregroundStyle(.secondary) } }
                }
            }
        }
        .disabled({ if case .sending = draft.state { true } else { false } }())
    }

    private func sent(_ words: String, _ url: URL?) -> some View {
        ContentUnavailableView { Label { Text(words) } icon: { Image(icon: .circleCheckFilled).foregroundStyle(Theme.ok) } } actions: {
            if let url { Button { UIPasteboard.general.url = url; done() } label: { Label(T.commonCopyLink, .link) }.buttonStyle(.bordered).buttonBorderShape(.capsule) }
        }
    }
}

private extension IconTile {
    static func row(_ title: String, _ icon: Icon, _ color: Color) -> some View { HStack(spacing: 16) { IconTile(icon, color); Text(title) } }
}

private struct ProjectList: View {
    @Environment(\.dismiss) private var dismiss
    var draft: Draft
    @State private var projects: [String]?
    @State private var search = ""

    var body: some View {
        List {
            ForEach(projects ?? [], id: \.self) { path in
                Button { draft.project = path; dismiss() } label: {
                    HStack(spacing: 12) {
                        let name = path.split(separator: "/").last.map(String.init) ?? path
                        Face(name: name, size: 36, square: true)
                        VStack(alignment: .leading, spacing: 0) { Text(name); Text(path).font(.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head) }
                        Spacer(minLength: 0)
                        if path == draft.project { Image(icon: .check).fontWeight(.semibold).foregroundStyle(Theme.accent) }
                    }
                    .contentShape(.rect)
                }
                .foregroundStyle(.primary)
            }
        }
        .overlay { if let projects { if projects.isEmpty { ContentUnavailableView(T.searchNothing, systemImage: Icon.search.symbol) } } else { ProgressView() } }
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always))
        .navigationTitle(T.pickProject)
        .task(id: search) {
            if !search.isEmpty, (try? await Task.sleep(for: .milliseconds(300))) == nil { return }
            if let gitlab = draft.gitlab { if let page = try? await gitlab.page(Calls.projects(.mine, search: search.isEmpty ? nil : search), 1, size: 40) { projects = page.items.map(\.pathWithNamespace) } else if !Task.isCancelled { projects = projects ?? [] } } else if let account = draft.account {
                let kept = draft.outpost?.glimpses.kept(.projects, of: account.id, as: [String].self)?.value ?? []
                projects = kept.filter { search.isEmpty || $0.localizedCaseInsensitiveContains(search) }
            }
        }
    }
}

private struct TargetList: View {
    @Environment(\.dismiss) private var dismiss
    var draft: Draft
    @State private var targets: [Draft.Target]?
    @State private var search = ""

    var body: some View {
        List {
            Section(search.isEmpty ? T.shareYours : T.shareFound) {
                ForEach(targets ?? []) { t in
                    Button { draft.target = t; dismiss() } label: {
                        VStack(alignment: .leading, spacing: 0) { Text(t.title).lineLimit(2); Text(t.reference).font(.footnote).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head) }.contentShape(.rect)
                    }
                    .foregroundStyle(.primary)
                }
            }
        }
        .overlay { if let targets { if targets.isEmpty { ContentUnavailableView(T.searchNothing, systemImage: Icon.search.symbol) } } else { ProgressView() } }
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always))
        .navigationTitle(T.shareTo)
        .task(id: search) { await load() }
    }

    private func load() async {
        if !search.isEmpty, (try? await Task.sleep(for: .milliseconds(300))) == nil { return }
        func target(_ i: Issue) -> Draft.Target { .init(place: .issue(ProjectID(path: i.path), i.iid), title: i.title, reference: "\(i.path)#\(i.iid)") }
        func target(_ b: Brief) -> Draft.Target { .init(place: .mergeRequest(ProjectID(path: b.project), b.iid), title: b.title, reference: "\(b.project)!\(b.iid)") }
        guard let gitlab = draft.gitlab else {
            let kept = draft.account.flatMap { draft.outpost?.glimpses.kept(.reviews, of: $0.id, as: Reviews.self)?.value }
            targets = ((kept?.created ?? []) + (kept?.toReview ?? [])).map(target).filter { search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) }
            return
        }
        if search.isEmpty {
            async let issues = try? gitlab.page(Calls.issues(.assigned, IssueFilter()), 1, size: 20).items
            async let reviews = try? gitlab.reviews()
            let (a, b) = await (issues, reviews)
            targets = (a ?? []).map(target) + ((b?.created ?? []) + (b?.toReview ?? [])).map(target)
        } else {
            var filter = IssueFilter()
            filter.search = search
            if let found = try? await gitlab.page(Calls.issues(.all, filter), 1, size: 30).items { targets = found.map(target) } else if !Task.isCancelled { targets = targets ?? [] }
        }
    }
}
