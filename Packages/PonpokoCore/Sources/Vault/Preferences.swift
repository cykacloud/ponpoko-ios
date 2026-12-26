import Foundation

/// Everything a person can set, in one value: it is saved whole, exported to a file and brought to another device.
/// A field this version doesn't know is skipped, and one an older file lacks gets its default.
public struct Preferences: Codable, Sendable, Hashable {
    public enum Look: String, Codable, Sendable, CaseIterable { case system, light, dark }
    public enum Density: String, Codable, Sendable, CaseIterable { case roomy, compact }
    public enum Place: String, Codable, Sendable, CaseIterable { case home, inbox, reviews, issues, projects, pipelines, activity, settings }
    public enum Card: String, Codable, Sendable, CaseIterable { case attention, reviews, mine, issues, pipelines, projects, activity }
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
    public var tabs: [Place] = [.home, .inbox, .reviews, .projects]
    public var cards: [Card] = [.attention, .reviews, .mine, .pipelines, .projects, .activity]
    public var start = Place.home
    public var leading = Swipe.done
    public var trailing = Swipe.copyLink
    public var locked = false
    public var icon: String?
    /// nil follows the system.
    public var language: String?

    public init() {}

    public static let mostTabs = 4

    enum CodingKeys: String, CodingKey {
        case look, accent, glow, density, haptics, codeTheme, codeFace, codeSize, codeWraps, ligatures, tabs, cards, start, leading, trailing, locked, icon, language
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ value: inout T) { if let v = try? c.decode(T.self, forKey: key) { value = v } }
        read(.look, &look); read(.accent, &accent); read(.glow, &glow); read(.density, &density); read(.haptics, &haptics)
        read(.codeTheme, &codeTheme); read(.codeFace, &codeFace); read(.codeSize, &codeSize); read(.codeWraps, &codeWraps); read(.ligatures, &ligatures)
        read(.start, &start); read(.leading, &leading); read(.trailing, &trailing); read(.locked, &locked)
        icon = try? c.decodeIfPresent(String.self, forKey: .icon)
        language = try? c.decodeIfPresent(String.self, forKey: .language)
        // a list keeps the entries this version knows
        if let raw = try? c.decode([String].self, forKey: .tabs) { tabs = Self.unique(raw.compactMap(Place.init(rawValue:))) }
        if let raw = try? c.decode([String].self, forKey: .cards) { cards = Self.unique(raw.compactMap(Card.init(rawValue:))) }
        tabs = Array(tabs.prefix(Self.mostTabs))
        if tabs.isEmpty { tabs = Preferences().tabs }
        codeSize = min(24, max(8, codeSize))
    }

    private static func unique<T: Hashable>(_ list: [T]) -> [T] {
        var seen = Set<T>()
        return list.filter { seen.insert($0).inserted }
    }
}
