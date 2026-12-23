import AppKit

enum Pasteboard {
    /// Replaces the clipboard with `text`.
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
