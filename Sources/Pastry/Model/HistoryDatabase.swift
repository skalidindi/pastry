import Foundation
import SQLite3

/// Pastry's history on disk: one SQLite file, `history.sqlite`, next to the `images` folder.
///
/// Each clip is a row. Columns hold what queries need (`id`, `date`, `kind`, `expires_at`); `data` holds the whole
/// clip as JSON, so adding a field to `Clip` needs no migration, and the rich text bytes sit in their own column
/// rather than as Base64 inside the JSON. The `pastry` command reads `data` on its own (`PastryCLI/History.swift`),
/// so keep the table and column names in sync with it.
///
/// Uses the default rollback journal, not WAL, so the database stays one file. That matters when it lives in a
/// folder that a sync service copies.
///
/// `@unchecked Sendable`: after init, every use of the SQLite handle runs on `queue`, a serial queue.
final class HistoryDatabase: @unchecked Sendable {
    static let fileName = "history.sqlite"
    static let legacyFileName = "history.json"

    struct Contents {
        var clips: [Clip] = []
        var pinboards: [Pinboard] = []
    }

    enum Failure: LocalizedError {
        case sqlite(String)
        var errorDescription: String? {
            if case .sqlite(let message) = self { return "Couldn't open the history database: \(message)" }
            return nil
        }
    }

    static func exists(in directory: URL) -> Bool {
        let fm = FileManager.default
        return fm.fileExists(atPath: directory.appendingPathComponent(fileName).path)
            || fm.fileExists(atPath: directory.appendingPathComponent(legacyFileName).path)
    }

    private var handle: OpaquePointer?
    /// SQLite calls run here, one at a time.
    private let queue = DispatchQueue(label: "dev.pastry.history-db", qos: .utility)
    private let directory: URL

    /// Opens or creates the database. If it's empty and an older `history.json` is there, imports it and renames
    /// the file to `history.json.bak`.
    init(directory: URL) throws {
        self.directory = directory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let path = directory.appendingPathComponent(Self.fileName).path
        guard
            sqlite3_open_v2(path, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil)
                == SQLITE_OK
        else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown error"
            sqlite3_close(handle)
            throw Failure.sqlite(message)
        }
        sqlite3_busy_timeout(handle, 3000)
        try exec(
            """
            PRAGMA synchronous = NORMAL;
            CREATE TABLE IF NOT EXISTS clips (
              id TEXT PRIMARY KEY, date REAL NOT NULL, kind TEXT NOT NULL, expires_at REAL,
              data TEXT NOT NULL, rtf BLOB);
            CREATE INDEX IF NOT EXISTS clips_date ON clips (date DESC);
            CREATE TABLE IF NOT EXISTS pinboards (id TEXT PRIMARY KEY, ord INTEGER NOT NULL, data TEXT NOT NULL);
            PRAGMA user_version = 1;
            """)
        try importLegacyIfNeeded()
    }

    deinit { sqlite3_close(handle) }

    // MARK: Reading

    /// Everything saved, newest clip first.
    func load() -> Contents {
        queue.sync {
            var contents = Contents()
            let decoder = JSONDecoder()
            forEachRow("SELECT data, rtf FROM clips ORDER BY date DESC") { statement in
                guard let data = Self.text(statement, 0).flatMap({ Data($0.utf8) }),
                    var clip = try? decoder.decode(Clip.self, from: data)
                else { return }
                if sqlite3_column_type(statement, 1) == SQLITE_BLOB, let bytes = sqlite3_column_blob(statement, 1) {
                    clip.rtf = Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, 1)))
                }
                contents.clips.append(clip)
            }
            forEachRow("SELECT data FROM pinboards ORDER BY ord") { statement in
                if let data = Self.text(statement, 0).flatMap({ Data($0.utf8) }),
                    let board = try? decoder.decode(Pinboard.self, from: data)
                {
                    contents.pinboards.append(board)
                }
            }
            return contents
        }
    }

    // MARK: Writing

    /// Saves changes in one transaction: clips to add or update, ids to remove, and, when given, the full
    /// pinboard list. With `wait`, returns once it's on disk.
    func write(upserts: [Clip], deletes: [UUID], pinboards: [Pinboard]?, wait: Bool = false) {
        let work: @Sendable () -> Void = {
            do {
                try self.exec("BEGIN")
            } catch {
                Log.storage.error("Couldn't start a save: \(error.localizedDescription, privacy: .public)")
                return
            }
            do {
                let encoder = JSONEncoder()
                for clip in upserts { try self.upsert(clip, encoder: encoder) }
                for id in deletes { try self.run("DELETE FROM clips WHERE id = ?", [.text(id.uuidString)]) }
                if let pinboards {
                    try self.exec("DELETE FROM pinboards")
                    for (i, board) in pinboards.enumerated() {
                        let json = try Self.json(board, encoder)
                        try self.run(
                            "INSERT INTO pinboards (id, ord, data) VALUES (?, ?, ?)",
                            [.text(board.id.uuidString), .int(i), .text(json)])
                    }
                }
                try self.exec("COMMIT")
            } catch {
                Log.storage.error(
                    "Save failed, \(upserts.count) changes rolled back: \(error.localizedDescription, privacy: .public)"
                )
                try? self.exec("ROLLBACK")
            }
        }
        if wait { queue.sync(execute: work) } else { queue.async(execute: work) }
    }

    private func upsert(_ clip: Clip, encoder: JSONEncoder) throws {
        var bare = clip
        bare.rtf = nil
        let json = try Self.json(bare, encoder)
        try run(
            "INSERT OR REPLACE INTO clips (id, date, kind, expires_at, data, rtf) VALUES (?, ?, ?, ?, ?, ?)",
            [
                .text(clip.id.uuidString), .double(clip.date.timeIntervalSince1970), .text(clip.kind.rawValue),
                clip.expiresAt.map { .double($0.timeIntervalSince1970) } ?? .null, .text(json),
                clip.rtf.map { .blob($0) } ?? .null,
            ])
    }

    // MARK: Moving from history.json

    private func importLegacyIfNeeded() throws {
        let legacy = directory.appendingPathComponent(Self.legacyFileName)
        guard load().clips.isEmpty, let data = try? Data(contentsOf: legacy) else { return }
        struct Legacy: Decodable {
            var clips: [Clip]
            var pinboards: [Pinboard]
        }
        guard let old = try? JSONDecoder().decode(Legacy.self, from: data) else { return }
        write(upserts: old.clips, deletes: [], pinboards: old.pinboards, wait: true)
        let backup = directory.appendingPathComponent(Self.legacyFileName + ".bak")
        try? FileManager.default.removeItem(at: backup)
        try? FileManager.default.moveItem(at: legacy, to: backup)
    }

    // MARK: SQLite helpers

    private enum Value {
        case text(String)
        case int(Int)
        case double(Double)
        case blob(Data)
        case null
    }

    private static func json<T: Encodable>(_ value: T, _ encoder: JSONEncoder) throws -> String {
        String(bytes: try encoder.encode(value), encoding: .utf8) ?? "{}"
    }

    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    private func exec(_ sql: String) throws {
        var error: UnsafeMutablePointer<CChar>?
        guard sqlite3_exec(handle, sql, nil, nil, &error) == SQLITE_OK else {
            let message = error.map { String(cString: $0) } ?? "unknown error"
            sqlite3_free(error)
            throw Failure.sqlite(message)
        }
    }

    private func run(_ sql: String, _ values: [Value]) throws {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else {
            throw Failure.sqlite(String(cString: sqlite3_errmsg(handle)))
        }
        defer { sqlite3_finalize(statement) }
        for (i, value) in values.enumerated() {
            let index = Int32(i + 1)
            switch value {
            case .text(let s): sqlite3_bind_text(statement, index, s, -1, Self.transient)
            case .int(let n): sqlite3_bind_int64(statement, index, Int64(n))
            case .double(let d): sqlite3_bind_double(statement, index, d)
            case .blob(let data):
                _ = data.withUnsafeBytes {
                    sqlite3_bind_blob(statement, index, $0.baseAddress, Int32(data.count), Self.transient)
                }
            case .null: sqlite3_bind_null(statement, index)
            }
        }
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw Failure.sqlite(String(cString: sqlite3_errmsg(handle)))
        }
    }

    private func forEachRow(_ sql: String, _ body: (OpaquePointer) -> Void) {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else { return }
        defer { sqlite3_finalize(statement) }
        while sqlite3_step(statement) == SQLITE_ROW { body(statement) }
    }

    private static func text(_ statement: OpaquePointer, _ column: Int32) -> String? {
        sqlite3_column_text(statement, column).map { String(cString: $0) }
    }
}
