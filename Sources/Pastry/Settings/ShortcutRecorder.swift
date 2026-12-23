import AppKit
import KeyboardShortcuts
import SwiftUI

/// Only modifier glyphs split off. Space, F12 and other key names stay on one key.
struct Keycap: View {
    let text: String
    var compact = false
    @Environment(\.colorScheme) private var scheme

    static func parts(_ text: String) -> [String] {
        let prefix = text.prefix { "⌃⌥⇧⌘".contains($0) }
        let key = text.dropFirst(prefix.count)
        return prefix.map(String.init) + (key.isEmpty ? [] : [String(key)])
    }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(Self.parts(text).enumerated()), id: \.offset) { _, key in
                Text(verbatim: key)
                    .font(compact ? Typography.caption : Typography.label)
                    .padding(.horizontal, 5)
                    .frame(minWidth: compact ? 19 : 24, minHeight: compact ? 18 : 21)
                    .background(
                        LinearGradient(
                            colors: Palette.keycap(scheme),
                            startPoint: .top, endPoint: .bottom),
                        in: RoundedRectangle(cornerRadius: 5)
                    )
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.black.opacity(0.09), lineWidth: 0.6))
                    .shadow(color: .black.opacity(0.22), radius: 0.4, y: 1.5)
            }
        }
        .fixedSize()
        .padding(3)
        .padding(.bottom, 1)
        .background(Color.primary.opacity(compact ? 0 : 0.09), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: text))
    }
}

/// SwiftUI draws the keys. The native recorder remains the field editor so that
/// keyboard layout, conflict checks, Escape and hotkey suspension stay in sync.
private struct RecorderField: NSViewRepresentable {
    @MainActor final class Input {
        weak var field: KeyboardShortcuts.RecorderCocoa?

        var active: Bool { field?.currentEditor() != nil }

        func focus(_ enabled: Bool) {
            guard let field, let window = field.window else { return }
            if enabled { window.makeFirstResponder(field) } else if active { window.makeFirstResponder(nil) }
        }
    }

    let input: Input
    let save: (KeyboardShortcuts.Shortcut?) -> Void

    func makeNSView(context _: Context) -> KeyboardShortcuts.RecorderCocoa {
        let field = KeyboardShortcuts.RecorderCocoa(for: .openPastry, onChange: save)
        field.focusRingType = .none
        input.field = field
        return field
    }

    func updateNSView(_: KeyboardShortcuts.RecorderCocoa, context _: Context) {}
}

struct ShortcutRecorder: View {
    @Binding var combo: KeyCombo
    @StateObject private var input = Box(RecorderField.Input())
    @StateObject private var recording = Box(false)
    @StateObject private var saved = Box<UUID?>(nil)
    @StateObject private var hovered = Box(false)
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 7) {
            if saved.value != nil {
                Image(systemName: "checkmark").font(Typography.icon)
                    .foregroundStyle(.green).accessibilityHidden(true)
                    .transition(.opacity.combined(with: .scale))
            }
            if !recording.value && combo.shortcut != KeyCombo.defaultOpen.shortcut {
                Button {
                    save(nil)
                } label: {
                    Image(systemName: "arrow.counterclockwise").frame(width: 22, height: 24)
                }
                .buttonStyle(.borderless)
                .help("Reset to \(KeyCombo.defaultOpen.display)")
                .accessibilityLabel("Reset shortcut to \(KeyCombo.defaultOpen.display)")
            }
            Button {
                input.value.focus(!recording.value)
                syncFocus()
            } label: {
                if recording.value {
                    RecordingPrompt()
                } else {
                    Keycap(text: combo.display)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8).strokeBorder(
                                Palette.caramel(scheme).opacity(hovered.value ? 0.7 : 0), lineWidth: 1))
                }
            }
            .buttonStyle(.plain)
            .onHover { hovered.value = $0 }
            .help(recording.value ? "Press the new shortcut, or Esc to cancel" : "Click to change")
            .accessibilityLabel(recording.value ? "Press the new shortcut, or Esc to cancel" : "Open Pastry")
            .accessibilityValue(Text(verbatim: combo.display))
            .accessibilityIdentifier("open-shortcut")
            .background {
                RecorderField(input: input.value, save: save)
                    .opacity(0).allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .fixedSize()
        .animation(Motion.ease(0.15), value: recording.value)
        .animation(Motion.ease(0.18), value: saved.value)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didUpdateNotification)) { note in
            if let window = note.object as? NSWindow, window === input.value.field?.window { syncFocus() }
        }
        .onDisappear { input.value.focus(false) }
        .task(id: saved.value) {
            guard saved.value != nil else { return }
            try? await Task.sleep(for: .seconds(1.2))
            if !Task.isCancelled { saved.value = nil }
        }
    }

    private func syncFocus() {
        let active = input.value.active
        guard recording.value != active else { return }
        recording.value = active
        if active { saved.value = nil }
    }

    private func save(_ shortcut: KeyboardShortcuts.Shortcut?) {
        if let shortcut {
            combo = KeyCombo(shortcut)
        } else {
            KeyboardShortcuts.reset(.openPastry)
            combo = .defaultOpen
        }
        input.value.focus(false)
        recording.value = false
        saved.value = UUID()
    }
}

private struct RecordingPrompt: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.08)) { tick in
            let modifiers = NSEvent.modifierFlags.ks_symbolicRepresentation
            let pulse = 0.75 + 0.25 * sin(tick.date.timeIntervalSinceReferenceDate * 5)
            HStack(spacing: 7) {
                Circle().fill(Palette.caramel(scheme)).frame(width: 7, height: 7)
                    .opacity(Motion.isOn ? pulse : 1)
                if modifiers.isEmpty {
                    Text("Press shortcut").font(Typography.label)
                } else {
                    Keycap(text: modifiers, compact: true)
                }
                Keycap(text: "esc", compact: true)
            }
            .padding(.leading, 10).padding(.trailing, 3)
            .frame(minWidth: 150, minHeight: 29)
            .background(Colors.page, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.caramel(scheme), lineWidth: 1))
        }
    }
}
