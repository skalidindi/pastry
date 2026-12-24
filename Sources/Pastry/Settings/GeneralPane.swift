import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: General

struct GeneralPane: View {
    @ObservedObject var prefs: Preferences
    @ObservedObject var controller: AppController
    /// Bumped to re-read state that lives outside SwiftUI, like the login item status.
    @StateObject private var refresh = Box(0)
    @StateObject private var loginError = Box<String?>(nil)

    var body: some View {
        AccessibilityBanner(prefs: prefs)
        SettingsSection {
            SettingsRow("Open Pastry", icon: "keyboard", subtitle: "Press it anywhere to show your clipboard history.")
            {
                ShortcutRecorder(combo: $prefs.openShortcut)
            }
            SettingsRow("Launch at login", icon: "power", subtitle: loginSubtitle) {
                SettingsToggle(isOn: launchAtLogin).disabled(!LaunchAtLogin.isAvailable)
            }
            .id(refresh.value)
            SettingsRow(
                "Pause capture", icon: "pause.circle",
                subtitle: "While paused, Pastry doesn't record anything you copy."
            ) {
                SettingsToggle(isOn: $controller.isPaused)
            }
            SettingsRow(
                "Sound effects", icon: "speaker.wave.2", subtitle: "A soft tick when you copy and a pop when you paste."
            ) {
                SettingsToggle(isOn: $prefs.soundEffects)
            }
            SettingsRow(
                "Recent clips in the menu", icon: "list.bullet",
                subtitle:
                    "List your last five text clips in the menu bar menu. Click one to copy it. Anyone looking at your screen can read them."
            ) {
                SettingsToggle(isOn: $prefs.menuRecents)
            }
        }
        SettingsSection {
            SettingsRow("Quit Pastry", icon: "xmark.circle", subtitle: "Stops recording until you open it again.") {
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
    }

    private var loginSubtitle: LocalizedStringKey? {
        if !LaunchAtLogin.isAvailable {
            return "Available when you run Pastry.app. Install it with `mise run install`."
        }
        if LaunchAtLogin.needsApproval { return "Allow Pastry in System Settings → General → Login Items." }
        return loginError.value.map { LocalizedStringKey($0) }
    }

    private var launchAtLogin: Binding<Bool> {
        Binding(
            get: { LaunchAtLogin.isEnabled || LaunchAtLogin.needsApproval },
            set: { on in
                do {
                    try LaunchAtLogin.set(on)
                    loginError.value = nil
                } catch {
                    loginError.value = error.localizedDescription
                }
                refresh.value += 1
            }
        )
    }
}

/// A warning at the top of General while Pastry can't press ⌘V for you.
private struct AccessibilityBanner: View {
    @ObservedObject var prefs: Preferences

    var body: some View {
        TimelineView(.periodic(from: .now, by: 2)) { _ in
            if prefs.pasteDirectly && !PasteService.isTrusted {
                HStack(spacing: 10) {
                    Text("Accessibility permission is required to paste for you").font(Typography.body)
                    Spacer(minLength: 12)
                    Button("Open System Settings") { PasteService.openAccessibilitySettings() }
                    Circle().fill(Colors.warning).frame(width: 7, height: 7)
                }
                .padding(.horizontal, Space.l)
                .padding(.vertical, 10)
                .background(
                    Colors.warning.opacity(0.1), in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
            }
        }
    }
}
