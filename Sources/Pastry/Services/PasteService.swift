import AppKit
import ApplicationServices

/// Puts clips on the pasteboard and pastes them into the front app.
@MainActor
enum PasteService {
    /// Whether a paste drops formatting. Return, double-click, ⌘1–9, and the menu's first paste item use the
    /// default from Settings; Shift-Return and the menu's second paste item do the opposite.
    nonisolated static func isPlain(alternate: Bool, plainByDefault: Bool) -> Bool {
        alternate != plainByDefault
    }

    /// The default for one app: its own rule wins, and "always plain" beats "always formatted" if an app is on both
    /// lists. Apps on neither list, and pastes with no known target app, use the global setting.
    nonisolated static func defaultIsPlain(
        app: String?, plainApps: [String], formattedApps: [String], plainByDefault: Bool
    ) -> Bool {
        guard let app else { return plainByDefault }
        if plainApps.contains(app) { return true }
        if formattedApps.contains(app) { return false }
        return plainByDefault
    }

    static func write(_ clips: [Clip], plain: Bool, store: ClipStore, to pb: NSPasteboard = .general) {
        pb.clearContents()
        guard let first = clips.first else { return }

        if clips.count > 1 {
            let files = clips.flatMap(\.fileURLs)
            if !plain, files.count == clips.flatMap({ $0.filePaths ?? [] }).count, !files.isEmpty,
                clips.allSatisfy({ $0.kind == .file })
            {
                pb.writeObjects(files as [NSURL])
            } else {
                pb.setString(clips.map { plainText(for: $0) }.joined(separator: "\n"), forType: .string)
            }
            return
        }

        switch first.kind {
        case .text, .color:
            if !plain, let rtf = first.rtf { pb.setData(rtf, forType: .rtf) }
            pb.setString(first.text ?? "", forType: .string)
        case .link:
            pb.setString(first.text ?? "", forType: .string)
            if !plain { pb.setString(first.text ?? "", forType: .URL) }
        case .image:
            if let url = store.imageURL(first.imageName), let image = NSImage(contentsOf: url) {
                pb.writeObjects([image])
            }
        case .file:
            if plain {
                pb.setString(first.filePaths?.joined(separator: "\n") ?? "", forType: .string)
            } else {
                pb.writeObjects(first.fileURLs as [NSURL])
            }
        }
    }

    static func plainText(for clip: Clip) -> String {
        switch clip.kind {
        case .file: clip.filePaths?.joined(separator: "\n") ?? ""
        case .image: ""
        default: clip.text ?? ""
        }
    }

    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func requestTrust() {
        // The value of `kAXTrustedCheckOptionPrompt`, which Swift 6 rejects as a mutable C global.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    static func openAccessibilitySettings() {
        requestTrust()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Sends Command-V to whatever app is in front.
    static func sendPasteKeystroke() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let vKey: CGKeyCode = 9
        let down = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cgAnnotatedSessionEventTap)
        up?.post(tap: .cgAnnotatedSessionEventTap)
    }
}
