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
        SettingsSection(
            "Always plain text",
            footer:
                "Return pastes plain text into these apps, like terminals and code editors. Shift-Return keeps the formatting."
        ) {
            AppRows(bundleIDs: $prefs.plainTextBundleIDs, removeHelp: String(localized: "Use the default"))
            AddAppRow(bundleIDs: $prefs.plainTextBundleIDs, prompt: String(localized: "Always Plain Text"))
        }
        SettingsSection(
            "Always keep formatting",
            footer:
                "Return keeps formatting in these apps, like Mail and word processors. Shift-Return pastes plain text."
        ) {
            AppRows(bundleIDs: $prefs.formattedBundleIDs, removeHelp: String(localized: "Use the default"))
            AddAppRow(bundleIDs: $prefs.formattedBundleIDs, prompt: String(localized: "Always Keep Formatting"))
        }
        SettingsSection {
            SettingsRow(
                "Smart actions", icon: "wand.and.stars",
                subtitle: "Suggest actions for dates, addresses, phone numbers and tracking numbers."
            ) {
                SettingsToggle(isOn: $prefs.smartActions)
            }
        }
        SettingsSection("Suggested") {
            ContextualSuggestionsRow(prefs: prefs, available: ContextualSuggestions.available)
            SettingsRow(
                "Semantic search", icon: "magnifyingglass",
                subtitle: "Show related clips after exact matches using language models on this Mac."
            ) {
                SettingsToggle(isOn: $prefs.semanticSearch)
            }
        }
        SettingsSection("Permissions") {
            AccessibilityRow()
        }
    }
}

struct ContextualSuggestionsRow: View {
    @ObservedObject var prefs: Preferences
    let available: Bool

    var body: some View {
        SettingsRow(
            "Contextual suggestions", icon: "sparkles",
            subtitle: available
                ? "When you open Suggested, use Apple Intelligence and nearby text from the active field on this Mac. Requires Accessibility access."
                : "Apple Intelligence is unavailable. Suggested still uses recent clips and pastes in this app."
        ) {
            SettingsToggle(
                isOn: Binding(get: { prefs.contextualSuggestions }, set: { prefs.chooseContextualSuggestions($0) })
            )
            .disabled(!available && !prefs.contextualSuggestions)
            .accessibilityLabel("Contextual suggestions")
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
