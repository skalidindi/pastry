import AppKit
import Quartz
import SwiftUI
import WebKit

/// A borderless panel that takes keyboard focus without activating Pastry,
/// so the app you were in stays in front and receives the paste.
final class StripPanel: NSPanel, @preconcurrency QLPreviewPanelDataSource {
    var previewURLs: [URL] = []

    init() {
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isMovable = false
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func acceptsPreviewPanelControl(_: QLPreviewPanel!) -> Bool { true }

    // Quick Look calls these on the main thread.
    override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
        MainActor.assumeIsolated {
            panel.dataSource = self
            panel.level = NSWindow.Level(rawValue: level.rawValue + 1)
        }
    }

    override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {
        MainActor.assumeIsolated { panel.dataSource = nil }
    }

    func numberOfPreviewItems(in _: QLPreviewPanel!) -> Int { previewURLs.count }

    func previewPanel(_: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        previewURLs[index] as NSURL
    }
}

/// A small in-app browser for previewing links.
final class LinkPreviewWindow: NSPanel {
    private let web = WKWebView()

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 1100, height: 760),
            styleMask: [.titled, .closable, .resizable, .nonactivatingPanel],
            backing: .buffered, defer: false)
        contentView = web
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
    }

    /// Opens the page in the free space above or below the strip.
    func load(_ url: URL, avoiding strip: NSRect) {
        title = url.host ?? url.absoluteString
        web.load(URLRequest(url: url))
        if let screen = NSScreen.screens.first(where: { $0.frame.intersects(strip) }) ?? NSScreen.main {
            let visible = screen.visibleFrame
            let space =
                strip.midY < visible.midY
                ? NSRect(x: visible.minX, y: strip.maxY, width: visible.width, height: visible.maxY - strip.maxY)
                : NSRect(x: visible.minX, y: visible.minY, width: visible.width, height: strip.minY - visible.minY)
            let size = NSSize(width: min(1100, space.width - 80), height: min(760, space.height - 40))
            setFrame(
                NSRect(
                    x: space.midX - size.width / 2, y: space.midY - size.height / 2,
                    width: size.width, height: size.height), display: true)
        }
        makeKeyAndOrderFront(nil)
    }
}

/// The strip stays non-activating, so the first click should reach its content.
final class StripHostingView: NSHostingView<StripView> {
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }
}
