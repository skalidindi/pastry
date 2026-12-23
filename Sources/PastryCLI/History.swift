import Foundation
import SQLite3
import SecretDetection

/// Read-only view of Pastry's saved history, read from `history.sqlite` (or the older `history.json`).
/// Only the fields the command needs; the app owns the full format.
struct History: Decodable {
    var clips: [Item]
    var pinboards: [Board]

    struct Board: Decodable {
        var id: UUID
        var name: String
    }

    struct Item: Decodable {
        var id: UUID
        var kind: String
        var date: Date
        var text: String?
        var filePaths: [String]?
        var imageName: String?
        var sourceAppName: String?
        var sourceBundleID: String?
        var linkTitle: String?
        var customTitle: String?
        var keyword: String?
        var recognizedText: String?
        var sensitiveImage: Bool?  // swiftlint:disable:this discouraged_optional_boolean

        var hiddenFromTools: Bool {
            if expiresAt != nil || sensitiveImage == true || (kind == "image" && recognizedText == nil) { return true }
            let fields = [
                text, recognizedText, sourceURL, linkTitle, customTitle, keyword, sourceAppName, sourceBundleID,
                imageName,
            ]
            return fields.compactMap { $0 }.contains(where: SecretDetector.matches)
                || (filePaths ?? []).contains(where: SecretDetector.matches)
        }
        var sourceURL: String?
        var pinboardIDs: [UUID]?
        var expiresAt: Date?

        /// Everything search looks at.
        var searchableText: String {
            [
                text, linkTitle, sourceAppName, customTitle, keyword, recognizedText, sourceURL,
                filePaths?.joined(separator: " "),
            ]
            .compactMap { $0 }.joined(separator: " ").lowercased()
        }

        /// Full content: text, file paths, or the image file.
        func content(imagesDirectory: URL) -> String {
            switch kind {
            case "file": return (filePaths ?? []).joined(separator: "\n")
            case "image":
                let path = imageName.map { imagesDirectory.appendingPathComponent($0).path } ?? ""
                guard let text = recognizedText, !text.isEmpty else { return path }
                return path + "\n\n" + text
            default: return text ?? ""
            }
        }

        /// What search results show: enough to pick a clip, not its full content.
        var summary: Summary {
            Summary(
                id: id.uuidString.lowercased(), kind: kind, app: sourceAppName,
                copied: ISO8601DateFormatter().string(from: date), preview: preview(limit: 200), source: sourceURL,
                keyword: keyword)
        }

        /// One line, at most `limit` characters.
        func preview(limit: Int = 80) -> String {
            let raw: String =
                switch kind {
                case "file": filePaths?.first.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "File"
                case "image": recognizedText.flatMap { $0.isEmpty ? nil : $0 } ?? "Image"
                case "link": linkTitle.map { "\($0) — \(text ?? "")" } ?? text ?? ""
                default: customTitle ?? text ?? ""
                }
            let line = raw.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }.joined(separator: " ⏎ ")
            return line.count > limit ? String(line.prefix(limit - 1)) + "…" : line
        }
    }

    struct Summary: Encodable {
        var id, kind: String
        var app: String?
        var copied, preview: String
        var source, keyword: String?
    }

    static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Pastry", isDirectory: true)
    }

    /// Where Pastry saves history: the folder chosen in Settings, or the default. Read fresh each time.
    /// The key is `storagePath` in Pastry's preferences; keep it in sync with `Preferences`.
    static func directory() -> URL {
        CFPreferencesAppSynchronize("dev.pastry.Pastry" as CFString)
        let path = UserDefaults(suiteName: "dev.pastry.Pastry")?.string(forKey: "storagePath") ?? ""
        guard !path.isEmpty else { return defaultDirectory }
        return URL(fileURLWithPath: (path as NSString).expandingTildeInPath, isDirectory: true)
    }

    /// Reads history from a Pastry folder: `history.sqlite`, or `history.json` if the app hasn't migrated yet.
    /// The tables are `HistoryDatabase`'s in the app; keep the names in sync.
    static func load(from directory: URL) throws -> Self {
        let database = directory.appendingPathComponent("history.sqlite")
        if FileManager.default.fileExists(atPath: database.path) {
            return try decode(try Self.json(fromDatabase: database))
        }
        guard let data = try? Data(contentsOf: directory.appendingPathComponent("history.json")) else {
            throw Command.Failure.noHistory
        }
        return try decode(data)
    }

    /// The rows' JSON, joined into the same shape as `history.json`.
    private static func json(fromDatabase url: URL) throws -> Data {
        var handle: OpaquePointer?
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK else {
            sqlite3_close(handle)
            throw Command.Failure.noHistory
        }
        defer { sqlite3_close(handle) }
        sqlite3_busy_timeout(handle, 3000)
        func rows(_ sql: String) -> [String] {
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(statement) }
            var result: [String] = []
            while sqlite3_step(statement) == SQLITE_ROW {
                if let text = sqlite3_column_text(statement, 0) { result.append(String(cString: text)) }
            }
            return result
        }
        let clips = rows("SELECT data FROM clips ORDER BY date DESC").joined(separator: ",")
        let boards = rows("SELECT data FROM pinboards ORDER BY ord").joined(separator: ",")
        return Data("{\"clips\":[\(clips)],\"pinboards\":[\(boards)]}".utf8)
    }

    /// Decodes history, leaving out copies waiting to be forgotten: those came from apps marked sensitive.
    static func decode(_ data: Data) throws -> Self {
        var history = try JSONDecoder().decode(Self.self, from: data)
        history.clips.removeAll { $0.hiddenFromTools }
        history.pinboards.removeAll { SecretDetector.matches($0.name) }
        return history
    }

    struct Query {
        var words: [String] = []
        var kind: String?
        var app: String?
        var pinboard: String?
        var since: Date?
        var limit = 20
    }

    /// Clips matching every word, newest first.
    func search(_ q: Query) -> [Item] {
        let words = q.words.map { $0.lowercased() }.filter { !$0.isEmpty }
        let board = q.pinboard.flatMap { name in pinboards.first { $0.name.lowercased() == name.lowercased() }?.id }
        if q.pinboard != nil, board == nil { return [] }
        let matches = clips.filter { clip in
            if let kind = q.kind, clip.kind != kind.lowercased() { return false }
            if let app = q.app?.lowercased(),
                !(clip.sourceAppName?.lowercased().contains(app) ?? false)
                    && clip.sourceBundleID?.lowercased() != app
            {
                return false
            }
            if let board, !(clip.pinboardIDs ?? []).contains(board) { return false }
            if let since = q.since, clip.date < since { return false }
            let text = clip.searchableText
            return words.allSatisfy(text.contains)
        }
        return Array(matches.sorted { $0.date > $1.date }.prefix(max(q.limit, 0)))
    }

    /// The clip whose id starts with `prefix` (at least 4 characters), if exactly one does.
    func clip(idPrefix prefix: String) -> Item? {
        let p = prefix.lowercased()
        guard p.count >= 4 else { return nil }
        let found = clips.filter { $0.id.uuidString.lowercased().hasPrefix(p) }
        return found.count == 1 ? found[0] : nil
    }
}

/// Parses `--since` values: "today", "yesterday", "2h", "3d", "1w", or an ISO date like 2026-12-20.
enum SinceParser {
    static func parse(_ text: String, now: Date = Date(), calendar: Calendar = .current) -> Date? {
        let t = text.lowercased()
        switch t {
        case "today": return calendar.startOfDay(for: now)
        case "yesterday": return calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now))
        default: break
        }
        if let unit = t.last, let n = Double(t.dropLast()), n >= 0 {
            let seconds: Double? =
                switch unit {
                case "m": 60
                case "h": 3600
                case "d": 86_400
                case "w": 604_800
                default: nil
                }
            if let seconds { return now.addingTimeInterval(-n * seconds) }
        }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: t)
    }
}
