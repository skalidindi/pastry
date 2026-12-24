import AppKit
import Quartz
import SwiftUI
import WebKit

extension PanelController {
    // MARK: Keyboard

    func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            assumeMainThread {
                guard let self, self.isShown else { return event }
                if event.type == .flagsChanged {
                    let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                    self.model.showNumbers = flags == .command && self.model.editor == nil
                    return event
                }
                return self.handleKey(event) ? nil : event
            }
        }
    }

    func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    /// Returns true when the key was handled and should not reach the search field.
    func handleKey(_ event: NSEvent) -> Bool {
        if model.sharing.active {
            if event.keyCode == 53 && (model.sharing.preparing || model.sharing.problem != nil) {
                model.sharing.dismiss()
                return true
            }
            return false
        }
        if model.editor != nil { return false }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let cmd = flags.contains(.command)
        let shift = flags.contains(.shift)
        let searchEmpty = model.query.isEmpty
        if event.keyCode == 49 || event.keyCode == 36 || event.keyCode == 76 { model.freezeRanking() }

        switch event.keyCode {
        case 53:  // Escape
            if quickLookVisible || linkWindow?.isVisible == true {
                toggleQuickLook()
            } else if model.suggestionIndex != nil {
                model.suggestionIndex = nil
            } else if model.selection.count > 1 {
                model.collapseSelection()
            } else if !model.query.isEmpty {
                model.query = ""
            } else if !model.tokens.isEmpty {
                model.tokens = []
            } else {
                hide()
            }
            return true
        case 123:  // Left
            if cmd { model.switchTab(-1) } else { model.move(-1, extend: shift) }
            return true
        case 124:  // Right
            if cmd { model.switchTab(1) } else { model.move(1, extend: shift) }
            return true
        case 126:  // Up
            if !model.suggestions.isEmpty { model.moveSuggestion(-1) } else if cmd { model.selectEdge(first: true) }
            return true
        case 125:  // Down
            if !model.suggestions.isEmpty { model.moveSuggestion(1) } else if cmd { model.selectEdge(first: false) }
            return true
        case 36, 76:  // Return, Enter
            if let token = model.highlightedSuggestion {
                model.apply(token)
            } else {
                handle(
                    .paste(
                        plain: PasteService.isPlain(
                            alternate: shift, plainByDefault: prefs.plainByDefault(for: model.targetBundleID))))
            }
            return true
        case 49:  // Space
            guard searchEmpty, !cmd else { return false }
            toggleQuickLook()
            return true
        case 51, 117:  // Delete, Forward Delete
            guard searchEmpty, !cmd else { return false }
            if !model.tokens.isEmpty, event.keyCode == 51 {
                model.tokens.removeLast()
            } else {
                deleteSelection()
            }
            return true
        default:
            break
        }

        guard cmd else { return false }
        if let digit = Self.digitKeys[event.keyCode] {
            let results = model.results
            if results.indices.contains(digit - 1) {
                paste(
                    [results[digit - 1]],
                    plain: PasteService.isPlain(
                        alternate: shift, plainByDefault: prefs.plainByDefault(for: model.targetBundleID)))
            }
            return true
        }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "s" where !flags.contains(.option) && !flags.contains(.control):
            guard !model.selection.isEmpty else { return true }
            model.sharing.start(shift ? .airDrop : .original, clips: model.selectedClips, store: store)
        case "c" where searchEmpty: handle(.copy)
        case "a" where searchEmpty: model.selectAll()
        case "o": handle(.open)
        case "f": model.focusRequest += 1
        case "e": handle(.edit)
        case "r": handle(.rename)
        case "k": handle(.setKeyword)
        case "z" where searchEmpty: handle(.undo)
        case "n": model.editor = shift ? .newPinboard(pinning: []) : .newText
        case "t": onTogglePause()
        case ",": onOpenSettings()
        case "q": NSApp.terminate(nil)
        default: return false
        }
        return true
    }
}
