import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts
import Vault

/// What of a project lies on this device: its files, the issues and the merge requests that were open.
public struct TakenScreen: View {
    @Environment(Session.self) private var session
    var project: ProjectID
    @State private var issues: [Issue] = []
    @State private var reviews: [Brief] = []
    public init(_ project: ProjectID) { self.project = project }

    public var body: some View {
        let copy = session.offline.copy(of: project)
        Grouped {
            if let copy {
                Part(footer: T.offlineFrom(time: Ago.words(copy.at))) { DoorRow(T.projectFiles, .folderFilled, .blue, value: copy.ref, to: .tree(ProjectID(path: copy.project), ref: copy.ref, path: "")) }
                if !issues.isEmpty { Part(T.issuesTitle) { ForEach(issues) { IssueRow($0, showsProject: false) } } }
                if !reviews.isEmpty { Part(T.reviewsTitle) { ForEach(reviews) { BriefRow($0, showsProject: false) } } }
            } else { Blank(.offline, T.offlineMissing) }
        }
        .screen(copy?.project.split(separator: "/").last.map(String.init) ?? T.offlineTitle)
        .toolbar { if let copy { ToolbarItem { Menu { TakeItems(copy.project, ref: copy.ref, here: true) } label: { Image(icon: .dots) }.accessibilityLabel(T.commonMore) } } }
        .task(id: copy) { if let copy { (issues, reviews) = await session.taken(copy) } }
    }
}

/// Said over what comes from the copy on this device.
struct AwayNote: View {
    var copy: Library.Copy
    init(_ copy: Library.Copy) { self.copy = copy }
    var body: some View {
        Label(T.offlineShown(time: Ago.words(copy.at)), .offline).font(.subheadline).foregroundStyle(.secondary)
    }
}
