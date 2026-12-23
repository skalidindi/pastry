import AppKit
import Quartz
import SwiftUI
import WebKit

extension PanelController {
    // MARK: Quick Look

    var quickLookVisible: Bool {
        QLPreviewPanel.sharedPreviewPanelExists() && QLPreviewPanel.shared().isVisible
    }

    func toggleQuickLook() {
        if quickLookVisible {
            QLPreviewPanel.shared().orderOut(nil)
            panel.makeKey()
            return
        }
        if linkWindow?.isVisible == true {
            linkWindow?.orderOut(nil)
            panel.makeKey()
            return
        }
        guard let clip = model.selectedClips.last else { return }
        if let url = clip.linkURL {
            let window = linkWindow ?? LinkPreviewWindow()
            linkWindow = window
            window.load(url, avoiding: panel.frame)
            return
        }
        guard let url = previewURL(for: clip) else {
            NSSound.beep()
            return
        }
        panel.previewURLs = [url]
        QLPreviewPanel.shared().makeKeyAndOrderFront(nil)
        QLPreviewPanel.shared().reloadData()
    }

    func refreshQuickLook() {
        guard quickLookVisible, let clip = model.selectedClips.last, let url = previewURL(for: clip) else { return }
        panel.previewURLs = [url]
        QLPreviewPanel.shared().reloadData()
    }

    func previewURL(for clip: Clip) -> URL? {
        switch clip.kind {
        case .image: return store.imageURL(clip.imageName)
        case .file: return clip.fileURLs.first
        case .link: return nil
        case .text, .color:
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Pastry-preview", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            if let rtf = clip.rtf {
                let url = dir.appendingPathComponent("\(clip.id.uuidString).rtf")
                try? rtf.write(to: url)
                return url
            }
            let url = dir.appendingPathComponent("\(clip.id.uuidString).txt")
            try? (clip.text ?? "").write(to: url, atomically: true, encoding: .utf8)
            return url
        }
    }
}
