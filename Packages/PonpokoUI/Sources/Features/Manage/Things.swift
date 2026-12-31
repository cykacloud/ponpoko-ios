import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// A list of one kind of things in settings. A tap opens the sheet of one, a plus an empty sheet, a swipe takes one away.
/// It is never kept on the device: most of these are secrets, or lead to them.
struct Things<Item: Codable & Sendable & Identifiable & Hashable, Row: View, Sheet: View>: View where Item.ID: Sendable {
    /// What the sheet is for: something new, or one that is there.
    struct Opened: Identifiable { let id = UUID(); var item: Item? }
    struct Removal { var ask: (Item) -> String; var text: String?; var word = T.commonDelete; var act: (Item) -> Endpoint<Nothing> }

    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var title: String
    var icon: Icon
    var empty: String
    /// What these things are for, in a sentence.
    var about: String?
    /// The name of the plus; nil where nothing can be added.
    var adds: String?
    var opens = true
    var removal: Removal?
    var can: (Item) -> Bool = { _ in true }
    var ask: (GitLab) async throws -> [Item]
    @ViewBuilder var row: (Item) -> Row
    @ViewBuilder var sheet: (Item?) -> Sheet
    @State private var pages = Pages<Item>()
    @State private var opened: Opened?
    @State private var removing: Item?

    var body: some View {
        Grouped {
            Section {
                ForEach(pages.items) { item in
                    let mine = can(item) && session.canWrite
                    SwiftUI.Group {
                        if opens, mine { Button { opened = Opened(item: item) } label: { row(item).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) }.foregroundStyle(.primary) } else { row(item) }
                    }
                    .swipeActions { if mine, removal != nil { Button { removing = item } label: { Label(removal?.word ?? "", .trash) }.tint(Theme.bad) } }
                    .contextMenu { if mine, removal != nil { Button(role: .destructive) { removing = item } label: { Label(removal?.word ?? "", .trash) } } }
                }
                ListEnd(pages, retry: load) { Blank(icon, empty, about) }
            } footer: { if let about, !pages.items.isEmpty { Text(about) } }
        }
        .refreshable { await load() }
        .screen(title)
        .toolbar { if let adds, session.canWrite { ToolbarItem { Button { opened = Opened(item: nil) } label: { Image(icon: .plus) }.accessibilityLabel(adds) } } }
        .sheet(item: $opened) { sheet($0.item) }
        .opens("new") { opened = Opened(item: nil) }
        .confirmationDialog(removing.flatMap { removal?.ask($0) } ?? "", isPresented: Binding { removing != nil } set: { if !$0 { removing = nil } }, titleVisibility: .visible, presenting: removing) { item in
            Button(removal?.word ?? "", role: .destructive) { Task { await remove(item) } }
        } message: { _ in if let text = removal?.text { Text(text) } }
        .task(id: session.changes) { await load() }
    }

    private func load() async { let ask = ask; await pages.load(nil, session) { gitlab, _ in try await Slice(ask(gitlab)) } }
    private func remove(_ item: Item) async {
        guard let removal, await work.act(nil, { try await session.gitlab.run(removal.act(item)) }) else { return }
        withAnimation { pages.items.removeAll { $0.id == item.id } }
        session.changes += 1
    }
}

extension EditSheet.Removal {
    /// Takes away one thing with a call, and tells the lists.
    init(_ title: String = T.commonDelete, ask: String, _ text: String? = nil, _ work: Workspace, _ session: Session, _ call: @escaping () -> Endpoint<Nothing>) {
        self.init(title, ask: ask, text) {
            guard await work.act(nil, { try await session.gitlab.run(call()) }) else { return false }
            session.changes += 1
            return true
        }
    }
}

/// A switch with a word of what it does under its name.
struct Switch: View {
    var title: String
    var text: String?
    @Binding var on: Bool
    init(_ title: String, _ text: String? = nil, _ on: Binding<Bool>) { self.title = title; self.text = text; _on = on }
    var body: some View {
        Toggle(isOn: $on) {
            VStack(alignment: .leading, spacing: 2) { Text(title); if let text { Text(text).font(.footnote).foregroundStyle(.secondary) } }
        }
    }
}
