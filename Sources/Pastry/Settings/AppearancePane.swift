import SwiftUI

struct AppearancePane: View {
    @ObservedObject var prefs: Preferences
    var body: some View {
        SettingsSection("Strip") {
            SettingsRow("Position", icon: "rectangle.bottomhalf.inset.filled") {
                ChoiceMenu(selection: $prefs.stripPosition, options: StripPosition.allCases) { $0.title }
            }
            SettingsRow(
                "Compact cards", icon: "rectangle.compress.vertical",
                subtitle: "Smaller cards, so the strip covers less of the screen."
            ) {
                SettingsToggle(isOn: $prefs.compactStrip)
            }
        }
        SettingsSection("Feel") {
            SettingsRow(
                "Animations", icon: "sparkles",
                subtitle: "Cards ease in and out, and the strip slides. Follows macOS Reduce Motion."
            ) {
                SettingsToggle(isOn: $prefs.animations)
            }
        }
    }
}
