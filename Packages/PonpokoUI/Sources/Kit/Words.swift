import Design
import Foundation
import GitLabAPI
import SwiftUI
import Texts

// What the app says about GitLab's words: states, troubles, times.

public enum Ago {
    private static var made: (Locale, RelativeDateTimeFormatter)?

    public static func words(_ date: Date, now: Date = .now) -> String {
        if abs(date.timeIntervalSince(now)) < 45 { return T.commonNow }
        if let made, made.0 == T.locale { return made.1.localizedString(for: date, relativeTo: now) }
        let f = RelativeDateTimeFormatter()
        f.locale = T.locale
        f.unitsStyle = .short
        f.dateTimeStyle = .named
        made = (T.locale, f)
        return f.localizedString(for: date, relativeTo: now)
    }

    /// 1:04, 12:30, 1:02:07
    public static func length(_ seconds: Double) -> String {
        let s = Int(seconds.rounded())
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }

    public static func full(_ date: Date) -> String { date.formatted(.dateTime.day().month().year().hour().minute().locale(T.locale)) }
}

/// `2026-12-31`, a day without an hour.
public enum Day {
    public static func date(_ text: String) -> Date? { try? Date(text, strategy: .iso8601.year().month().day()) }
    public static func words(_ text: String) -> String { date(text)?.formatted(Date.FormatStyle(locale: T.locale, timeZone: .gmt).day().month()) ?? text }
    public static func isPast(_ text: String) -> Bool { date(text).map { $0 < Calendar.current.startOfDay(for: .now) } ?? false }
}

public func bytes(_ count: Int) -> String { Int64(count).formatted(.byteCount(style: .file).locale(T.locale)) }

@MainActor public extension Failure {
    var title: String {
        switch self {
        case .offline: T.errorOffline
        case .signedOut: T.errorSignedOut
        case .forbidden: T.errorForbidden
        case .notFound: T.errorNotFound
        case .conflict: T.errorConflict
        case .invalid: T.errorInvalid
        case .busy: T.errorBusy
        case .server: T.errorServer
        case .unreadable, .notGitLab: T.errorUnreadable
        }
    }

    /// What to say in full: the server's own words when it gave any.
    var words: String {
        switch self {
        case .offline: T.errorOfflineText
        case .signedOut: T.errorSignedOutText
        case let .forbidden(message, scope): scope ? T.errorScopeText : message ?? T.errorForbiddenText
        case .notFound: T.errorNotFoundText
        case let .conflict(message): message ?? T.errorConflictText
        case let .invalid(message): message
        case let .busy(until): until.map { T.errorBusyUntil(time: Ago.words($0)) } ?? T.errorBusyText
        case let .server(status, message): message ?? T.errorServerText(code: String(status))
        case .unreadable: T.errorUnreadableText
        case .notGitLab: T.errorNotGitLab
        }
    }

    var icon: Icon {
        switch self {
        case .offline: .wifiOff
        case .signedOut: .key
        case .forbidden: .lock
        case .notFound: .moodEmpty
        case .busy: .hourglass
        default: .alertTriangle
        }
    }
}

/// A pipeline's or a job's state.
public struct Status: Hashable {
    public var raw: String
    public init(_ raw: String) { self.raw = raw }

    public var icon: Icon {
        switch raw {
        case "success": .circleCheckFilled
        case "failed": .circleXFilled
        case "running", "preparing", "canceling": .progress
        case "pending", "waiting_for_resource", "waiting_for_callback", "created": .clockPause
        case "manual": .playerPlay
        case "scheduled": .clock
        case "skipped": .playerSkipForward
        default: .circleMinus
        }
    }
    public var color: Color {
        switch raw {
        case "success": Theme.ok
        case "failed": Theme.bad
        case "running", "preparing": Theme.run
        case "pending", "waiting_for_resource", "waiting_for_callback", "canceling": Theme.warn
        default: Theme.text3
        }
    }
    public var word: String {
        switch raw {
        case "success": T.statusSuccess
        case "failed": T.statusFailed
        case "running": T.statusRunning
        case "preparing": T.statusPreparing
        case "pending": T.statusPending
        case "waiting_for_resource", "waiting_for_callback": T.statusWaiting
        case "created": T.statusCreated
        case "manual": T.statusManual
        case "scheduled": T.statusScheduled
        case "skipped": T.statusSkipped
        case "canceling": T.statusCanceling
        case "canceled": T.statusCanceled
        default: raw
        }
    }
    public var spins: Bool { raw == "running" || raw == "preparing" }
    public var going: Bool { ["created", "waiting_for_resource", "preparing", "waiting_for_callback", "pending", "running", "canceling"].contains(raw) }
}

public struct StatusMark: View {
    @Environment(\.accessibilityReduceMotion) private var still
    var status: Status
    var size: CGFloat
    @State private var turning = false
    public init(_ status: Status, size: CGFloat = 20) { self.status = status; self.size = size }

    public var body: some View {
        IconView(status.icon, size: size)
            .foregroundStyle(status.color)
            .rotationEffect(.degrees(turning && status.spins ? 360 : 0))
            .animation(turning && status.spins ? .linear(duration: 2.4).repeatForever(autoreverses: false) : nil, value: turning)
            .onAppear { turning = !still }
            .accessibilityHidden(false)
            .accessibilityElement()
            .accessibilityLabel(status.word)
    }
}

/// A merge request's state as a word on a colour.
public struct StatePill: View {
    var state: String
    var draft: Bool
    public init(_ state: String, draft: Bool = false) { self.state = state; self.draft = draft }
    public var body: some View {
        switch state {
        case "merged": Pill(T.stateMerged, .gitMerge, color: Theme.merged)
        case "closed": Pill(T.stateClosed, .gitPullRequestClosed, color: Theme.bad)
        case "locked": Pill(T.stateLocked, .lock, color: Theme.text3)
        default: draft ? Pill(T.stateDraft, .gitPullRequestDraft, color: Theme.text2) : Pill(T.stateOpen, .gitPullRequest, color: Theme.ok)
        }
    }
}

public struct LabelChip: View {
    var label: GitLabAPI.Label
    public init(_ label: GitLabAPI.Label) { self.label = label }
    public var body: some View {
        // `scope::value` is one of several that exclude each other
        let parts = label.name.components(separatedBy: "::")
        let color = Color(css: label.color) ?? Theme.text3
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8)
            if parts.count > 1 { Text(parts.dropLast().joined(separator: "::")).foregroundStyle(Theme.text3) }
            Text(parts.last ?? label.name).foregroundStyle(Theme.text)
        }
        .font(Onest.caption.weight(.medium))
        .lineLimit(1)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(color.opacity(0.16), in: .capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label.name)
    }
}
