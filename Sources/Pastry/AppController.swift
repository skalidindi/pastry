import AppKit
import Combine
import KeyboardShortcuts
import SwiftUI

@MainActor
final class AppController: NSObject, NSApplicationDelegate, ObservableObject {
    @Published var isPaused = false {
        didSet {
            monitor?.isPaused = isPaused
            panel?.model.isCapturePaused = isPaused
        }
    }

    /// True while the next copy will be left out of history.
    @Published var skipsNextCopy = false {
        didSet { monitor?.skipsNextCopy = skipsNextCopy }
    }

    private let prefs = Preferences.shared
    private var store: ClipStore?
    private var monitor: ClipboardMonitor?
    private var panel: PanelController?
    private var pruneTimer: Timer?
    private var expiryTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private var imageTextIndexer: ImageTextIndexer?
    @Published private(set) var pasteStack: PasteStackController?
    /// The clips the menu bar's Recent list can show, newest first. Whether it shows them is `prefs.menuRecents`.
    @Published private(set) var recentClips: [Clip] = []
    /// Keeps config.toml in step with Settings. Off in demo mode, so trying Pastry doesn't touch your file.
    private(set) var configSync: ConfigSync?
    let updater = Updater()
    private lazy var settings = SettingsWindowController(controller: self)
    private lazy var onboarding = OnboardingWindowController(prefs: prefs)

    func applicationDidFinishLaunching(_: Notification) {
        let args = CommandLine.arguments
        if args.contains("--snapshot") {
            Snapshot.run(arguments: args)
            exit(0)
        }
        if let i = args.firstIndex(of: "--settings-snapshot"), i + 1 < args.count {
            SettingsSnapshot.run(controller: self, outputDirectory: URL(fileURLWithPath: args[i + 1]))
            exit(0)
        }

        NSApp.setActivationPolicy(.accessory)
        let demo = args.contains("--demo")
        if !demo {
            let sync = ConfigSync(prefs: prefs)
            sync.start()
            configSync = sync
        }
        let store = demo ? SampleData.makeStore() : ClipStore(directory: prefs.storageDirectory)
        self.store = store

        store.$clips
            .map { MenuRecents.pick(from: $0) }
            .removeDuplicates { $0.map(\.id) == $1.map(\.id) }
            .sink { [weak self] in self?.recentClips = $0 }
            .store(in: &cancellables)

        let monitor = ClipboardMonitor(store: store)
        monitor.onSkipNextChange = { [weak self] on in
            DispatchQueue.main.async { self?.skipsNextCopy = on }
        }
        monitor.start()
        self.monitor = monitor
        pasteStack = PasteStackController(store: store, monitor: monitor)
        let indexer = ImageTextIndexer(store: store)
        indexer.start()
        imageTextIndexer = indexer

        let panel = PanelController(store: store)
        panel.onOpenSettings = { [weak self] in self?.openSettings() }
        panel.onTogglePause = { [weak self] in self?.isPaused.toggle() }
        panel.onPasteStack = { [weak self] clips in self?.pasteStack?.start(with: clips) }
        self.panel = panel
        Log.app.info(
            "Launched \(AppVersion.current.display, privacy: .public) on macOS \(ProcessInfo.processInfo.operatingSystemVersionString, privacy: .public); accessibility \(PasteService.isTrusted ? "allowed" : "not allowed", privacy: .public)"
        )

        // `config.toml` and Settings both write `prefs.openShortcut`; KeyboardShortcuts registers the hot key.
        KeyboardShortcuts.setShortcut(prefs.openShortcut.shortcut, for: .openPastry)
        KeyboardShortcuts.onKeyUp(for: .openPastry) { [weak self] in
            MainActor.assumeIsolated { self?.togglePanel() }
        }
        prefs.$openShortcut.dropFirst().removeDuplicates()
            .sink { combo in
                if KeyboardShortcuts.getShortcut(for: .openPastry) != combo.shortcut {
                    KeyboardShortcuts.setShortcut(combo.shortcut, for: .openPastry)
                }
            }
            .store(in: &cancellables)

        store.optimizeImages = prefs.optimizeImages
        if prefs.optimizeImages { Task { await store.optimizeStoredImages() } }
        prefs.$optimizeImages.dropFirst().removeDuplicates()
            .sink { [weak store] on in
                store?.optimizeImages = on
                if on { Task { await store?.optimizeStoredImages() } }
            }
            .store(in: &cancellables)

        if !demo {
            prefs.$storagePath.dropFirst().removeDuplicates()
                .sink { [weak self] _ in DispatchQueue.main.async { self?.relocateStorage() } }
                .store(in: &cancellables)
        }

        prefs.$maxItems.combineLatest(prefs.$retention, prefs.$keepImagesFor)
            .sink { [weak self] _, _, _ in DispatchQueue.main.async { self?.prune() } }
            .store(in: &cancellables)
        pruneTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.prune() }
        }
        expiryTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { _ = self?.store?.removeExpired() }
        }
        expiryTimer?.tolerance = 2

        if demo {
            panel.show()
        } else if !prefs.hasCompletedOnboarding || args.contains("--onboarding") {
            onboarding.show(firstLaunch: !prefs.hasCompletedOnboarding)
        }
    }

    func showOnboarding() {
        panel?.hide(animated: false)
        onboarding.show()
    }

    func applicationWillTerminate(_: Notification) {
        store?.flush(wait: true)
    }

    /// Puts a Recent menu item's text on the clipboard. It doesn't paste: the menu doesn't know where you want it.
    func copyRecent(_ clip: Clip) {
        guard let text = clip.text else { return }
        Pasteboard.copy(text)
        Sounds.play(.copy)
    }

    func togglePanel() {
        panel?.toggle()
    }

    func openSettings() {
        panel?.hide(animated: false)
        settings.show()
    }

    /// A bug-report summary. Counts and versions only; see `Diagnostics`.
    func diagnosticsReport() -> String {
        var counts: [String: Int] = [:]
        for clip in store?.clips ?? [] { counts[clip.kind.rawValue, default: 0] += 1 }
        let facts = Diagnostics.Facts(
            version: AppVersion.current.display.replacingOccurrences(of: "Version ", with: ""),
            macOS: ProcessInfo.processInfo.operatingSystemVersionString,
            architecture: Diagnostics.architecture,
            language: Locale.preferredLanguages.first ?? "unknown",
            accessibilityAllowed: PasteService.isTrusted,
            customStorage: !prefs.storagePath.isEmpty,
            clipCounts: counts, shelfCount: store?.pinboards.count ?? 0,
            updaterAvailable: updater.isAvailable)
        return Diagnostics.report(facts, log: Diagnostics.recentLog())
    }

    func clearHistory() {
        let alert = NSAlert()
        alert.messageText = String(localized: "Clear clipboard history?")
        alert.informativeText = String(
            localized: "Items on a shelf and cards with a keyword stay. This can't be undone.")
        alert.addButton(withTitle: String(localized: "Clear History"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        alert.buttons.first?.hasDestructiveAction = true
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn {
            store?.clearHistory()
        }
    }

    /// Saves history, pinboards, and images to one file.
    func exportHistory() {
        guard let store else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Pastry History \(Date().formatted(.iso8601.year().month().day())).json"
        NSApp.activate()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try store.exportArchive().encoded().write(to: url, options: .atomic)
        } catch {
            Log.storage.error("\(error.localizedDescription, privacy: .public)")
            showAlert("Couldn't export history", error.localizedDescription)
        }
    }

    /// Adds clips and pinboards from an export to the current history.
    func importHistory() {
        guard let store else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.prompt = "Import"
        NSApp.activate()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let added = store.importArchive(try HistoryArchive.decode(Data(contentsOf: url)))
            showAlert(
                "Import complete",
                added == 1 ? String(localized: "Added 1 item.") : String(localized: "Added \(added) items."))
        } catch {
            Log.storage.error("\(error.localizedDescription, privacy: .public)")
            showAlert("Couldn't import history", error.localizedDescription)
        }
    }

    /// Moves history to the folder chosen in Settings or config.toml, merging with any history already there.
    /// Puts the setting back if that fails.
    private func relocateStorage() {
        guard let store, store.persists else { return }
        let target = prefs.storageDirectory
        guard target.standardizedFileURL.path != store.directory.standardizedFileURL.path else { return }
        do {
            try store.relocate(to: target)
        } catch {
            Log.storage.error("\(error.localizedDescription, privacy: .public)")
            showAlert("Couldn't move history", error.localizedDescription)
            revertStoragePath()
        }
    }

    private func revertStoragePath() {
        guard let store else { return }
        let isDefault = store.directory.standardizedFileURL.path == ClipStore.defaultDirectory.standardizedFileURL.path
        prefs.storagePath = isDefault ? "" : store.directory.path
    }

    private func showAlert(_ title: LocalizedStringResource, _ message: String) {
        let alert = NSAlert()
        alert.messageText = String(localized: title)
        alert.informativeText = message
        alert.runModal()
    }

    private func prune() {
        guard let store else { return }
        store.maxItems = prefs.maxItems
        let now = Date()
        store.prune(
            olderThan: prefs.retention.interval.map { now.addingTimeInterval(-$0) },
            imagesOlderThan: prefs.keepImagesFor.interval.map { now.addingTimeInterval(-$0) })
    }
}
