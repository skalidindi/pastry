import AppKit
import SwiftUI

/// Renders every Settings pane to PNGs, light and dark, so the window can be checked without a screen.
///
///     Pastry --settings-snapshot <directory>
///
/// Writes `<pane>-light.png` and `<pane>-dark.png` for each pane, plus `<pane>-full.png`, a tall light render that
/// shows everything below the fold.
@MainActor
enum SettingsSnapshot {
    static func run(controller: AppController, outputDirectory: URL) {
        try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let updates = Updater(version: AppVersion(release: "0.1.0", build: "142"), status: .upToDate)
        let tall = CGSize(width: SettingsView.size.width, height: 1400)
        for pane in SettingsPane.allCases {
            for (dark, full) in [(false, false), (true, false), (false, true)] {
                let size = full ? tall : SettingsView.size
                let view = SettingsView(
                    prefs: .shared, controller: controller, updates: updates, pane: pane, size: size)
                let window = NSWindow(
                    contentRect: NSRect(origin: .zero, size: size),
                    styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered,
                    defer: false)
                window.titleVisibility = .hidden
                window.titlebarAppearsTransparent = true
                window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                window.contentView = NSHostingView(rootView: view)
                window.orderFrontRegardless()
                RunLoop.current.run(until: Date().addingTimeInterval(0.6))
                let name = "\(pane.rawValue)-\(full ? "full" : dark ? "dark" : "light").png"
                if let png = capture(window) {
                    try? png.write(to: outputDirectory.appendingPathComponent(name))
                    print("settings-snapshot: wrote \(name)")
                }
                window.orderOut(nil)
            }
        }
        renderOnboarding(to: outputDirectory)
        let store = SampleData.makeStore()
        let stack = PasteStackController(store: store, monitor: ClipboardMonitor(store: store))
        renderPasteStackHUD(controller: stack, to: outputDirectory)
    }

    /// Renders each page of the setup tour, light and dark, as `onboarding-<step>-<light|dark>.png`.
    static func renderOnboarding(to url: URL) {
        // The unbundled SwiftPM executable otherwise inherits its build folder's icon.
        if Bundle.main.bundleURL.pathExtension != "app", let icon = NSImage(contentsOfFile: "Resources/AppIcon.icns") {
            NSApp.applicationIconImage = icon
        }
        for step in OnboardingStep.allCases {
            for dark in [false, true] {
                let window = NSWindow(
                    contentRect: NSRect(origin: .zero, size: OnboardingView.size),
                    styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
                window.titleVisibility = .hidden
                window.titlebarAppearsTransparent = true
                window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                window.contentView = NSHostingView(rootView: OnboardingView(prefs: .shared, step: step) {})
                window.orderFrontRegardless()
                RunLoop.current.run(until: Date().addingTimeInterval(0.5))
                let name = "onboarding-\(step)-\(dark ? "dark" : "light").png"
                if let png = capture(window) {
                    try? png.write(to: url.appendingPathComponent(name))
                    print("settings-snapshot: wrote \(name)")
                }
                window.orderOut(nil)
            }
        }
    }

    /// Renders the paste stack's floating label with three items queued.
    static func renderPasteStackHUD(controller: PasteStackController, to url: URL) {
        let store = SampleData.makeStore()
        controller.preview(PasteStack(items: Array(store.clips.prefix(3))))
        for dark in [false, true] {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 340, height: 116), styleMask: [.borderless], backing: .buffered,
                defer: false)
            window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            window.backgroundColor = dark ? NSColor(white: 0.15, alpha: 1) : NSColor(white: 0.85, alpha: 1)
            window.contentView = NSHostingView(rootView: PasteStackHUD(controller: controller).padding(20))
            window.orderFrontRegardless()
            RunLoop.current.run(until: Date().addingTimeInterval(0.4))
            let file = url.appendingPathComponent("paste-stack-\(dark ? "dark" : "light").png")
            if let view = window.contentView?.superview, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)
            {
                view.cacheDisplay(in: view.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: file)
                print("settings-snapshot: wrote \(file.lastPathComponent)")
            }
            window.orderOut(nil)
        }
    }

    /// Draws the window's whole frame, title bar included, from its own backing store.
    private static func capture(_ window: NSWindow) -> Data? {
        guard let view = window.contentView?.superview,
            let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)
        else { return nil }
        view.cacheDisplay(in: view.bounds, to: rep)
        return rep.representation(using: .png, properties: [:])
    }
}
