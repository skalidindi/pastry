import Foundation

enum RelativeTime {
    // Foundation formatters are thread-safe, and nothing changes this one after setup.
    nonisolated(unsafe) private static let formatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return f
    }()

    static func string(_ date: Date, now: Date) -> String {
        now.timeIntervalSince(date) < 60
            ? String(localized: "Just now") : formatter.localizedString(for: date, relativeTo: now)
    }
}
