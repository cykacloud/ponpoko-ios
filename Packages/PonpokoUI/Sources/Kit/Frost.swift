import Design
import GitLabAPI
import SwiftUI
import Texts

/// Says that a project isn't to be put to work now, or soon won't be. Nothing stands here the rest of the time.
/// The page reads them with `watches(freezes:of:)`: an empty row has nothing to hang a task on.
public struct FrostNote: View {
    var freezes: [Freeze]
    var project: ProjectID
    /// As a group of a page's list, and not a row among others.
    var apart: Bool
    /// To where it is set; a sheet leads nowhere.
    var leads: Bool
    public init(_ freezes: [Freeze], _ project: ProjectID, apart: Bool = true, leads: Bool = true) { self.freezes = freezes; self.project = project; self.apart = apart; self.leads = leads }

    public var body: some View {
        let until = freezes.end(), soon = until == nil ? freezes.start().flatMap { $0.timeIntervalSinceNow < 86400 ? $0 : nil } : nil
        if until != nil || soon != nil {
            let words = HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(icon: .snow).fontWeight(.semibold).foregroundStyle(.cyan)
                VStack(alignment: .leading, spacing: 2) {
                    Text(until.map { T.freezeUntil(time: Ago.exact($0)) } ?? T.freezeFrom(time: Ago.exact(soon ?? .now))).fontWeight(.medium)
                    if until != nil { Text(T.freezeText).font(.footnote).foregroundStyle(.secondary) }
                }
            }
            .accessibilityElement(children: .combine)
            let row = SwiftUI.Group { if leads { NavigationLink(value: Place.manage(.project(project), .freezes)) { words } } else { words } }
            if apart { Section { row } } else { row }
        }
    }
}

public extension View {
    func watches(freezes: Binding<[Freeze]>, of project: ProjectID) -> some View { modifier(Watch(freezes: freezes, project: project)) }
}
private struct Watch: ViewModifier {
    @Environment(Session.self) private var session
    @Binding var freezes: [Freeze]
    var project: ProjectID
    func body(content: Content) -> some View { content.task(id: session.changes) { freezes = await session.freezes(in: project) } }
}

public extension Session {
    /// Asked again after ten minutes: it is looked at before everything that is run.
    func freezes(in project: ProjectID) async -> [Freeze] {
        if let (at, known) = frost[project.raw], at.timeIntervalSinceNow > -600, frostAt == changes { return known }
        guard let all = try? await gitlab.page(Calls.freezes(project), 1, size: 50).items else { return frost[project.raw]?.1 ?? [] }
        if frostAt != changes { frost = [:]; frostAt = changes }
        frost[project.raw] = (.now, all)
        return all
    }
}

public extension [ProtectedBranch.Step] {
    /// "Maintainers", "Maintainers, Release team"
    var words: String { isEmpty ? T.rankNobody : map { $0.isNamed ? $0.accessLevelDescription ?? "" : $0.accessLevel.map(Rank.many) ?? $0.accessLevelDescription ?? "" }.joined(separator: ", ") }
}

public extension ProtectedEnvironment {
    /// Who may deploy there.
    var who: String { (deployAccessLevels ?? []).words }
    /// "2 from Maintainers, 1 from Ines"; nil when nobody has to agree.
    var judges: String? {
        let rules = (approvalRules ?? []).filter { $0.requiredApprovals ?? 0 > 0 }
        return rules.isEmpty ? nil : rules.map { r in T.placeApprovals(count: r.requiredApprovals ?? 0, who: r.isNamed ? r.accessLevelDescription ?? "" : r.accessLevel.map(Rank.many) ?? r.accessLevelDescription ?? "") }.joined(separator: ", ")
    }
}
