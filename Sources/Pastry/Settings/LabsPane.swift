import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: Labs

/// Experimental features, off by default, to try before they ship for everyone.
struct LabsPane: View {
    @ObservedObject var prefs: Preferences

    var body: some View {
        SettingsSection("Labs", footer: "Labs features are experiments. They may change or go away.") {
            SettingsRow(
                "Skip things that look like passwords", icon: "key",
                subtitle:
                    "Catches passwords and API keys that browser extensions copy without marking them: one word of 10–64 characters mixing letters, numbers, and symbols. It may skip some IDs too."
            ) {
                SettingsToggle(isOn: $prefs.skipLikelyPasswords)
            }
            SettingsRow(
                "Clean links", icon: "link",
                subtitle: "Saves links without tracking parameters like `utm_source` and `fbclid`."
            ) {
                SettingsToggle(isOn: $prefs.cleanLinks)
            }
            SettingsRow(
                "Shrink saved images", icon: "photo.on.rectangle",
                subtitle:
                    "Saves images as HEIC, usually several times smaller than PNG, and converts the ones already saved. Your original files are never touched. Slightly lossy."
            ) {
                SettingsToggle(isOn: $prefs.optimizeImages)
            }
        }
    }
}
