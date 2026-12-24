import AppKit
import Carbon
import KeyboardShortcuts

/// A global shortcut, stored as Carbon codes plus a display string like "⇧⌘V".
struct KeyCombo: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32
    var display: String

    static let defaultOpen = Self(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(cmdKey | shiftKey), display: "⇧⌘V")

    init(keyCode: UInt32, modifiers: UInt32, display: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.display = display
    }

    @MainActor
    init(_ shortcut: KeyboardShortcuts.Shortcut) {
        self.init(
            keyCode: UInt32(shortcut.carbonKeyCode), modifiers: UInt32(shortcut.carbonModifiers),
            display: shortcut.description)
    }

    var shortcut: KeyboardShortcuts.Shortcut {
        KeyboardShortcuts.Shortcut(carbonKeyCode: Int(keyCode), carbonModifiers: Int(modifiers))
    }
}

/// How long copies from "forget quickly" apps stay in history.
enum ExpireAfter: Int, CaseIterable, Identifiable {
    case oneMinute = 60
    case fiveMinutes = 300
    case oneHour = 3600

    var id: Int { rawValue }
    var interval: TimeInterval { TimeInterval(rawValue) }

    var label: String {
        switch self {
        case .oneMinute: String(localized: "1 Minute")
        case .fiveMinutes: String(localized: "5 Minutes")
        case .oneHour: String(localized: "1 Hour")
        }
    }
}

enum Retention: String, CaseIterable, Identifiable {
    case day, week, month, year, forever

    var id: String { rawValue }

    var label: String {
        switch self {
        case .day: String(localized: "1 Day")
        case .week: String(localized: "1 Week")
        case .month: String(localized: "1 Month")
        case .year: String(localized: "1 Year")
        case .forever: String(localized: "Forever")
        }
    }

    var interval: TimeInterval? {
        switch self {
        case .day: 86_400
        case .week: 7 * 86_400
        case .month: 31 * 86_400
        case .year: 365 * 86_400
        case .forever: nil
        }
    }
}

/// User settings, saved in UserDefaults.
@MainActor
final class Preferences: ObservableObject {
    static let shared = Preferences()

    nonisolated static let defaultIgnoredApps = [
        "com.apple.keychainaccess", "com.apple.Passwords",
        "com.1password.1password", "com.agilebits.onepassword7", "com.bitwarden.desktop",
    ]

    /// Names for the default ignored apps, shown when an app isn't installed.
    static let knownAppNames = [
        "com.apple.keychainaccess": "Keychain Access", "com.apple.Passwords": "Passwords",
        "com.1password.1password": "1Password", "com.agilebits.onepassword7": "1Password 7",
        "com.bitwarden.desktop": "Bitwarden",
    ]

    static let itemLimits = [200, 500, 1000, 2000, 5000]

    private let defaults: UserDefaults

    @Published var openShortcut: KeyCombo {
        didSet { defaults.set(try? JSONEncoder().encode(openShortcut), forKey: Key.openShortcut) }
    }
    @Published var retention: Retention {
        didSet { defaults.set(retention.rawValue, forKey: Key.retention) }
    }
    /// Pictures are forgotten after this, if sooner than `retention`. `.forever` adds no limit.
    @Published var keepImagesFor: Retention {
        didSet { defaults.set(keepImagesFor.rawValue, forKey: Key.keepImagesFor) }
    }
    @Published var maxItems: Int {
        didSet { defaults.set(maxItems, forKey: Key.maxItems) }
    }
    @Published var ignoredBundleIDs: [String] {
        didSet { defaults.set(ignoredBundleIDs, forKey: Key.ignored) }
    }
    /// When off, choosing an item only copies it; you press ⌘V yourself.
    @Published var pasteDirectly: Bool {
        didSet { defaults.set(pasteDirectly, forKey: Key.pasteDirectly) }
    }
    @Published var smartActions: Bool {
        didSet { defaults.set(smartActions, forKey: Key.smartActions) }
    }
    /// When on, Return pastes plain text and Shift-Return keeps formatting.
    @Published var plainTextByDefault: Bool {
        didSet { defaults.set(plainTextByDefault, forKey: Key.plainText) }
    }
    /// Apps that always get plain text, whatever `plainTextByDefault` says. Good for terminals and code editors.
    @Published var plainTextBundleIDs: [String] {
        didSet { defaults.set(plainTextBundleIDs, forKey: Key.plainTextApps) }
    }
    /// Apps that always keep formatting. Good for word processors and mail when plain text is the default.
    @Published var formattedBundleIDs: [String] {
        didSet { defaults.set(formattedBundleIDs, forKey: Key.formattedApps) }
    }

    /// What Return does for `app`: its own rule if it has one, otherwise `plainTextByDefault`.
    func plainByDefault(for app: String?) -> Bool {
        PasteService.defaultIsPlain(
            app: app, plainApps: plainTextBundleIDs, formattedApps: formattedBundleIDs,
            plainByDefault: plainTextByDefault)
    }

    @Published var skipSecrets: Bool {
        didSet { defaults.set(skipSecrets, forKey: Key.skipSecrets) }
    }

    /// Optional broader filter for password-like text.
    @Published var skipLikelyPasswords: Bool {
        didSet { defaults.set(skipLikelyPasswords, forKey: Key.skipPasswords) }
    }

    /// Labs: save links without tracking parameters like `utm_source`.
    /// Labs: keep stored images smaller by saving them as HEIC.
    @Published var optimizeImages: Bool {
        didSet { defaults.set(optimizeImages, forKey: Key.optimizeImages) }
    }

    @Published var cleanLinks: Bool {
        didSet { defaults.set(cleanLinks, forKey: Key.cleanLinks) }
    }

    /// Apps whose copies are saved, then removed after `expireAfter`. Good for banking apps and one-time codes.
    @Published var expiringBundleIDs: [String] {
        didSet { defaults.set(expiringBundleIDs, forKey: Key.expiring) }
    }

    @Published var expireAfter: ExpireAfter {
        didSet { defaults.set(expireAfter.rawValue, forKey: Key.expireAfter) }
    }

    /// Save the web page a copy came from, so the card can link back to it.
    @Published var saveSourcePages: Bool {
        didSet { defaults.set(saveSourcePages, forKey: Key.saveSourcePages) }
    }

    /// Lets the `pastry` command, and AI tools that call it, read history. Off by default.
    /// The command reads this key from Pastry's preferences, so keep the name in sync with `PastryCLI/main.swift`.
    @Published var allowHistoryAccess: Bool {
        didSet { defaults.set(allowHistoryAccess, forKey: Key.allowHistoryAccess) }
    }

    @Published var contextualSuggestions: Bool {
        didSet { defaults.set(contextualSuggestions, forKey: Key.contextualSuggestions) }
    }

    /// Like the setup tour, this is per-Mac presentation state. An explicit choice in Settings
    /// or the tour already writes the preference, even if the user turned it back off.
    func claimSuggestionTip(available: @autoclosure () -> Bool) -> Bool {
        guard defaults.object(forKey: Key.contextualSuggestions) == nil,
            !defaults.bool(forKey: Key.suggestionTipSeen), available()
        else { return false }
        defaults.set(true, forKey: Key.suggestionTipSeen)
        return true
    }

    func chooseContextualSuggestions(_ enabled: Bool) {
        contextualSuggestions = enabled
        if enabled && !PasteService.isTrusted { PasteService.requestTrust() }
    }

    @Published var semanticSearch: Bool {
        didSet { defaults.set(semanticSearch, forKey: Key.semanticSearch) }
    }

    /// Screen edge the strip slides in from.
    @Published var stripPosition: StripPosition {
        didSet { defaults.set(stripPosition.rawValue, forKey: Key.stripPosition) }
    }

    /// Smaller cards, so the strip takes less of the screen.
    @Published var compactStrip: Bool {
        didSet { defaults.set(compactStrip, forKey: Key.compactStrip) }
    }

    /// Folder that holds history and images. Empty means the default, in Application Support.
    @Published var storagePath: String {
        didSet { defaults.set(storagePath, forKey: Key.storagePath) }
    }

    var storageDirectory: URL {
        storagePath.isEmpty
            ? ClipStore.defaultDirectory
            : URL(fileURLWithPath: (storagePath as NSString).expandingTildeInPath, isDirectory: true)
    }

    /// Pasteboard types that mark a copy Pastry must skip, on top of the concealed and transient markers.
    @Published var ignoredPasteboardTypes: [String] {
        didSet { defaults.set(ignoredPasteboardTypes, forKey: Key.ignoredTypes) }
    }

    @Published var clearSecrets: Bool {
        didSet { defaults.set(clearSecrets, forKey: Key.clearSecrets) }
    }

    /// Keep the strip out of screen shares and recordings.
    @Published var hideFromScreenSharing: Bool {
        didSet { defaults.set(hideFromScreenSharing, forKey: Key.hideFromSharing) }
    }

    /// Animate the strip and its cards. Off, or with macOS's Reduce Motion on, things jump instead.
    @Published var animations: Bool {
        didSet { defaults.set(animations, forKey: Key.animations) }
    }

    /// Short system sounds when something is copied or pasted.
    @Published var soundEffects: Bool {
        didSet { defaults.set(soundEffects, forKey: Key.soundEffects) }
    }
    /// Show the newest text clips in the menu bar menu. Off by default: anyone looking at the screen can read them.
    @Published var menuRecents: Bool {
        didSet { defaults.set(menuRecents, forKey: Key.menuRecents) }
    }

    /// Set once the setup tour has been closed. Not in config.toml: it's state, not a setting.
    @Published var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Key.onboarded) }
    }

    private enum Key {
        static let onboarded = "hasCompletedOnboarding"
        static let storagePath = "storagePath"
        static let animations = "animations"
        static let soundEffects = "soundEffects"
        static let menuRecents = "menuRecents"
        static let ignoredTypes = "ignoredPasteboardTypes"
        static let clearSecrets = "clearSecrets"
        static let hideFromSharing = "hideFromScreenSharing"
        static let openShortcut = "openShortcut"
        static let retention = "retention"
        static let keepImagesFor = "keepImagesFor"
        static let maxItems = "maxItems"
        static let ignored = "ignoredBundleIDs"
        static let pasteDirectly = "pasteDirectly"
        static let smartActions = "smartActions"
        static let plainText = "plainTextByDefault"
        static let plainTextApps = "plainTextBundleIDs"
        static let formattedApps = "formattedBundleIDs"
        static let skipSecrets = "skipSecrets"
        // Preserve preferences saved before this setting moved to Privacy.
        static let skipPasswords = "labs.skipLikelyPasswords"
        static let cleanLinks = "labs.cleanLinks"
        static let optimizeImages = "labs.optimizeImages"
        static let stripPosition = "stripPosition"
        static let contextualSuggestions = "contextualSuggestions"
        static let suggestionTipSeen = "suggestionTipSeen"
        static let semanticSearch = "semanticSearch"
        static let allowHistoryAccess = "allowHistoryAccess"
        static let saveSourcePages = "saveSourcePages"
        static let expiring = "expiringBundleIDs"
        static let expireAfter = "expireAfter"
        static let compactStrip = "compactStrip"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        hasCompletedOnboarding = defaults.bool(forKey: Key.onboarded)
        storagePath = defaults.string(forKey: Key.storagePath) ?? ""
        animations = defaults.object(forKey: Key.animations) as? Bool ?? true
        soundEffects = defaults.bool(forKey: Key.soundEffects)
        menuRecents = defaults.bool(forKey: Key.menuRecents)
        ignoredPasteboardTypes = defaults.stringArray(forKey: Key.ignoredTypes) ?? []
        clearSecrets = defaults.bool(forKey: Key.clearSecrets)
        hideFromScreenSharing = defaults.bool(forKey: Key.hideFromSharing)
        openShortcut =
            defaults.data(forKey: Key.openShortcut)
            .flatMap { try? JSONDecoder().decode(KeyCombo.self, from: $0) } ?? .defaultOpen
        retention = defaults.string(forKey: Key.retention).flatMap(Retention.init(rawValue:)) ?? .month
        keepImagesFor = defaults.string(forKey: Key.keepImagesFor).flatMap(Retention.init(rawValue:)) ?? .forever
        let max = defaults.integer(forKey: Key.maxItems)
        maxItems = max > 0 ? max : 2000
        ignoredBundleIDs = defaults.stringArray(forKey: Key.ignored) ?? Self.defaultIgnoredApps
        pasteDirectly = defaults.object(forKey: Key.pasteDirectly) as? Bool ?? true
        smartActions = defaults.object(forKey: Key.smartActions) as? Bool ?? true
        plainTextByDefault = defaults.bool(forKey: Key.plainText)
        plainTextBundleIDs = defaults.stringArray(forKey: Key.plainTextApps) ?? []
        formattedBundleIDs = defaults.stringArray(forKey: Key.formattedApps) ?? []
        skipSecrets = defaults.object(forKey: Key.skipSecrets) as? Bool ?? true
        skipLikelyPasswords = defaults.bool(forKey: Key.skipPasswords)
        cleanLinks = defaults.bool(forKey: Key.cleanLinks)
        optimizeImages = defaults.bool(forKey: Key.optimizeImages)
        stripPosition = defaults.string(forKey: Key.stripPosition).flatMap(StripPosition.init(rawValue:)) ?? .bottom
        compactStrip = defaults.bool(forKey: Key.compactStrip)
        contextualSuggestions = defaults.bool(forKey: Key.contextualSuggestions)
        semanticSearch = defaults.object(forKey: Key.semanticSearch) as? Bool ?? true
        allowHistoryAccess = defaults.bool(forKey: Key.allowHistoryAccess)
        saveSourcePages = defaults.object(forKey: Key.saveSourcePages) as? Bool ?? true
        expiringBundleIDs = defaults.stringArray(forKey: Key.expiring) ?? []
        expireAfter = ExpireAfter(rawValue: defaults.integer(forKey: Key.expireAfter)) ?? .fiveMinutes
    }
}
