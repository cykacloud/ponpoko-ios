import Foundation
import GitLabAPI

/// One at a time between processes: whoever makes the file does the work, the others wait until it is gone. A lock of the
/// system would be simpler, but iOS ends an app that is put to sleep while holding one in a shared folder.
public struct Lease: Sendable {
    let file: URL
    /// A file older than this was left by a process that was ended.
    var stale: TimeInterval = 30
    var pause = Duration.milliseconds(150)

    public init(_ name: String, in folder: URL) { file = folder.appending(path: name + ".lease") }

    public func hold(_ work: @Sendable () async throws -> Void) async throws {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        var mine = false
        for _ in 0..<Int(stale / 0.15) + 2 {
            if take() { mine = true; break }
            if let made = (try? FileManager.default.attributesOfItem(atPath: file.path(percentEncoded: false)))?[.creationDate] as? Date, abs(made.timeIntervalSinceNow) > stale { try? FileManager.default.removeItem(at: file); continue }
            try await Task.sleep(for: pause)
        }
        // without a file to hold (a full disk) the work is still done: a rare double exchange is better than none
        defer { if mine { try? FileManager.default.removeItem(at: file) } }
        try await Awake.during("credential", work)
    }

    private func take() -> Bool {
        let fd = open(file.path(percentEncoded: false), O_CREAT | O_EXCL | O_WRONLY, 0o600)
        guard fd >= 0 else { return false }
        close(fd)
        return true
    }
}

/// Asks the system not to put the process to sleep in the middle of something short that can't be done twice.
enum Awake {
    static func during(_ reason: String, _ work: @Sendable () async throws -> Void) async rethrows {
        #if os(iOS)
        let done = DispatchSemaphore(value: 0)
        ProcessInfo.processInfo.performExpiringActivity(withReason: reason) { expired in if expired { done.signal() } else { done.wait() } }
        defer { done.signal() }
        #endif
        try await work()
    }
}

public extension Kept {
    /// The Keychain, with a lease where several processes share it.
    init(_ keychain: Keychain, _ id: UUID, folder: URL?) {
        self.init(read: { keychain.credential(for: id) }, write: { try? keychain.save($0, for: id) },
                  alone: { work in if let folder { try await Lease("renew-" + id.uuidString, in: folder).hold(work) } else { try await work() } })
    }
}
