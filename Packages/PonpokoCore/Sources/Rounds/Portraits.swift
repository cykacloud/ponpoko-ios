import CryptoKit
import Foundation
import GitLabAPI
import ImageIO
import UniformTypeIdentifiers

/// People's pictures for a widget: small, because a widget has little memory, and kept, because it is drawn often.
public struct Portraits: Sendable {
    let folder: URL
    var side = 84
    var life: TimeInterval = 7 * 86400
    public init(in folder: URL) { self.folder = folder.appending(path: "Portraits") }

    /// Those of the first few; one that can't be had is left out, and its letters stand for it.
    public func of(_ people: [User?], _ gitlab: GitLab) async -> [String: Data] {
        var addresses: [String] = []
        for case let address? in people.map({ $0?.avatarUrl }) where !addresses.contains(address) { addresses.append(address) }
        return await withTaskGroup(of: (String, Data?).self) { group in
            for a in addresses.prefix(8) { group.addTask { (a, await one(a, gitlab)) } }
            return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
    }

    private func one(_ address: String, _ gitlab: GitLab) async -> Data? {
        guard let url = gitlab.instance.resolve(address) else { return nil }
        let file = folder.appending(path: SHA256.hash(data: Data(url.absoluteString.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined())
        let made = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        if let made, made.timeIntervalSinceNow > -life, let kept = try? Data(contentsOf: file) { return kept }
        guard let whole = try? await gitlab.bytes(url), let small = Self.small(whole, side: side) else { return try? Data(contentsOf: file) }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? small.write(to: file, options: .atomic)
        return small
    }

    static func small(_ data: Data, side: Int) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: side] as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(target, image, nil)
        return CGImageDestinationFinalize(target) ? out as Data : nil
    }
}
