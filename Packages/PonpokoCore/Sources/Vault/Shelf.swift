import Foundation

/// A value in a file, written whole or not at all.
public struct Shelf<Value: Codable & Sendable>: Sendable {
    public let file: URL

    public init(_ name: String, in folder: URL) { file = folder.appending(path: name + ".json") }

    public func read() -> Value? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }

    public func write(_ value: Value) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        var options: Data.WritingOptions = [.atomic]
        #if os(iOS)
        options.insert(.completeFileProtectionUntilFirstUserAuthentication)
        #endif
        try JSONEncoder().encode(value).write(to: file, options: options)
    }

    public func remove() { try? FileManager.default.removeItem(at: file) }
}
