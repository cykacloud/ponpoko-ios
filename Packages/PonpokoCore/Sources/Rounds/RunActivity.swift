#if os(iOS)
import ActivityKit
import Foundation
import GitLabAPI

/// A followed pipeline on the lock screen and in the Dynamic Island. Nobody pushes to it: the app brings it up to date
/// while it may run, and in between the bar moves by itself, by how long such pipelines take.
public struct RunActivity: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var status: String
        /// Each stage's state, in order.
        public var stages: [String]
        public var stage: String?
        public var done: Int
        public var all: Int
        public var start: Date?
        public var due: Date?
        public var share: Double
        public var length: Double?
        public var at: Date
    }

    public var account: UUID
    public var pipeline: Int
    public var name: String
    public var ref: String?
    public var title: String?
    public var address: URL
    /// The app is locked: the card says how it goes and not what it is.
    public var hidden: Bool

    public init(_ run: Followed, address: URL, hidden: Bool) {
        account = run.account
        pipeline = run.pipeline
        name = run.name
        ref = run.ref.map(Ref.short)
        title = run.title
        self.address = address
        self.hidden = hidden
    }
}

public extension RunActivity.ContentState {
    init(_ flow: Flow, typical: Double?, now: Date = .now) {
        status = flow.pipeline.status
        stages = flow.stages.map(\.status)
        stage = flow.current?.name
        done = flow.finished
        all = flow.counted.count
        start = flow.pipeline.startedAt
        due = flow.due(typical: typical, now: now)
        share = flow.share(typical: typical, now: now)
        length = flow.pipeline.duration
        at = now
    }
}
#endif
