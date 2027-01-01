import Foundation
import GitLabAPI

/// Everything a person can set, in one value: it is saved whole, exported to a file and brought to another device.
/// A field this version doesn't know is skipped, and one an older file lacks gets its default.
public struct Preferences: Codable, Sendable, Hashable {
    public enum Look: String, Codable, Sendable, CaseIterable { case system, light, dark }
    public enum Density: String, Codable, Sendable, CaseIterable { case roomy, compact }
    public enum Place: String, Codable, Sendable, CaseIterable { case home, inbox, reviews, issues, projects, pipelines, activity, snippets, duo, admin, profile, settings }
    public enum Card: String, Codable, Sendable, CaseIterable { case attention, reviews, mine, issues, pipelines, projects, activity, places, questions, filters }
    /// What a tab holds: a section, or a filter the person has saved.
    public enum Spot: Codable, Sendable, Hashable {
        case place(Place), filter(UUID)
        var raw: String { switch self { case let .place(p): p.rawValue; case let .filter(id): "filter " + id.uuidString } }
        init?(_ raw: String) {
            if let p = Place(rawValue: raw) { self = .place(p) } else if raw.hasPrefix("filter "), let id = UUID(uuidString: String(raw.dropFirst(7))) { self = .filter(id) } else { return nil }
        }
        public init(from decoder: any Decoder) throws {
            let c = try decoder.singleValueContainer()
            guard let spot = Spot(try c.decode(String.self)) else { throw DecodingError.dataCorruptedError(in: c, debugDescription: "no such tab") }
            self = spot
        }
        public func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(raw) }
        public var place: Place? { if case let .place(p) = self { p } else { nil } }
    }
    /// What shows a followed pipeline on the lock screen: the system's own card of a running task, or ours with stages.
    public enum Following: String, Codable, Sendable, CaseIterable { case system, own }
    /// How an editor steps in: as the file does, or always in one way.
    public enum Indent: String, Codable, Sendable, CaseIterable { case file, two, four, eight, tab }
    /// When pictures are asked for over the network; those that are on the device are always shown.
    public enum Pictures: String, Codable, Sendable, CaseIterable { case always, wifi, never }
    /// Whether something is on from the start: as the merge request says, or as the person always wants it.
    public enum Habit: String, Codable, Sendable, CaseIterable { case asked, always, never }
    public enum Swipe: String, Codable, Sendable, CaseIterable { case done, copyLink, browser, share, none }

    public var look = Look.system
    public var accent = "indigo"
    /// The breath of colour behind a page.
    public var glow = true
    public var density = Density.roomy
    public var haptics = true
    public var codeTheme = "xcode"
    public var codeFace = "jetbrains"
    public var codeSize = 12.0
    public var codeWraps = false
    public var ligatures = true
    public var tabs: [Spot] = [.place(.home), .place(.inbox), .place(.reviews), .place(.projects)]
    public var cards: [Card] = [.attention, .reviews, .mine, .filters, .questions, .pipelines, .projects, .activity, .places]
    /// The cards there were when this was saved: one that came later is shown until it is put away.
    private var known = Card.allCases
    public var start = Place.home
    /// The tab bar shrinks to a button while a list moves. Off: it is in the same place all the time.
    public var folds = false
    public var leading = Swipe.done
    public var trailing = Swipe.copyLink
    public var locked = false
    public var icon: String?
    /// Whether the app looks for news while it is closed. Off until the person asks for it.
    public var notifies = false
    public var news = Todo.Kind.allCases
    /// A failure on the default branch of the person's projects is news too, though GitLab makes no to-do of it.
    public var watchesMain = false
    public var quiet = Quiet()
    public var badge = true
    public var following = Following.system
    /// With the app locked, widgets and notifications say that there is something and not what; this lets them.
    public var shows = false
    public var hides: Bool { locked && !shows }
    /// Titles of what was opened lately, in the system's search on this device.
    public var searchable = true
    /// Whether the model of the device may help.
    public var thinks = true

    // the code
    /// A change in two columns where there is room for them.
    public var splits = false
    /// Blue and orange for what was added and removed: green and red look the same to one man in twelve.
    public var distinct = false
    public var ownThemes: [OwnTheme] = []
    public var indent = Indent.file
    public var invisibles = false
    public var numbers = true
    // what the app does by itself
    /// `28 Dec, 14:03` instead of `3 hr. ago`.
    public var exactDates = false
    /// The inbox shows what waits on every account, and not only on the open one.
    public var allInboxes = false
    public var pictures = Pictures.always
    /// Pages the app has no screen for open over it, not in the browser.
    public var staysInside = false
    public var squash = Habit.asked
    public var removesBranch = Habit.asked
    /// The settings are the same on all the person's devices, through iCloud.
    public var syncs = false

    public init() {}

    /// The same on another device, from a file: the lock belongs to the device, and a file can't take it off.
    public func brought(from other: Preferences) -> Preferences {
        var new = other
        new.locked = locked
        new.shows = shows
        new.notifies = notifies
        new.syncs = syncs
        return new
    }
    /// The same through iCloud, by itself: changing the icon makes the system say so aloud, so that stays with the device too.
    public func arrived(from other: Preferences) -> Preferences {
        var new = brought(from: other)
        new.icon = icon
        return new
    }

    public static let mostTabs = 4

    enum CodingKeys: String, CodingKey {
        case look, accent, glow, density, haptics, codeTheme, codeFace, codeSize, codeWraps, ligatures, tabs, cards, start, leading, trailing, locked, icon, known, notifies, thinks, news, badge, following, searchable, shows, folds
        case splits, distinct, ownThemes, indent, invisibles, numbers, exactDates, allInboxes, pictures, staysInside, squash, removesBranch, watchesMain, quiet, syncs
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ value: inout T) { if let v = try? c.decode(T.self, forKey: key) { value = v } }
        read(.look, &look); read(.accent, &accent); read(.glow, &glow); read(.density, &density); read(.haptics, &haptics)
        read(.codeTheme, &codeTheme); read(.codeFace, &codeFace); read(.codeSize, &codeSize); read(.codeWraps, &codeWraps); read(.ligatures, &ligatures)
        read(.start, &start); read(.leading, &leading); read(.trailing, &trailing); read(.locked, &locked)
        read(.notifies, &notifies); read(.badge, &badge); read(.following, &following); read(.searchable, &searchable); read(.thinks, &thinks); read(.shows, &shows); read(.folds, &folds)
        read(.splits, &splits); read(.distinct, &distinct); read(.ownThemes, &ownThemes); read(.indent, &indent); read(.invisibles, &invisibles); read(.numbers, &numbers)
        read(.exactDates, &exactDates); read(.allInboxes, &allInboxes); read(.pictures, &pictures); read(.staysInside, &staysInside); read(.squash, &squash); read(.removesBranch, &removesBranch)
        read(.watchesMain, &watchesMain); read(.quiet, &quiet); read(.syncs, &syncs)
        if let raw = try? c.decode([String].self, forKey: .news) { news = Self.unique(raw.compactMap(Todo.Kind.init(rawValue:))) }
        icon = try? c.decodeIfPresent(String.self, forKey: .icon)
        // a list keeps the entries this version knows
        if let raw = try? c.decode([String].self, forKey: .tabs) { tabs = Self.unique(raw.compactMap(Spot.init)) }
        if let raw = try? c.decode([String].self, forKey: .cards) {
            cards = Self.unique(raw.compactMap(Card.init(rawValue:)))
            let seen = (try? c.decode([String].self, forKey: .known)) ?? ["attention", "reviews", "mine", "issues", "pipelines", "projects", "activity"]
            cards += Card.allCases.filter { !seen.contains($0.rawValue) && !cards.contains($0) }
        }
        tabs = Array(tabs.prefix(Self.mostTabs))
        if tabs.isEmpty { tabs = Preferences().tabs }
        codeSize = min(24, max(8, codeSize))
    }

    private static func unique<T: Hashable>(_ list: [T]) -> [T] {
        var seen = Set<T>()
        return list.filter { seen.insert($0).inserted }
    }
}
