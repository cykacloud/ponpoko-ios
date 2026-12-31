import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// What the scanners of one pipeline have found. Such a thing has no page yet, so it opens over the list.
public struct FindingsScreen: View {
    @Environment(Session.self) private var session
    var project: ProjectID
    var pipeline: Int
    @State private var pages = Pages<Vulnerability>()
    @State private var reading: Vulnerability?

    public init(_ project: ProjectID, _ pipeline: Int) { self.project = project; self.pipeline = pipeline }

    public var body: some View {
        Grouped {
            Section {
                ForEach(pages.items) { v in Button { reading = v } label: { WeaknessLabel(weakness: v).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) }.foregroundStyle(.primary) }
                ListEnd(pages, retry: load) { Blank(.shieldCheck, T.findingsNone) }
            }
        }
        .refreshable { await load() }
        .screen(T.findingsTitle)
        .navigationSubtitle(Text(verbatim: "#\(pipeline)"))
        .sheet(item: $reading) { FindingSheet(weakness: $0) }
        .task(id: session.changes) { await load() }
    }

    private func load() async {
        let (project, id) = (project, pipeline)
        await pages.load("findings \(id)", session) { [session] gitlab, after in
            let path = try await session.path(of: project), one = try await gitlab.get(Calls.pipeline(project, id))
            guard let iid = one.iid, let found = try await gitlab.findings(path, pipeline: iid, after: after) else { throw Failure.notFound }
            return found
        }
    }
}

private struct FindingSheet: View {
    var weakness: Vulnerability
    var body: some View {
        NavigationStack {
            Grouped(glow: weakness.severity.color) {
                Section { WeaknessLabel(weakness: weakness) }
                WeaknessFacts(weakness: weakness, place: nil)
            }
            .screen(T.weaknessTitle)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
    }
}

/// Everything a project is built from, and what is wrong with it.
public struct DependenciesScreen: View {
    @Environment(Session.self) private var session
    var space: Space
    @State private var pages = Pages<Component>()
    @State private var search = ""
    @State private var opened: Component?

    public init(_ space: Space) { self.space = space }

    public var body: some View {
        let words = search.trimmingCharacters(in: .whitespaces)
        let shown = words.isEmpty ? pages.items : pages.items.filter { $0.name.localizedCaseInsensitiveContains(words) }
        let bad = shown.filter { $0.worst != nil }.sorted { $0.worst! > $1.worst! }, good = shown.filter { $0.worst == nil }
        Grouped {
            OldNote(from: pages.from, failure: pages.failure)
            if !bad.isEmpty { Part(T.dependenciesWeak) { ForEach(bad) { row($0) } } }
            Section {
                ForEach(good) { row($0) }
                if !words.isEmpty, shown.isEmpty, pages.next == nil { Blank(.search, T.searchNothing) } else { ListEnd(pages, retry: load) { Blank(.blocks, T.dependenciesNone, T.dependenciesNoneText) } }
            }
        }
        .refreshable { await load() }
        .finds($search, T.dependenciesSearch)
        .screen(T.dependenciesTitle)
        .sheet(item: $opened) { ComponentSheet(component: $0) }
        .task(id: session.changes) { await load() }
    }

    private func row(_ c: Component) -> some View {
        Button { opened = c } label: {
            NamedRow(c.name, [c.version, c.packageManager].compactMap(\.self).joined(separator: " · ")) { IconTile(.box, c.worst?.color ?? .gray, size: 30) } trail: { if let worst = c.worst { Mark(worst.words, worst.icon, worst.color) } }.contentShape(.rect)
        }
        .foregroundStyle(.primary).accessibilityElement(children: .combine)
    }

    private func load() async {
        guard let project = space.project else { return }
        await pages.load("components \(project.raw)", session) { try await Slice($0.page(Calls.components(project), Int($1 ?? "1") ?? 1, size: 100)) }
    }
}

private struct ComponentSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Router.self) private var router
    var component: Component
    var body: some View {
        let c = component
        NavigationStack {
            Grouped {
                Section {
                    if let v = c.version { ValueRow(T.dependencyVersion, v) }
                    if let m = c.packageManager { ValueRow(T.dependencyManager, m) }
                    if let f = c.dependencyFilePath { ValueRow(T.dependencyFile, f) }
                    if let l = c.licenses?.compactMap(\.name), !l.isEmpty { ValueRow(T.dependencyLicence, l.joined(separator: ", ")) }
                }
                if let all = c.vulnerabilities, !all.isEmpty {
                    Part(T.weaknessesTitle) {
                        ForEach(all, id: \.self) { w in
                            let s = w.severity.flatMap { Severity(rawValue: $0.uppercased()) } ?? .unknown
                            Label { Text(w.name ?? "") } icon: { Image(icon: s.icon).foregroundStyle(s.color).accessibilityLabel(s.words) }
                        }
                    }
                }
            }
            .screen(c.name)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
        }
        .presentationDetents([.medium, .large])
    }
}
