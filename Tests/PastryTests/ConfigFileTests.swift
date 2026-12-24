import Carbon
import Foundation
import Testing

@testable import Pastry

@Suite("TOML subset")
struct TOMLTests {
    @Test func parsesTablesValuesAndComments() throws {
        let entries = try TOML.parse(
            """
            # top comment
            [general]
            name = "a # not a comment" # trailing
            literal = 'C:\\path'
            on = true
            count = 2_000
            apps = [
              "com.a", # first
              "com.b",
            ]
            """)
        #expect(
            entries.map(\.key) == ["general.name", "general.literal", "general.on", "general.count", "general.apps"])
        #expect(entries[0].value == .string("a # not a comment"))
        #expect(entries[1].value == .string("C:\\path"))
        #expect(entries[2].value == .bool(true))
        #expect(entries[3].value == .int(2000))
        #expect(entries[4].value == .array([.string("com.a"), .string("com.b")]))
        #expect(entries[4].line == 7)
    }

    @Test func decodesEscapes() throws {
        let entries = try TOML.parse(#"s = "tab\there \"q\" \u00E9""#)
        #expect(entries.first?.value == .string("tab\there \"q\" é"))
        #expect(try TOML.parse("s = \(TOML.quote("a\"b\\c\nd"))").first?.value == .string("a\"b\\c\nd"))
    }

    @Test func reportsErrorsWithLineNumbers() {
        #expect(throws: TOML.ParseError(line: 2, message: "Expected key = value.")) {
            try TOML.parse("a = 1\njust words")
        }
        #expect(throws: TOML.ParseError.self) { try TOML.parse("s = \"unclosed") }
        #expect(throws: TOML.ParseError.self) { try TOML.parse("x = yes") }
        #expect(throws: TOML.ParseError.self) { try TOML.parse("x = {a = 1}") }
        #expect(throws: TOML.ParseError(line: 2, message: "x is set twice.")) { try TOML.parse("x = 1\nx = 2") }
    }
}

@Suite("config.toml")
struct ConfigFileTests {
    @Test("Writing then reading gives back the same settings")
    func roundTrip() throws {
        var config = PastryConfig()
        config.openShortcut = try #require(KeyNames.combo(from: "ctrl+opt+space"))
        config.stripPosition = .top
        config.keepFor = .forever
        config.keepImagesFor = .week
        config.maxItems = 750
        config.storagePath = "~/Library/Mobile Documents/com~apple~CloudDocs/Pastry"
        config.neverSave = ["com.a", "com.b \"quoted\""]
        config.forgetQuickly = []
        config.plainTextApps = ["com.apple.Terminal", "com.microsoft.VSCode"]
        config.formattedApps = ["com.apple.mail"]
        config.forgetAfter = .oneHour
        config.contextualSuggestions = true
        config.semanticSearch = false
        config.smartActions = false
        config.optimizeImages = true
        config.animations = false
        config.soundEffects = true
        config.menuRecents = true
        config.neverSaveTypes = ["com.apple.is-remote-clipboard"]
        config.skipSecrets = false
        config.skipLikelyPasswords = true
        config.clearSecrets = true
        config.hideFromScreenSharing = true
        let (read, warnings) = try PastryConfig.read(config.toml(), base: PastryConfig())
        #expect(warnings.isEmpty)
        #expect(read == config)
    }

    @Test func legacyOrderingDoesNotGrantContextAccess() throws {
        let config = try PastryConfig.read("[labs]\nsmart_ordering = true", base: PastryConfig()).config
        #expect(!config.contextualSuggestions)
    }

    @Test func passwordFilterMigratesToPrivacy() throws {
        let legacy = "[labs]\nskip_likely_passwords = true"
        let (config, warnings) = try PastryConfig.read(legacy, base: PastryConfig())
        #expect(warnings.isEmpty)
        #expect(config.skipSecrets)
        #expect(config.skipLikelyPasswords)
        #expect(!config.toml().contains(legacy))
        let mixed = "[privacy]\nskip_likely_passwords = false\n" + legacy
        #expect(try !PastryConfig.read(mixed, base: config).config.skipLikelyPasswords)
    }

    @Test("Missing keys keep their current values")
    func partialFile() throws {
        var base = PastryConfig()
        base.compactCards = true
        let (read, _) = try PastryConfig.read("[strip]\nposition = \"top\"", base: base)
        #expect(read.stripPosition == .top)
        #expect(read.compactCards)
    }

    @Test("Bad values and unknown keys become warnings; the rest still applies")
    func warnings() throws {
        let text = """
            [strip]
            position = "left"
            compact_cards = true
            [history]
            max_items = 5
            [labs]
            smart_ordring = true
            """
        let (read, warnings) = try PastryConfig.read(text, base: PastryConfig())
        #expect(read.compactCards)
        #expect(read.stripPosition == .bottom)
        #expect(read.maxItems == 2000)
        #expect(warnings.count == 3)
        #expect(warnings[0].hasPrefix("Line 2:"))
        #expect(warnings[2] == "Line 7: Unknown setting labs.smart_ordring.")
    }

    @Test func shortcutNames() throws {
        let combo = try #require(KeyNames.combo(from: "Shift + CMD + v"))
        #expect(combo == KeyCombo.defaultOpen)
        #expect(KeyNames.string(for: .defaultOpen) == "shift+cmd+v")
        #expect(KeyNames.combo(from: "ctrl+opt+f5")?.display == "⌃⌥F5")
        #expect(KeyNames.combo(from: "shift+v") == nil)  // Needs cmd, opt, or ctrl.
        #expect(KeyNames.combo(from: "cmd+v+c") == nil)
        #expect(KeyNames.combo(from: "cmd+banana") == nil)
    }
}

@MainActor
@Suite("config.toml sync", .serialized)
struct ConfigSyncTests {
    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("pastry-config-\(UUID().uuidString)/config.toml")
    }

    @Test("Creates the file, follows Settings, and applies edits to the file")
    func syncsBothWays() throws {
        let prefs = Preferences.shared
        let saved = prefs.config
        defer { prefs.apply(saved) }
        let url = tempURL()
        let sync = ConfigSync(prefs: prefs, url: url)
        sync.start()
        defer { sync.stop() }

        // First run writes what Settings says.
        let first = try String(contentsOf: url, encoding: .utf8)
        #expect(first.contains("compact_cards = \(saved.compactCards)"))

        // A change in Settings rewrites the file.
        prefs.compactStrip = !saved.compactCards
        sync.settingsChanged()
        #expect(try String(contentsOf: url, encoding: .utf8).contains("compact_cards = \(!saved.compactCards)"))

        // An edit to the file changes Settings, and its comments survive.
        let edited = "# mine\n[pasting]\ncontextual_suggestions = \(!saved.contextualSuggestions)\n"
        try edited.write(to: url, atomically: true, encoding: .utf8)
        sync.fileChanged()
        #expect(prefs.contextualSuggestions == !saved.contextualSuggestions)
        #expect(sync.problem == nil)
        sync.settingsChanged()
        #expect(try String(contentsOf: url, encoding: .utf8) == edited)

        // A broken file keeps the last good values and explains why.
        try "[labs\nsmart_ordering = true".write(to: url, atomically: true, encoding: .utf8)
        sync.fileChanged()
        #expect(prefs.contextualSuggestions == !saved.contextualSuggestions)
        #expect(sync.problem?.hasPrefix("Line 1:") == true)
    }

    @Test("Notices edits saved in place and saved by replacing the file")
    func watchesTheFile() async throws {
        let prefs = Preferences.shared
        let saved = prefs.config
        defer { prefs.apply(saved) }
        let url = tempURL()
        let sync = ConfigSync(prefs: prefs, url: url)
        sync.start()
        defer { sync.stop() }

        // In place, like VS Code, `cp`, or `>>`.
        let handle = try FileHandle(forWritingTo: url)
        try handle.truncate(atOffset: 0)
        try handle.write(contentsOf: Data("[labs]\nclean_links = \(!saved.cleanLinks)\n".utf8))
        try handle.close()
        try await Task.sleep(for: .milliseconds(600))
        #expect(prefs.cleanLinks == !saved.cleanLinks)

        // Replaced, like editors that write a temporary file and rename it.
        try "[strip]\ncompact_cards = \(!saved.compactCards)\n".write(to: url, atomically: true, encoding: .utf8)
        try await Task.sleep(for: .milliseconds(600))
        #expect(prefs.compactStrip == !saved.compactCards)

        // And in place again, after the replace.
        let again = try FileHandle(forWritingTo: url)
        try again.seekToEnd()
        try again.write(contentsOf: Data("[pasting]\ncontextual_suggestions = \(!saved.contextualSuggestions)\n".utf8))
        try again.close()
        try await Task.sleep(for: .milliseconds(600))
        #expect(prefs.contextualSuggestions == !saved.contextualSuggestions)
    }
}
