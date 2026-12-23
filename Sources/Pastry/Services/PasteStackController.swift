import AppKit
import SwiftUI

/// Runs the paste stack: puts each item on the clipboard in turn and moves to the next one after every ⌘V.
///
/// Watching for ⌘V uses a listen-only keyboard event tap, which works because Pastry already has Accessibility
/// access. It only looks at key presses while a stack is on, and only reacts to ⌘V.
@MainActor
final class PasteStackController: ObservableObject {
    @Published private(set) var stack: PasteStack?

    private let store: ClipStore
    private let monitor: ClipboardMonitor
    private var tap: CFMachPort?
    private var tapSource: CFRunLoopSource?
    private var hud: NSPanel?

    var isActive: Bool { stack != nil }

    init(store: ClipStore, monitor: ClipboardMonitor) {
        self.store = store
        self.monitor = monitor
        monitor.onCapture = { [weak self] clip in self?.captured(clip) }
    }

    /// Starts a stack. With no items, everything you copy next is added to it.
    func start(with items: [Clip] = []) {
        stack = PasteStack(items: items)
        if let first = stack?.current { put(first) }
        startTap()
        showHUD()
    }

    func stop() {
        stack = nil
        stopTap()
        hud?.orderOut(nil)
        hud = nil
    }

    /// Shows a stack without touching the clipboard or keyboard, for snapshots.
    func preview(_ stack: PasteStack) {
        self.stack = stack
    }

    func toggle() {
        if isActive { stop() } else { start() }
    }

    private func captured(_ clip: Clip) {
        // Copies made while the stack is on join it. The first one is already on the clipboard.
        stack?.append(clip)
    }

    fileprivate func didPaste() {
        guard stack != nil else { return }
        if let next = stack?.advance() {
            put(next)
        } else {
            stop()
        }
    }

    private func put(_ clip: Clip) {
        PasteService.write([clip], plain: false, store: store)
        // Don't record our own clipboard write as a new copy.
        monitor.ignoreCurrentChange()
    }

    // MARK: Keyboard tap

    private func startTap() {
        guard tap == nil else { return }
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        guard
            let tap = CGEvent.tapCreate(
                tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly, eventsOfInterest: mask,
                callback: pasteStackTapCallback, userInfo: Unmanaged.passUnretained(self).toOpaque())
        else { return }
        self.tap = tap
        tapSource = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), tapSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func stopTap() {
        if let tapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), tapSource, .commonModes) }
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        tap = nil
        tapSource = nil
    }

    fileprivate func reenableTap() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
    }

    // MARK: Floating label

    private func showHUD() {
        guard hud == nil, let screen = NSScreen.main else { return }
        let size = NSSize(width: 300, height: 76)
        let panel = NSPanel(
            contentRect: NSRect(
                x: screen.visibleFrame.maxX - size.width - 16, y: screen.visibleFrame.maxY - size.height - 12,
                width: size.width, height: size.height),
            styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isFloatingPanel = true
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: PasteStackHUD(controller: self))
        panel.orderFrontRegardless()
        hud = panel
    }
}

/// Called by macOS for every key press while the tap is on. Must be a plain C function.
private func pasteStackTapCallback(
    proxy _: CGEventTapProxy, type: CGEventType, event: CGEvent, refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let controller = Unmanaged<PasteStackController>.fromOpaque(refcon).takeUnretainedValue()
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        DispatchQueue.main.async { MainActor.assumeIsolated { controller.reenableTap() } }
    } else if type == .keyDown, PasteStackKeys.isPaste(event) {
        // Give the app a moment to read the clipboard before the next item replaces it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { MainActor.assumeIsolated { controller.didPaste() } }
    }
    return Unmanaged.passUnretained(event)
}

enum PasteStackKeys {
    /// ⌘V with no other modifiers. ⇧⌥⌘V and similar "paste and match style" variants also count.
    static func isPaste(_ event: CGEvent) -> Bool {
        isPaste(keyCode: event.getIntegerValueField(.keyboardEventKeycode), flags: event.flags)
    }

    static func isPaste(keyCode: Int64, flags: CGEventFlags) -> Bool {
        keyCode == 9 && flags.contains(.maskCommand) && !flags.contains(.maskControl)
    }
}

/// The floating "Paste Stack · 3 left" label in the top-right corner.
struct PasteStackHUD: View {
    @ObservedObject var controller: PasteStackController

    var body: some View {
        let stack = controller.stack
        HStack(spacing: Space.m) {
            Image(nsImage: MenuBarIcon.image())
                .renderingMode(.template)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(title(stack)).font(Typography.bodyStrong)
                Text(subtitle(stack)).font(Typography.subtitle).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Button("Done") { controller.stop() }
                .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .frame(width: 300, height: 76)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func title(_ stack: PasteStack?) -> String {
        let left = stack?.remaining ?? 0
        return left == 0 ? "Paste Stack" : "Paste Stack · \(left) left"
    }

    private func subtitle(_ stack: PasteStack?) -> String {
        guard let next = stack?.current else { return "Copy things to add them, then ⌘V to paste in order" }
        let text = next.customTitle ?? next.text ?? next.linkTitle ?? next.typeLabel
        return "Next: " + text.replacingOccurrences(of: "\n", with: " ")
    }
}
