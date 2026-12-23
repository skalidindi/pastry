import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: Pasting

struct PastingPane: View {
    @ObservedObject var prefs: Preferences

    var body: some View {
        SettingsSection {
            SettingsRow(
                "Paste straight into the front app", icon: "arrow.down.doc",
                subtitle: "When off, choosing an item copies it and you press ⌘V yourself."
            ) {
                SettingsToggle(isOn: $prefs.pasteDirectly)
            }
            SettingsRow(
                "Paste as plain text by default", icon: "textformat", subtitle: "Shift-Return does the opposite."
            ) {
                SettingsToggle(isOn: $prefs.plainTextByDefault)
            }
        }
        SettingsSection {
            SettingsRow(
                "Smart actions", icon: "wand.and.stars",
                subtitle: "Suggest actions for dates, addresses, phone numbers and tracking numbers."
            ) {
                SettingsToggle(isOn: $prefs.smartActions)
            }
            SettingsRow(
                "Smart ordering", icon: "arrow.up.arrow.down",
                subtitle:
                    "Clips that suit the app you're in come first: ones you've pasted there before, code in editors and terminals, colors in design apps. The newest clip always stays first."
            ) {
                SettingsToggle(isOn: $prefs.smartOrdering)
            }
        }
        SettingsSection("Permissions") {
            AccessibilityRow()
        }
    }
}

/// Shows whether Pastry may send ⌘V to other apps, and links to the setting.
private struct AccessibilityRow: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 2)) { _ in
            let trusted = PasteService.isTrusted
            SettingsRow(
                "Accessibility", icon: "accessibility",
                subtitle: "Pastry needs this to press ⌘V for you in the app you were using."
            ) {
                if trusted {
                    StatusDot(isOn: true, text: "Allowed")
                } else {
                    HStack(spacing: 10) {
                        StatusDot(isOn: false, text: "Not allowed", inactiveColor: Colors.warning)
                        Button("Open System Settings") { PasteService.openAccessibilitySettings() }
                    }
                }
            }
        }
    }
}
