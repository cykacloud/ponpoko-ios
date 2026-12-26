import Foundation
import SQLite3

/// Answers of the server as they came, so a screen opens at once and without a connection. One SQLite file, not backed
/// up; it may be thrown away at any time.
public actor Cache {
    public struct Kept: Sendable { public var data: Data; public var at: Date }

    private let db: Handle
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    private final class Handle: @unchecked Sendable {
        var pointer: OpaquePointer?
        deinit { sqlite3_close_v2(pointer) }
    }

    /// nil when the file can't be opened, and then nothing is kept: the app works all the same.
    public init?(file: URL) {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let h = Handle()
        var flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        #if os(iOS)
        flags |= SQLITE_OPEN_FILEPROTECTION_COMPLETEUNTILFIRSTUSERAUTHENTICATION
        #endif
        guard sqlite3_open_v2(file.path, &h.pointer, flags, nil) == SQLITE_OK else { return nil }
        let setup = """
        PRAGMA journal_mode = WAL;
        CREATE TABLE IF NOT EXISTS kept (account TEXT NOT NULL, key TEXT NOT NULL, at REAL NOT NULL, body BLOB NOT NULL, PRIMARY KEY (account, key)) WITHOUT ROWID;
        CREATE INDEX IF NOT EXISTS kept_at ON kept (at);
        """
        guard sqlite3_exec(h.pointer, setup, nil, nil, nil) == SQLITE_OK else { return nil }
        var url = file
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
        db = h
    }

    private func run<T>(_ sql: String, _ bind: (OpaquePointer) -> Void, _ read: (OpaquePointer) -> T?) -> T? {
        var s: OpaquePointer?
        guard sqlite3_prepare_v2(db.pointer, sql, -1, &s, nil) == SQLITE_OK, let s else { return nil }
        defer { sqlite3_finalize(s) }
        bind(s)
        return sqlite3_step(s) == SQLITE_ROW ? read(s) : nil
    }

    private static func text(_ s: OpaquePointer, _ i: Int32, _ v: String) { sqlite3_bind_text(s, i, v, -1, transient) }

    public func find(_ key: String, of account: UUID) -> Kept? {
        run("SELECT body, at FROM kept WHERE account = ? AND key = ?", { Self.text($0, 1, account.uuidString); Self.text($0, 2, key) }) { s in
            guard let bytes = sqlite3_column_blob(s, 0) else { return Kept(data: Data(), at: Date(timeIntervalSince1970: sqlite3_column_double(s, 1))) }
            return Kept(data: Data(bytes: bytes, count: Int(sqlite3_column_bytes(s, 0))), at: Date(timeIntervalSince1970: sqlite3_column_double(s, 1)))
        }
    }

    public func keep(_ data: Data, as key: String, of account: UUID, at: Date = Date()) {
        // a huge log or diff is read again rather than kept
        guard data.count < 8_000_000 else { return }
        let _: Void? = run("INSERT OR REPLACE INTO kept (account, key, at, body) VALUES (?, ?, ?, ?)", { s in
            Self.text(s, 1, account.uuidString)
            Self.text(s, 2, key)
            sqlite3_bind_double(s, 3, at.timeIntervalSince1970)
            _ = data.withUnsafeBytes { sqlite3_bind_blob64(s, 4, $0.baseAddress, UInt64($0.count), Self.transient) }
        }) { _ in }
    }

    public func forget(_ account: UUID) {
        let _: Void? = run("DELETE FROM kept WHERE account = ?", { Self.text($0, 1, account.uuidString) }) { _ in }
    }

    public func forgetAll() { sqlite3_exec(db.pointer, "DELETE FROM kept; VACUUM;", nil, nil, nil) }

    /// Oldest first, until what is left fits.
    public func trim(to bytes: Int = 200_000_000) {
        while size > bytes {
            guard sqlite3_exec(db.pointer, "DELETE FROM kept WHERE (account, key) IN (SELECT account, key FROM kept ORDER BY at LIMIT 200);", nil, nil, nil) == SQLITE_OK,
                  sqlite3_changes(db.pointer) > 0 else { return }
        }
    }

    public var size: Int { run("SELECT COALESCE(SUM(LENGTH(body)), 0) FROM kept", { _ in }) { Int(sqlite3_column_int64($0, 0)) } ?? 0 }
}
