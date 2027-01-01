import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// What a place in the queue says of itself.
extension TrainCar {
    var word: (String, Icon, Color)? {
        switch status {
        case "merging": (T.trainMerging, .gitMerge, Theme.run)
        case "stale": (T.trainStale, .refresh, Theme.warn)
        case "merged": (T.stateMerged, .gitMerge, Theme.merged)
        case "skip_merged": (T.trainPassed, .gitMerge, Theme.warn)
        default: nil
        }
    }
}

/// Merge requests on their way into a branch: each is checked together with all before it, and goes in after them.
public struct TrainScreen: View {
    @Environment(Session.self) private var session
    @Environment(Workspace.self) private var work
    var project: ProjectID
    var branch: String?
    @State private var pages = Pages<TrainCar>()
    @State private var gone = false
    @State private var leaving: TrainCar?

    public init(_ project: ProjectID, _ branch: String?) { self.project = project; self.branch = branch }
    private nonisolated struct Key: Hashable { var gone: Bool; var changes: Int }

    public var body: some View {
        let trains = Dictionary(grouping: pages.items, by: \.targetBranch)
        Feed {
            OldNote(from: pages.from, failure: pages.failure)
            ForEach(trains.keys.sorted(), id: \.self) { name in
                let cars = trains[name] ?? []
                // one train needs no name over it: the page has it already
                Section { ForEach(Array(cars.enumerated()), id: \.element.id) { n, car in row(car, n + 1) } } header: { if trains.count > 1 { Label(name, .gitBranch) } }
            }
            ListEnd(pages, retry: load) { if gone { Blank(.train, T.trainNoneGone) } else { Blank(.train, T.trainEmpty, T.trainEmptyText) } }
        }
        .animation(.snappy, value: pages.items.map(\.id))
        .refreshable { await load() }
        .topBar { Segments($gone, [(false, T.trainWaiting), (true, T.trainGone)]) }
        .screen(T.trainTitle)
        .navigationSubtitle(branch ?? "")
        .confirmationDialog(T.trainLeaveAsk, isPresented: Binding { leaving != nil } set: { if !$0 { leaving = nil } }, titleVisibility: .visible, presenting: leaving) { car in
            Button(T.trainLeave, role: .destructive) { Task { await leave(car) } }
        } message: { _ in Text(T.trainLeaveText) }
        .onChange(of: gone) { pages.clear() }
        .keeping(every: 20, id: Key(gone: gone, changes: session.changes), load)
    }

    private func row(_ car: TrainCar, _ place: Int) -> some View {
        let m = car.mergeRequest
        return PlaceLink(.mergeRequest(ProjectID(path: String(m.projectId)), m.iid), web: URL(string: m.webUrl)) {
            FeedRow(m.title, over: "!\(m.iid)", date: car.mergedAt ?? car.createdAt) {
                if gone { IconView(.gitMerge, size: 26).foregroundStyle(Theme.merged).frame(width: 36) } else {
                    Text(String(place)).font(.headline.monospacedDigit()).foregroundStyle(place == 1 ? .white : .primary)
                        .frame(width: 36, height: 36).background(place == 1 ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.quaternary), in: .circle)
                        .accessibilityLabel(T.trainPlace(n: String(place)))
                }
            } foot: {
                Flow(spacing: 10) {
                    if !gone, let run = car.pipeline { StatusMark(Status(run.status), size: 18); Text(Status(run.status).word).font(.footnote).foregroundStyle(.secondary) }
                    if let (word, icon, color) = car.word, car.status != "merged" { Mark(word, icon, color) }
                    if gone, let seconds = car.duration { Meta(Ago.roughly(Double(seconds)), .stopwatch) }
                    if let name = car.user?.name { Meta(name, .user) }
                }
            }
        }
        .accessibilityElement(children: .combine)
        .swipeActions { if !gone, session.canWrite { Button { leaving = car } label: { Label(T.trainLeave, .x) }.tint(Theme.bad) } }
        .contextMenu { if !gone, session.canWrite { Button(role: .destructive) { leaving = car } label: { Label(T.trainLeave, .x) } } }
    }

    private func load() async {
        let (project, branch, gone) = (project, branch, gone)
        await pages.load("train \(project.raw) \(branch ?? "") \(gone)", session) { try await Slice($0.page(Calls.train(project, branch, gone: gone), Int($1 ?? "1") ?? 1)) }
    }

    private func leave(_ car: TrainCar) async {
        if await work.act(T.trainLeft, { try await session.gitlab.run(Calls.cancelAutoMerge(project, car.mergeRequest.iid)) }) { session.changes += 1 }
    }
}
