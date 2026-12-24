import AppKit
import Quartz
import SwiftUI
import WebKit

@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    let panel = StripPanel()
    let model: StripModel
    let store: ClipStore
    var keyMonitor: Any?
    var undoStack: [[(index: Int, clip: Clip)]] = []
    var linkWindow: LinkPreviewWindow?
    var selectionObserver: Any?
    private(set) var isShown = false
    var presentation = 0
    var restingFrame = NSRect.zero
    let prefs = Preferences.shared
    var onOpenSettings: () -> Void = {}
    var onTogglePause: () -> Void = {}
    /// Starts a paste stack with the selected clips, in the order they were selected.
    var onPasteStack: (([Clip]) -> Void)?

    static let digitKeys: [UInt16: Int] = [18: 1, 19: 2, 20: 3, 21: 4, 23: 5, 22: 6, 26: 7, 28: 8, 25: 9]

    init(store: ClipStore) {
        self.store = store
        model = StripModel(store: store)
        super.init()
        model.perform = { [weak self] action in self?.handle(action) }

        let host = StripHostingView(rootView: StripView(model: model))
        panel.contentView = Self.glass(around: host)
        panel.delegate = self
        if store.persists {
            model.claimSuggestionTip = { [prefs] in
                prefs.claimSuggestionTip(available: ContextualSuggestions.available)
            }
            model.enableContextualSuggestions = { [prefs] in prefs.chooseContextualSuggestions(true) }
        }
        model.sharing.panel = panel
        model.sharing.onShared = { [weak self] in self?.hide() }

        selectionObserver = model.$selection.sink { [weak self] _ in
            DispatchQueue.main.async { self?.refreshQuickLook() }
        }
    }

    /// Rounded translucent glass behind the strip: Liquid Glass on macOS 26 and later, a blurred HUD material before.
    private static func glass(around content: NSView) -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = .regular
            // A little warmth, so the strip reads as Pastry's rather than a gray panel.
            glass.tintColor = Palette.glassTint
            glass.cornerRadius = StripLayout.cornerRadius
            glass.contentView = content
            return glass
        }
        let effect = NSVisualEffectView()
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.maskImage = roundedMask(radius: StripLayout.cornerRadius)
        content.translatesAutoresizingMaskIntoConstraints = false
        effect.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: effect.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: effect.trailingAnchor),
            content.topAnchor.constraint(equalTo: effect.topAnchor),
            content.bottomAnchor.constraint(equalTo: effect.bottomAnchor),
        ])
        return effect
    }

    /// A stretchable rounded-rectangle mask for `NSVisualEffectView.maskImage`.
    private static func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }

    // MARK: Show and hide

    func toggle() {
        if isShown { hide() } else { show() }
    }

    func show() {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main
        else { return }
        model.compact = prefs.compactStrip
        panel.sharingType = prefs.hideFromScreenSharing ? .none : .readOnly
        let target = NSWorkspace.shared.frontmostApplication
        model.targetBundleID = target?.bundleIdentifier
        model.targetPID = target?.processIdentifier
        model.contextualSuggestions = prefs.contextualSuggestions
        model.semanticSearch = prefs.semanticSearch
        model.excludedApps = Set(prefs.ignoredBundleIDs + prefs.expiringBundleIDs)
        model.position = prefs.stripPosition
        let frame = StripLayout.frame(
            position: model.position, height: StripLayout.panelHeight(compact: model.compact),
            screen: screen.frame, visible: screen.visibleFrame)
        model.prepareForShow(targetApp: target?.localizedName)
        presentation += 1
        isShown = true
        panel.ignoresMouseEvents = false
        let reversing = panel.isVisible && restingFrame == frame
        restingFrame = frame
        if !Motion.isOn {
            panel.setFrame(frame, display: false)
            panel.alphaValue = 1
        } else if !reversing {
            panel.setFrame(StripLayout.offscreen(frame, position: model.position), display: false)
            panel.alphaValue = 0
        }
        panel.makeKeyAndOrderFront(nil)
        if Motion.isOn {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.28
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.18, 0.82, 0.24, 1)
                panel.animator().setFrame(frame, display: true)
                panel.animator().alphaValue = 1
            }
        }
        installKeyMonitor()
    }

    func hide(animated: Bool = true, completion: (@MainActor () -> Void)? = nil) {
        guard isShown else { return }
        isShown = false
        model.endSession()
        model.sharing.dismiss()
        removeKeyMonitor()
        if QLPreviewPanel.sharedPreviewPanelExists(), QLPreviewPanel.shared().isVisible {
            QLPreviewPanel.shared().orderOut(nil)
        }
        linkWindow?.orderOut(nil)
        model.showNumbers = false
        panel.ignoresMouseEvents = true
        guard animated && Motion.isOn else {
            panel.orderOut(nil)
            completion?()
            return
        }
        let current = presentation
        let destination = StripLayout.offscreen(restingFrame, position: model.position)
        NSAnimationContext.runAnimationGroup(
            { ctx in
                ctx.duration = completion == nil ? 0.19 : 0.13
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.4, 0, 0.78, 0.48)
                panel.animator().setFrame(destination, display: true)
                panel.animator().alphaValue = 0
            },
            completionHandler: { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.presentation == current, !self.isShown else { return }
                    self.panel.orderOut(nil)
                    completion?()
                }
            })
    }

    func windowDidResignKey(_: Notification) {
        guard isShown, !model.sharing.active else { return }
        if QLPreviewPanel.sharedPreviewPanelExists(), QLPreviewPanel.shared().isVisible { return }
        if linkWindow?.isVisible == true { return }
        hide()
    }

    // MARK: Actions

    func handle(_ action: StripAction) {
        let clips = model.selectedClips
        switch action {
        case .paste(let plain):
            paste(clips, plain: plain)
        case .pasteTransformed(let transform):
            let text = clips.map(PasteService.plainText(for:)).joined(separator: "\n")
            guard let result = transform.apply(text) else { return }
            pasteText(result)
        case .pasteMerged(let separator):
            let result = separator.merge(clips.map(PasteService.plainText(for:)))
            guard !result.isEmpty else { return }
            pasteText(result)
        case .copy:
            guard !clips.isEmpty else { return }
            PasteService.write(clips, plain: false, store: store)
            hide()
        case .pasteStack:
            guard !clips.isEmpty else { return }
            hide { [weak self] in self?.onPasteStack?(clips) }
        case .copyImageText:
            let text = clips.compactMap(\.recognizedText).filter { !$0.isEmpty }.joined(separator: "\n\n")
            guard !text.isEmpty else { return }
            Pasteboard.copy(text)
            hide()
        case .quickLook:
            toggleQuickLook()
        case .open:
            for clip in clips {
                if let url = clip.linkURL { NSWorkspace.shared.open(url) }
                for url in clip.fileURLs { NSWorkspace.shared.open(url) }
            }
            hide()
        case .smart(let action):
            hide()
            perform(action, clip: clips.last)
        case .copyColor(let code):
            guard let text = clips.last?.text, let color = ColorParser.parse(text) else { return }
            Pasteboard.copy(code.format(color))
            hide()
        case .openSource:
            for url in clips.compactMap(\.sourcePage) { NSWorkspace.shared.open(url) }
            hide()
        case .reveal:
            NSWorkspace.shared.activateFileViewerSelecting(clips.flatMap(\.fileURLs))
            hide()
        case .delete:
            deleteSelection()
        case .edit:
            if let clip = clips.last, [.text, .link, .color].contains(clip.kind) { model.editor = .editClip(clip.id) }
        case .showQR:
            if let clip = clips.last, let text = clip.qrText, QRCode.canEncode(text) {
                model.editor = .showQR(clip.id)
            }
        case .rename:
            if let clip = clips.last { model.editor = .renameClip(clip.id) }
        case .setKeyword:
            if let clip = clips.last { model.editor = .setKeyword(clip.id) }
        case .pin(let board):
            store.togglePin(Set(clips.map(\.id)), board: board)
        case .newPinboard:
            model.editor = .newPinboard(pinning: Set(clips.map(\.id)))
        case .undo:
            guard let last = undoStack.popLast() else {
                NSSound.beep()
                return
            }
            store.restore(last)
            model.selection = last.map(\.clip.id)
        }
    }

    func perform(_ action: SmartAction, clip: Clip?) {
        switch action {
        case .addToCalendar(let date, let allDay, let title):
            let ics = SmartAction.calendarFile(date: date, allDay: allDay, title: title, notes: clip?.text ?? "")
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(
                "Pastry Event \(UUID().uuidString).ics")
            guard (try? ics.write(to: url, atomically: true, encoding: .utf8)) != nil else { return }
            NSWorkspace.shared.open(url)
        case .openInMaps(let address):
            var components = URLComponents(string: "maps://")
            components?.queryItems = [URLQueryItem(name: "q", value: address)]
            if let url = components?.url { NSWorkspace.shared.open(url) }
        case .call(let phone):
            let digits = phone.filter { $0.isNumber || $0 == "+" }
            if let url = URL(string: "tel:\(digits)") { NSWorkspace.shared.open(url) }
        case .track(_, _, let url):
            NSWorkspace.shared.open(url)
        }
    }

    func paste(_ clips: [Clip], plain: Bool) {
        guard !clips.isEmpty else { return }
        PasteService.write(clips, plain: plain, store: store)
        if let app = model.targetBundleID { store.recordPaste(clips.map(\.id), into: app) }
        Sounds.play(.paste)
        dismissForPaste()
    }

    func pasteText(_ text: String) {
        Pasteboard.copy(text)
        Sounds.play(.paste)
        dismissForPaste()
    }

    func dismissForPaste() {
        let target = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let current = presentation
        let change = NSPasteboard.general.changeCount
        hide { [weak self] in
            guard let self else { return }
            if target == ProcessInfo.processInfo.processIdentifier,
                NSApp.mainWindow?.identifier == OnboardingWindowController.tourID
            {
                guard self.presentation == current, !self.isShown, NSApp.isActive,
                    NSPasteboard.general.changeCount == change
                else { return }
                NotificationCenter.default.post(name: .pasteIntoTour, object: NSApp.mainWindow)
                return
            }
            guard self.prefs.pasteDirectly else { return }
            guard PasteService.isTrusted else {
                PasteService.requestTrust()
                return
            }
            // Let AppKit return focus. A rapid reopen, app switch or new copy invalidates this paste.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
                guard let self, self.presentation == current, !self.isShown,
                    NSWorkspace.shared.frontmostApplication?.processIdentifier == target,
                    NSPasteboard.general.changeCount == change
                else { return }
                PasteService.sendPasteKeystroke()
            }
        }
    }

    func deleteSelection() {
        let ids = Set(model.selection)
        guard !ids.isEmpty else { return }
        let before = model.results.map(\.id)
        let firstIndex = before.firstIndex { ids.contains($0) } ?? 0
        undoStack.append(store.delete(ids))
        let remaining = model.results.map(\.id)
        model.selection = remaining.isEmpty ? [] : [remaining[min(firstIndex, remaining.count - 1)]]
    }

}
