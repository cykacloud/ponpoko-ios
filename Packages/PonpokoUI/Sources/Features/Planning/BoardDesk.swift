import Design
import GitLabAPI
import Kit
import Observation
import SwiftUI

/// A board as it stands on the screen: its columns, and the cards in each that was looked at. A card moves here at once,
/// and goes back when the server says no.
@Observable
final class BoardDesk {
    struct Lane {
        var cards: [Issue] = []
        var next: String?
        var count = 0
        var asked = false
        var busy = false
        var failure: Failure?
    }

    let space: Space
    private(set) var boards: [Board] = []
    private(set) var board: Board?
    private(set) var lanes: [String: Lane] = [:]
    private(set) var failure: Failure?
    private(set) var asked = false
    var filter = IssueFilter()
    @ObservationIgnored private var path = ""
    @ObservationIgnored private var turn = 0
    @ObservationIgnored private let session: Session
    @ObservationIgnored private let work: Workspace

    init(_ space: Space, _ session: Session, _ work: Workspace) { self.space = space; self.session = session; self.work = work }

    private var gitlab: GitLab { session.gitlab }
    var columns: [Board.Column] { board?.columns ?? [] }
    func lane(_ column: Board.Column) -> Lane { lanes[column.id] ?? Lane(count: column.count) }

    // MARK: asking

    /// The board that was asked for, or the one that is open, or the first.
    func load(_ wanted: Int? = nil) async {
        turn += 1
        let mine = turn
        do {
            path = if let project = space.project { try await session.path(of: project) } else { space.raw }
            let names = try await gitlab.boards(in: space, path: path)
            let open = wanted ?? board?.id
            guard let id = names.first(where: { $0.id == open })?.id ?? names.first?.id else {
                if mine == turn { (boards, board, failure, asked) = ([], nil, nil, true) }
                return
            }
            let found = try await gitlab.board(in: space, path: path, id)
            guard mine == turn else { return }
            if board?.id != id { lanes = [:] }
            (boards, board, failure, asked) = (names, found, nil, true)
            await fill(found.columns.filter { lanes[$0.id]?.asked == true })
        } catch is CancellationError {} catch {
            guard mine == turn else { return }
            (failure, asked) = (error as? Failure ?? .unreadable("\(error)"), true)
        }
    }

    /// Another filter is another set of cards in every column.
    func narrow() async {
        let seen = columns.filter { lanes[$0.id] != nil }
        for column in seen { lanes[column.id] = Lane(count: 0) }
        await fill(seen)
    }

    private func fill(_ columns: [Board.Column]) async { await withTaskGroup(of: Void.self) { group in for c in columns { group.addTask { await self.fill(c) } } } }

    func fill(_ column: Board.Column) async {
        guard let board else { return }
        let filter = filter
        lanes[column.id, default: Lane(count: column.count)].busy = true
        do {
            let (count, page) = try await gitlab.cards(in: space, path: path, board.id, column: column.id, filter)
            guard filter == self.filter, self.board?.id == board.id else { return }
            lanes[column.id] = Lane(cards: page.items, next: page.next, count: count, asked: true)
        } catch {
            lanes[column.id]?.busy = false
            guard !(error is CancellationError), filter == self.filter else { return }
            lanes[column.id]?.asked = true
            lanes[column.id]?.failure = error as? Failure ?? .unreadable("\(error)")
        }
    }

    func more(_ column: Board.Column) async {
        guard let board, let lane = lanes[column.id], let next = lane.next, !lane.busy else { return }
        let filter = filter
        lanes[column.id]?.busy = true
        defer { lanes[column.id]?.busy = false }
        guard let (count, page) = try? await gitlab.cards(in: space, path: path, board.id, column: column.id, filter, after: next), filter == self.filter, lanes[column.id]?.next == next else { return }
        let known = Set(lanes[column.id]?.cards.map(\.id) ?? [])
        lanes[column.id]?.cards += page.items.filter { !known.contains($0.id) }
        lanes[column.id]?.next = page.next
        lanes[column.id]?.count = count
    }

    // MARK: cards

    func find(_ address: String) -> (Board.Column, Issue)? {
        for c in columns { if let card = lanes[c.id]?.cards.first(where: { $0.webUrl == address }) { return (c, card) } }
        return nil
    }

    /// Puts a card before another one, or at the end of what is seen of the column.
    func move(_ card: Issue, from: Board.Column, to: Board.Column, before: Issue? = nil, first: Bool = false) {
        guard let board, before?.id != card.id else { return }
        let old = (lanes[from.id], lanes[to.id])
        lanes[from.id]?.cards.removeAll { $0.id == card.id }
        var lane = lanes[to.id] ?? Lane(count: to.count)
        let at = before.flatMap { b in lane.cards.firstIndex { $0.id == b.id } } ?? (first ? 0 : lane.cards.count)
        var moved = card
        moved.state = to.type == "closed" ? "closed" : "opened"
        if from.id != to.id {
            if from.type == "label" { moved.labels?.removeAll { $0.name == from.title } }
            if to.type == "label" { moved.labels = (moved.labels ?? []) + [GitLabAPI.Label(name: to.title, color: to.color ?? "#8E8A9A")] }
            lanes[from.id]?.count -= 1
            lane.count += 1
        } else if lane.cards.count > 0, old.0?.cards.map(\.id) == Array(lane.cards[..<at]).map(\.id) + [card.id] + lane.cards[at...].map(\.id) { lanes[from.id] = old.0; return }
        lane.cards.insert(moved, at: at)
        lanes[to.id] = lane
        let over = at > 0 ? lane.cards[at - 1] : nil, under = at + 1 < lane.cards.count ? lane.cards[at + 1] : nil
        Haptics.tap()
        Task {
            let ok = await work.act { [gitlab] in try await gitlab.move(card, project: card.path, on: board.id, from: from, to: to, over: over, under: under) }
            if !ok { (lanes[from.id], lanes[to.id]) = old }
            // the server may have changed more than the place: labels of one scope, the state
            await fill(from.id == to.id ? [to] : [from, to])
        }
    }

    // MARK: boards and columns

    @discardableResult private func change(_ what: () async throws -> Void) async -> Bool {
        let ok = await work.act(nil, what)
        await load()
        return ok
    }

    func create(_ name: String) async -> Bool {
        var id: Int?
        guard await work.act(nil, { [gitlab, space, path] in id = try await gitlab.createBoard(in: space, path: path, name: name) }) else { return false }
        await load(id)
        return true
    }
    func rename(_ name: String) async -> Bool { guard let id = board?.id else { return false }; return await change { [gitlab] in try await gitlab.rename(board: id, name) } }
    func remove() async { guard let id = board?.id else { return }; await change { [gitlab] in try await gitlab.delete(board: id) } }
    func add(_ label: GitLabAPI.Label) async -> Bool { guard let id = board?.id else { return false }; return await change { [gitlab, space] in try await gitlab.addColumn(to: id, label: label, in: space) } }
    func remove(_ column: Board.Column) async { await change { [gitlab] in try await gitlab.delete(column: column.id) } }

    /// Where a column stands among those that people made, or nil when it can't go that way.
    func place(_ column: Board.Column, by step: Int) -> Int? {
        let own = columns.filter(\.own)
        guard let i = own.firstIndex(where: { $0.id == column.id }), own.indices.contains(i + step) else { return nil }
        return i + step
    }
    func shift(_ column: Board.Column, to place: Int) async { await change { [gitlab] in try await gitlab.move(column: column.id, to: place) } }
}
