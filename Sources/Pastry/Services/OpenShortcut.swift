import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    /// Opens the strip from any app. ⇧⌘V unless the user changes it.
    static let openPastry = Self("openPastry", default: .init(.v, modifiers: [.command, .shift]))
}
