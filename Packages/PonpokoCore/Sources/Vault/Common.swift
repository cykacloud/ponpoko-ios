import Foundation

/// What the app and its widgets both see: a folder, and the name of a group in the Keychain. It needs an App Group in the
/// signature, and whoever signs the app may have given the group another name or left it out: then there is none, and
/// the widgets say so.
public struct Common: Sendable, Hashable {
    public static let name = "group.cloud.cyka.ponpoko"
    public static let shared = find()

    public let group: String
    public let folder: URL

    public init(group: String, folder: URL) { self.group = group; self.folder = folder }

    static func find(_ bundle: Bundle = .main, container: (String) -> URL? = { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }) -> Common? {
        let profile = bundle.url(forResource: "embedded", withExtension: "mobileprovision").flatMap { try? Data(contentsOf: $0) }.flatMap(entitlements)
        for name in names(known: bundle.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? [], profile: profile) {
            if let folder = container(name) { return Common(group: name, folder: folder.appending(path: "Ponpoko")) }
        }
        return nil
    }

    /// Ours, then what AltStore and SideStore write into the app, then whatever the profile allows: those that keep our
    /// name inside first.
    static func names(known: [String], profile: [String: Any]?) -> [String] {
        let allowed = (profile?["com.apple.security.application-groups"] as? [String] ?? []).filter { !$0.contains("*") }
        let team = (profile?["com.apple.developer.team-identifier"] as? String).map { [name + "." + $0] } ?? []
        var seen = Set<String>()
        return ([name] + known + team + allowed.sorted { $0.contains("ponpoko") && !$1.contains("ponpoko") }).filter { seen.insert($0).inserted }
    }

    /// The profile is a signed envelope with a plist inside, in plain text.
    public static func entitlements(_ profile: Data) -> [String: Any]? {
        guard let from = profile.range(of: Data("<?xml".utf8)), let to = profile.range(of: Data("</plist>".utf8), in: from.lowerBound..<profile.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: profile[from.lowerBound..<to.upperBound], format: nil) as? [String: Any]
        else { return nil }
        return plist["Entitlements"] as? [String: Any]
    }
}
