import Foundation
import GitLabAPI
import SwiftUI
import Texts

// What the app says about GitLab's words: states, troubles, times.

public enum Ago {
    private static var made: (Locale, RelativeDateTimeFormatter)?

    public static func words(_ date: Date, now: Date = .now) -> String {
        if Paint.shared.exactDates { return exact(date, now) }
        if abs(date.timeIntervalSince(now)) < 45 { return T.commonNow }
        if let made, made.0 == T.locale { return made.1.localizedString(for: date, relativeTo: now) }
        let f = RelativeDateTimeFormatter()
        f.locale = T.locale
        f.unitsStyle = .short
        f.dateTimeStyle = .named
        made = (T.locale, f)
        return f.localizedString(for: date, relativeTo: now)
    }

    /// The hour of today, the day and the hour of this year, the day of another one.
    public static func exact(_ date: Date, _ now: Date = .now) -> String {
        let calendar = Calendar.current, style = Date.FormatStyle(locale: T.locale)
        if calendar.isDate(date, inSameDayAs: now) { return date.formatted(style.hour().minute()) }
        return date.formatted(calendar.component(.year, from: date) == calendar.component(.year, from: now) || abs(date.timeIntervalSince(now)) < 60 * 86400 ? style.day().month().hour().minute() : style.day().month().year())
    }

    /// 1:04, 12:30, 1:02:07
    public static func length(_ seconds: Double) -> String {
        let s = Int(seconds.rounded())
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }

    /// `19 hr, 51 min`, `5 days, 9 hr`: how long people take, where a clock would say 129:36:00.
    public static func roughly(_ seconds: Double) -> String { Duration.seconds(seconds.rounded()).formatted(.units(allowed: [.days, .hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2).locale(T.locale)) }

    /// `1 hr, 30 min`: a limit, not a clock.
    public static func span(_ seconds: Int) -> String { Duration.seconds(seconds).formatted(.units(allowed: [.days, .hours, .minutes, .seconds], width: .abbreviated).locale(T.locale)) }

    public static func full(_ date: Date) -> String { date.formatted(.dateTime.day().month().year().hour().minute().locale(T.locale)) }
}

/// `2026-12-31`, a day without an hour.
public enum Day {
    public static func date(_ text: String) -> Date? { try? Date(text, strategy: .iso8601.year().month().day()) }
    public static func words(_ text: String) -> String { date(text)?.formatted(Date.FormatStyle(locale: T.locale, timeZone: .gmt).day().month()) ?? text }
    /// The same day by the person's own clock, for a calendar on the screen.
    public static func local(_ text: String) -> Date? { try? Date(text, strategy: Date.ISO8601FormatStyle(timeZone: .current).year().month().day()) }
    public static func text(_ date: Date) -> String { date.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day()) }
    /// 8 Dec – 7 Jan, or the one end that is known.
    public static func span(_ from: String?, _ to: String?) -> String? {
        switch (from, to) { case let (a?, b?): "\(words(a)) – \(words(b))"; case let (a?, nil): T.daySince(day: words(a)); case let (nil, b?): T.dayUntil(day: words(b)); default: nil }
    }
    /// Whole days from today; negative when it has passed.
    public static func left(_ text: String) -> Int? {
        let calendar = Calendar.current
        return local(text).flatMap { calendar.dateComponents([.day], from: calendar.startOfDay(for: .now), to: calendar.startOfDay(for: $0)).day }
    }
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

/// How much somebody may do.
public enum Rank {
    public static func words(_ level: Int) -> String {
        switch level {
        case 0: T.rankNobody
        case 5: T.rankMinimal
        case 10: T.rankGuest
        case 15: T.rankPlanner
        case 20: T.rankReporter
        case 30: T.rankDeveloper
        case 40: T.rankMaintainer
        case 50: T.rankOwner
        case 60: T.rankAdmin
        default: String(level)
        }
    }
    /// Of a door, not of a person: "Maintainers".
    public static func many(_ level: Int) -> String {
        switch level { case 0: T.rankNobody; case 30: T.rankDevelopers; case 40: T.rankMaintainers; case 60: T.rankAdmins; default: words(level) }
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
        case "blocked": .hourglass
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
        case "pending", "waiting_for_resource", "waiting_for_callback", "canceling", "blocked": Theme.warn
        default: Color.gray
        }
    }
    /// What its page glows with.
    public var glow: Color { color }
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
        case "blocked": T.statusBlocked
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
    public init(_ status: Status, size: CGFloat = 20) { self.status = status; self.size = size }

    public var body: some View {
        IconView(status.icon, size: size, weight: status.spins ? .semibold : .regular)
            .foregroundStyle(status.color)
            .symbolEffect(.rotate.clockwise.byLayer, options: .repeat(.continuous), isActive: status.spins && !still)
            .contentTransition(.symbolEffect(.replace))
            .animation(.snappy, value: status)
            .accessibilityHidden(false)
            .accessibilityElement()
            .accessibilityLabel(status.word)
    }
}

/// A merge request's state: its word, its picture, its colour. The page of one glows with it.
public struct ReviewState {
    public var word: String
    public var icon: Icon
    public var color: Color
    public init(_ state: String, draft: Bool = false) {
        (word, icon, color) = switch state {
        case "merged": (T.stateMerged, .gitMerge, Theme.merged)
        case "closed": (T.stateClosed, .gitPullRequestClosed, Theme.bad)
        case "locked": (T.stateLocked, .lock, Color.gray)
        default: draft ? (T.stateDraft, .gitPullRequestDraft, Color.gray) : (T.stateOpen, .gitPullRequest, Theme.ok)
        }
    }
}

/// A state as a filled capsule: the first thing on its page.
public struct StatePill: View {
    var word: String
    var icon: Icon
    var color: Color
    public init(_ state: String, draft: Bool = false) { let s = ReviewState(state, draft: draft); self.init(s.word, s.icon, s.color) }
    public init(_ word: String, _ icon: Icon, _ color: Color) { self.word = word; self.icon = icon; self.color = color }
    public var body: some View {
        HStack(spacing: 5) { Image(icon: icon).imageScale(.small); Text(word) }
            .font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.75)
            .padding(.horizontal, 12).padding(.vertical, 6).background(color.deep, in: .capsule)
            .accessibilityElement(children: .combine)
    }
}

public struct LabelChip: View {
    var label: GitLabAPI.Label
    public init(_ label: GitLabAPI.Label) { self.label = label }
    public var body: some View {
        // `scope::value` is one of several that exclude each other
        let parts = label.name.components(separatedBy: "::")
        let color = Color(css: label.color) ?? Color.secondary.opacity(0.6)
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8)
            if parts.count > 1 { Text(parts.dropLast().joined(separator: "::")).foregroundStyle(.secondary) }
            Text(parts.last ?? label.name).foregroundStyle(.primary)
        }
        .font(.footnote)
        .lineLimit(1)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(color.opacity(0.18), in: .capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label.name)
    }
}

/// An issue's state as a glyph: what is a part of another has a box instead of a ring.
public struct IssueMark: View {
    var open: Bool
    var task: Bool
    var incident: Bool
    var size: CGFloat
    public init(_ issue: Issue, size: CGFloat = 26) { self.init(open: issue.state == "opened", task: issue.issueType == "task", incident: issue.issueType == "incident", size: size) }
    public init(open: Bool, task: Bool = false, incident: Bool = false, size: CGFloat = 26) { self.open = open; self.task = task; self.incident = incident; self.size = size }
    public var body: some View {
        IconView(incident && open ? .alertTriangle : open ? (task ? .square : .circleDot) : (task ? .squareCheckFilled : .circleCheckFilled), size: size)
            .foregroundStyle(open ? (incident ? Theme.bad : Theme.ok) : Theme.merged)
            .accessibilityHidden(false).accessibilityLabel(incident ? "\(T.typeIncident), \(open ? T.stateOpen : T.stateClosed)" : open ? T.stateOpen : T.stateClosed)
    }
}

/// How much of something is done, as a line.
public struct ProgressLine: View {
    var done: Int
    var all: Int
    public init(_ done: Int, of all: Int) { self.done = done; self.all = all }
    public var body: some View {
        ProgressView(value: Double(min(done, all)), total: Double(max(all, 1))).tint(done == all && all > 0 ? Theme.merged : Theme.ok)
            .accessibilityLabel(T.progressLabel).accessibilityValue(T.progressDone(all: String(all), done: String(done)))
    }
}
