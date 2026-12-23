import AppKit
import OSLog

/// A short report for a bug: versions, counts, and recent log lines. Nothing the user copied is in it: no clip text,
/// no file names or paths, no URLs. Counts and kinds only.
enum Diagnostics {
    struct Facts {
        var version: String
        var macOS: String
        var architecture: String
        var language: String
        var accessibilityAllowed: Bool
        var customStorage: Bool
        var clipCounts: [String: Int]
        var shelfCount: Int
        var updaterAvailable: Bool
    }

    static func report(_ facts: Facts, log: [String]) -> String {
        let counts =
            facts.clipCounts.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
        var lines = [
            "Pastry \(facts.version)",
            "macOS \(facts.macOS) (\(facts.architecture))",
            "Language: \(facts.language)",
            "Accessibility: \(facts.accessibilityAllowed ? "allowed" : "not allowed")",
            "Storage: \(facts.customStorage ? "custom folder" : "default folder")",
            "Updates: \(facts.updaterAvailable ? "Sparkle" : "off (not the packaged app)")",
            "History: \(counts.isEmpty ? "empty" : counts); \(facts.shelfCount) shelves",
            "",
            "Recent log (this launch):",
        ]
        lines += log.isEmpty ? ["(nothing logged)"] : log
        return lines.joined(separator: "\n")
    }

    /// Pastry's own log lines from this launch, newest last. Needs no special permission.
    static func recentLog(limit: Int = 40, since: TimeInterval = 3600) -> [String] {
        guard let store = try? OSLogStore(scope: .currentProcessIdentifier) else { return [] }
        let start = store.position(date: Date().addingTimeInterval(-since))
        let predicate = NSPredicate(format: "subsystem == %@", "dev.pastry.Pastry")
        guard let entries = try? store.getEntries(at: start, matching: predicate) else { return [] }
        let time = Date.FormatStyle().hour().minute().second()
        let lines = entries.compactMap { $0 as? OSLogEntryLog }.map { entry in
            "\(entry.date.formatted(time)) [\(entry.category)] \(entry.composedMessage)"
        }
        return Array(lines.suffix(limit))
    }

    static var architecture: String {
        var info = utsname()
        uname(&info)
        let bytes = withUnsafeBytes(of: &info.machine) { Array($0.prefix { $0 != 0 }) }
        return String(bytes: bytes, encoding: .utf8) ?? "unknown"
    }
}
