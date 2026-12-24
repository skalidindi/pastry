import Carbon
import Foundation

/// Every setting that `config.toml` can hold. Launch at login and Pause aren't here: macOS owns the first, and the
/// second is a moment-to-moment switch, not a setting.
struct PastryConfig: Equatable {
    var openShortcut = KeyCombo.defaultOpen
    var animations = true
    var soundEffects = false
    var menuRecents = false
    var stripPosition = StripPosition.bottom
    var compactCards = false
    var pasteDirectly = true
    var plainTextByDefault = false
    var plainTextApps: [String] = []
    var formattedApps: [String] = []
    var smartActions = true
    var keepFor = Retention.month
    var keepImagesFor = Retention.forever
    var maxItems = 2000
    var storagePath = ""
    var allowAITools = false
    var rememberSourcePages = true
    var neverSave = Preferences.defaultIgnoredApps
    var neverSaveTypes: [String] = []
    var skipSecrets = true
    var clearSecrets = false
    var hideFromScreenSharing = false
    var forgetQuickly: [String] = []
    var forgetAfter = ExpireAfter.fiveMinutes
    var skipLikelyPasswords = false
    var contextualSuggestions = false
    var semanticSearch = true
    var cleanLinks = false
    var optimizeImages = false

    // MARK: Writing

    /// The whole file, with a comment above each setting.
    func toml() -> String {
        func list(_ ids: [String]) -> String {
            ids.isEmpty ? "[]" : "[\n" + ids.map { "  \(TOML.quote($0)),\n" }.joined() + "]"
        }
        return """
            # Pastry settings. Edit here or in Settings; each updates the other.
            # Pastry rewrites this file when you change something in Settings.

            [general]
            # Shortcut that opens Pastry, like "shift+cmd+v" or "ctrl+opt+space".
            open_shortcut = \(TOML.quote(KeyNames.string(for: openShortcut)))
            # Animate the strip and cards. macOS's Reduce Motion turns this off too.
            animations = \(animations)
            # Short sounds when something is copied or pasted.
            sound_effects = \(soundEffects)
            # List your last five text clips in the menu bar menu. Off by default, because the menu is visible to
            # anyone looking at your screen. Clips from "forget quickly" apps are never listed.
            menu_recent_clips = \(menuRecents)

            [strip]
            # "bottom" or "top" of the screen.
            position = \(TOML.quote(stripPosition.rawValue))
            # Smaller cards, so the strip covers less of the screen.
            compact_cards = \(compactCards)

            [pasting]
            smart_actions = \(smartActions)
            contextual_suggestions = \(contextualSuggestions)
            semantic_search = \(semanticSearch)
            # Paste into the front app. When false, Pastry copies and you press cmd-V.
            paste_directly = \(pasteDirectly)
            # Shift-Return does the opposite.
            plain_text_by_default = \(plainTextByDefault)
            # Apps that always get plain text, or always keep formatting, whatever the setting above says.
            # Bundle IDs, like "com.apple.Terminal". If an app is on both lists, plain text wins.
            plain_text_apps = \(list(plainTextApps))
            formatted_apps = \(list(formattedApps))

            [history]
            # "day", "week", "month", "year", or "forever". Cards on a shelf and snippets are kept.
            keep_for = \(TOML.quote(keepFor.rawValue))
            # Forget pictures sooner than that, since they take the most space. Same choices; "forever" means
            # no extra limit, so pictures go when everything else does.
            keep_images_for = \(TOML.quote(keepImagesFor.rawValue))
            max_items = \(maxItems)
            # Folder for history and images. Empty means ~/Library/Application Support/Pastry.
            storage_path = \(TOML.quote(storagePath))

            [privacy]
            # Let AI tools and the pastry command read history (read-only).
            allow_ai_tools = \(allowAITools)
            # Remember the web page a copy came from.
            remember_source_pages = \(rememberSourcePages)
            # Bundle ids of apps whose copies are never saved.
            never_save = \(list(neverSave))
            # Pasteboard types that mark a copy to skip, like "com.apple.is-remote-clipboard" for Universal Clipboard.
            never_save_types = \(list(neverSaveTypes))
            skip_secrets = \(skipSecrets)
            skip_likely_passwords = \(skipLikelyPasswords)
            # Clear detected secrets from the clipboard after 30 seconds.
            clear_secrets = \(clearSecrets)
            # Keep the strip out of screen shares and recordings.
            hide_from_screen_sharing = \(hideFromScreenSharing)
            # Bundle ids of apps whose copies are removed after forget_after.
            forget_quickly = \(list(forgetQuickly))
            # "1m", "5m", or "1h".
            forget_after = \(TOML.quote(Self.forgetAfterNames[forgetAfter] ?? "5m"))

            [labs]
            clean_links = \(cleanLinks)
            # Save stored images as HEIC, which is smaller. Existing images are converted too.
            optimize_images = \(optimizeImages)

            """
    }

    static let forgetAfterNames: [ExpireAfter: String] = [.oneMinute: "1m", .fiveMinutes: "5m", .oneHour: "1h"]

    // MARK: Reading

    /// Settings from a config file, starting from `base` so missing keys keep their current values.
    /// Problems that don't stop the rest of the file, like an unknown key, come back as warnings.
    static func read(_ text: String, base: Self) throws -> (config: Self, warnings: [String]) {
        var config = base
        var warnings: [String] = []
        let entries = try TOML.parse(text)
        let hasPasswordSetting = entries.contains { $0.key == "privacy.skip_likely_passwords" }
        for entry in entries {
            func warn(_ message: String) { warnings.append("Line \(entry.line): \(message)") }
            func bool(_ apply: (Bool) -> Void) {
                if case .bool(let v) = entry.value { apply(v) } else { warn("\(entry.key) should be true or false.") }
            }
            func string(_ choices: String, _ apply: (String) -> Bool) {
                if case .string(let v) = entry.value, apply(v.lowercased()) { return }
                warn("\(entry.key) should be one of \(choices).")
            }
            func strings(_ apply: ([String]) -> Void) {
                if case .array(let items) = entry.value {
                    let values = items.compactMap { item -> String? in
                        if case .string(let s) = item { return s }
                        return nil
                    }
                    if values.count == items.count {
                        apply(values)
                        return
                    }
                }
                warn("\(entry.key) should be a list of quoted names.")
            }
            switch entry.key {
            case "general.open_shortcut":
                if case .string(let v) = entry.value, let combo = KeyNames.combo(from: v) {
                    config.openShortcut = combo
                } else {
                    warn("open_shortcut should look like \"shift+cmd+v\", with at least one of cmd, opt, or ctrl.")
                }
            case "general.animations": bool { config.animations = $0 }
            case "general.menu_recent_clips": bool { config.menuRecents = $0 }
            case "general.sound_effects": bool { config.soundEffects = $0 }
            case "strip.position":
                string("\"bottom\" or \"top\"") { v in
                    StripPosition(rawValue: v).map { config.stripPosition = $0 } != nil
                }
            case "strip.compact_cards": bool { config.compactCards = $0 }
            case "pasting.smart_actions": bool { config.smartActions = $0 }
            case "pasting.paste_directly": bool { config.pasteDirectly = $0 }
            case "pasting.plain_text_by_default": bool { config.plainTextByDefault = $0 }
            case "pasting.plain_text_apps": strings { config.plainTextApps = $0 }
            case "pasting.formatted_apps": strings { config.formattedApps = $0 }
            case "history.keep_for":
                string("\"day\", \"week\", \"month\", \"year\", or \"forever\"") { v in
                    Retention(rawValue: v).map { config.keepFor = $0 } != nil
                }
            case "history.keep_images_for":
                string("\"day\", \"week\", \"month\", \"year\", or \"forever\"") { v in
                    Retention(rawValue: v).map { config.keepImagesFor = $0 } != nil
                }
            case "history.max_items":
                if case .int(let v) = entry.value, (10...100_000).contains(v) {
                    config.maxItems = v
                } else {
                    warn("max_items should be a number from 10 to 100000.")
                }
            case "history.storage_path":
                if case .string(let v) = entry.value {
                    config.storagePath = v.trimmingCharacters(in: .whitespaces)
                } else {
                    warn("storage_path should be a folder in quotes, or \"\" for the default.")
                }
            case "privacy.allow_ai_tools": bool { config.allowAITools = $0 }
            case "privacy.remember_source_pages": bool { config.rememberSourcePages = $0 }
            case "privacy.never_save": strings { config.neverSave = $0 }
            case "privacy.never_save_types": strings { config.neverSaveTypes = $0 }
            case "privacy.skip_secrets": bool { config.skipSecrets = $0 }
            case "privacy.skip_likely_passwords": bool { config.skipLikelyPasswords = $0 }
            case "privacy.clear_secrets": bool { config.clearSecrets = $0 }
            case "privacy.hide_from_screen_sharing": bool { config.hideFromScreenSharing = $0 }
            case "privacy.forget_quickly": strings { config.forgetQuickly = $0 }
            case "privacy.forget_after":
                string("\"1m\", \"5m\", or \"1h\"") { v in
                    guard let match = forgetAfterNames.first(where: { $0.value == v })?.key else { return false }
                    config.forgetAfter = match
                    return true
                }
            case "labs.skip_likely_passwords":
                if !hasPasswordSetting { bool { config.skipLikelyPasswords = $0 } }
            case "labs.smart_ordering": break  // Retired. Never treat old ordering preferences as consent to read text.
            case "pasting.contextual_suggestions": bool { config.contextualSuggestions = $0 }
            case "pasting.semantic_search": bool { config.semanticSearch = $0 }
            case "labs.clean_links": bool { config.cleanLinks = $0 }
            case "labs.optimize_images": bool { config.optimizeImages = $0 }
            default: warn("Unknown setting \(entry.key).")
            }
        }
        return (config, warnings)
    }
}

extension Preferences {
    var config: PastryConfig {
        PastryConfig(
            openShortcut: openShortcut, animations: animations, soundEffects: soundEffects, menuRecents: menuRecents,
            stripPosition: stripPosition, compactCards: compactStrip,
            pasteDirectly: pasteDirectly, plainTextByDefault: plainTextByDefault,
            plainTextApps: plainTextBundleIDs, formattedApps: formattedBundleIDs, smartActions: smartActions,
            keepFor: retention,
            keepImagesFor: keepImagesFor,
            maxItems: maxItems, storagePath: storagePath, allowAITools: allowHistoryAccess,
            rememberSourcePages: saveSourcePages,
            neverSave: ignoredBundleIDs, neverSaveTypes: ignoredPasteboardTypes,
            skipSecrets: skipSecrets, clearSecrets: clearSecrets, hideFromScreenSharing: hideFromScreenSharing,
            forgetQuickly: expiringBundleIDs,
            forgetAfter: expireAfter,
            skipLikelyPasswords: skipLikelyPasswords, contextualSuggestions: contextualSuggestions,
            semanticSearch: semanticSearch, cleanLinks: cleanLinks,
            optimizeImages: optimizeImages)
    }

    /// Sets only what differs, so unchanged settings don't fire change notifications.
    func apply(_ c: PastryConfig) {
        func set<T: Equatable>(_ path: ReferenceWritableKeyPath<Preferences, T>, _ value: T) {
            if self[keyPath: path] != value { self[keyPath: path] = value }
        }
        set(\.openShortcut, c.openShortcut)
        set(\.animations, c.animations)
        set(\.soundEffects, c.soundEffects)
        set(\.menuRecents, c.menuRecents)
        set(\.stripPosition, c.stripPosition)
        set(\.compactStrip, c.compactCards)
        set(\.smartActions, c.smartActions)
        set(\.pasteDirectly, c.pasteDirectly)
        set(\.plainTextByDefault, c.plainTextByDefault)
        set(\.plainTextBundleIDs, c.plainTextApps)
        set(\.formattedBundleIDs, c.formattedApps)
        set(\.retention, c.keepFor)
        set(\.keepImagesFor, c.keepImagesFor)
        set(\.maxItems, c.maxItems)
        set(\.storagePath, c.storagePath)
        set(\.allowHistoryAccess, c.allowAITools)
        set(\.saveSourcePages, c.rememberSourcePages)
        set(\.ignoredBundleIDs, c.neverSave)
        set(\.ignoredPasteboardTypes, c.neverSaveTypes)
        set(\.skipSecrets, c.skipSecrets)
        set(\.clearSecrets, c.clearSecrets)
        set(\.hideFromScreenSharing, c.hideFromScreenSharing)
        set(\.expiringBundleIDs, c.forgetQuickly)
        set(\.expireAfter, c.forgetAfter)
        set(\.skipLikelyPasswords, c.skipLikelyPasswords)
        set(\.contextualSuggestions, c.contextualSuggestions)
        set(\.semanticSearch, c.semanticSearch)
        set(\.cleanLinks, c.cleanLinks)
        set(\.optimizeImages, c.optimizeImages)
    }
}

/// Converts shortcuts to and from text like "shift+cmd+v".
enum KeyNames {
    private static let keys: [(name: String, code: Int, display: String)] = {
        let letters: [(String, Int)] = [
            ("a", kVK_ANSI_A), ("b", kVK_ANSI_B), ("c", kVK_ANSI_C), ("d", kVK_ANSI_D), ("e", kVK_ANSI_E),
            ("f", kVK_ANSI_F), ("g", kVK_ANSI_G), ("h", kVK_ANSI_H), ("i", kVK_ANSI_I), ("j", kVK_ANSI_J),
            ("k", kVK_ANSI_K), ("l", kVK_ANSI_L), ("m", kVK_ANSI_M), ("n", kVK_ANSI_N), ("o", kVK_ANSI_O),
            ("p", kVK_ANSI_P), ("q", kVK_ANSI_Q), ("r", kVK_ANSI_R), ("s", kVK_ANSI_S), ("t", kVK_ANSI_T),
            ("u", kVK_ANSI_U), ("v", kVK_ANSI_V), ("w", kVK_ANSI_W), ("x", kVK_ANSI_X), ("y", kVK_ANSI_Y),
            ("z", kVK_ANSI_Z), ("0", kVK_ANSI_0), ("1", kVK_ANSI_1), ("2", kVK_ANSI_2), ("3", kVK_ANSI_3),
            ("4", kVK_ANSI_4), ("5", kVK_ANSI_5), ("6", kVK_ANSI_6), ("7", kVK_ANSI_7), ("8", kVK_ANSI_8),
            ("9", kVK_ANSI_9),
        ]
        var table = letters.map { (name: $0.0, code: $0.1, display: $0.0.uppercased()) }
        table += [
            ("space", kVK_Space, "Space"), ("return", kVK_Return, "↩"), ("tab", kVK_Tab, "⇥"),
            ("delete", kVK_Delete, "⌫"), ("left", kVK_LeftArrow, "←"), ("right", kVK_RightArrow, "→"),
            ("down", kVK_DownArrow, "↓"), ("up", kVK_UpArrow, "↑"),
        ]
        let fKeys = [
            kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10, kVK_F11, kVK_F12,
        ]
        table += fKeys.enumerated().map { (name: "f\($0.offset + 1)", code: $0.element, display: "F\($0.offset + 1)") }
        return table
    }()

    private static let modifiers: [(names: [String], flag: Int, symbol: String)] = [
        (["ctrl", "control"], controlKey, "⌃"), (["opt", "option", "alt"], optionKey, "⌥"),
        (["shift"], shiftKey, "⇧"), (["cmd", "command"], cmdKey, "⌘"),
    ]

    static func string(for combo: KeyCombo) -> String {
        let mods = modifiers.filter { combo.modifiers & UInt32($0.flag) != 0 }.map { $0.names[0] }
        let key = keys.first { UInt32($0.code) == combo.keyCode }?.name ?? "keycode\(combo.keyCode)"
        return (mods + [key]).joined(separator: "+")
    }

    /// Needs exactly one key and at least one of cmd, opt, or ctrl, like the shortcut recorder.
    static func combo(from text: String) -> KeyCombo? {
        let parts = text.lowercased().split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces) }
        var flags: UInt32 = 0
        var key: (name: String, code: Int, display: String)?
        for part in parts {
            if let mod = modifiers.first(where: { $0.names.contains(part) }) {
                flags |= UInt32(mod.flag)
            } else if key == nil, let match = keys.first(where: { $0.name == part }) {
                key = match
            } else if key == nil, part.hasPrefix("keycode"), let code = Int(part.dropFirst(7)) {
                key = (part, code, "#\(code)")
            } else {
                return nil
            }
        }
        guard let key, flags & UInt32(cmdKey | optionKey | controlKey) != 0 else { return nil }
        let symbols = modifiers.filter { flags & UInt32($0.flag) != 0 }.map(\.symbol).joined()
        return KeyCombo(keyCode: UInt32(key.code), modifiers: flags, display: symbols + key.display)
    }
}
