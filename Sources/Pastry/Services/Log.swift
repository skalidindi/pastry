import os

/// Pastry's log, in macOS's unified log. Nothing is written to a file, and nothing leaves the Mac.
///
/// Read it while Pastry runs:
///
///     /usr/bin/log stream --level debug --predicate 'subsystem == "dev.pastry.Pastry"'
///
/// or afterward (add `--info` to see info lines): `/usr/bin/log show --last 1h --info --predicate 'subsystem == "dev.pastry.Pastry"'`.
///
/// Never log what the user copied. Clip text, file names, and URLs are private. Log counts, kinds, and error
/// descriptions. Interpolated strings are redacted as `<private>` unless marked `privacy: .public`.
enum Log {
    private static let subsystem = "dev.pastry.Pastry"

    /// Launch, settings, and anything that doesn't fit below.
    static let app = Logger(subsystem: subsystem, category: "app")
    /// The history database and image files.
    static let storage = Logger(subsystem: subsystem, category: "storage")
    /// `config.toml` sync.
    static let config = Logger(subsystem: subsystem, category: "config")
    /// Sparkle update checks.
    static let updates = Logger(subsystem: subsystem, category: "updates")
}
