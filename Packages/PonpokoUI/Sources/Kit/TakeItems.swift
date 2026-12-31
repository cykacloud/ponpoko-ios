import Design
import GitLabAPI
import SwiftUI
import Texts

/// The items of a menu that take a project along, renew the copy and throw it away.
public struct TakeItems: View {
    @Environment(Router.self) private var router
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: String
    var ref: String
    /// The copy is what the screen shows.
    var here: Bool
    public init(_ project: String, ref: String, here: Bool = false) { self.project = project; self.ref = ref; self.here = here }

    public var body: some View {
        if let way = session.offline.coming[project] {
            Button {} label: { Label(T.offlineComing, .download); if way.all > 0 { Text(T.offlineStep(all: String(way.all), done: String(way.done))) } }.disabled(true)
        } else {
            let copy = session.offline.copy(of: project)
            if copy != nil, !here { Button { router.open(.taken(ProjectID(path: project))) } label: { Label(T.offlineShow, .offline) } }
            Button { Task { await work.act(T.offlineTaken) { try await session.offline.take(project, ref: ref) } } } label: {
                Label(copy == nil ? T.offlineTake : T.offlineRenew, copy == nil ? .download : .refresh)
                Text(copy.map { T.offlineFrom(time: Ago.words($0.at)) } ?? T.offlineHint)
            }
            if let copy { Button(role: .destructive) { session.offline.remove(copy) } label: { Label(T.offlineRemove, .trash) } }
        }
    }
}
