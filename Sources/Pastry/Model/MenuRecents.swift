import Foundation

/// Which clips the menu bar's Recent list shows, and how each one reads in the menu.
enum MenuRecents {
    static let limit = 5
    static let titleLength = 48

    /// The newest text and link clips. Clips waiting to be forgotten come from apps the user marked sensitive, so the
    /// menu, which anyone looking at the screen can see, leaves them out.
    static func pick(from clips: [Clip], limit: Int = Self.limit) -> [Clip] {
        let shown = clips.filter {
            ($0.kind == .text || $0.kind == .link) && $0.expiresAt == nil
                && !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return Array(shown.sorted { $0.date > $1.date }.prefix(limit))
    }

    /// One line: whitespace collapsed, cut with an ellipsis when long.
    static func title(for clip: Clip, length: Int = Self.titleLength) -> String {
        let line = (clip.text ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard line.count > length else { return line }
        return line.prefix(length).trimmingCharacters(in: .whitespaces) + "…"
    }
}
