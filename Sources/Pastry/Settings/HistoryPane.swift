import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: History

/// Where history and images are saved.
private struct StorageSection: View {
    @ObservedObject var prefs: Preferences

    var body: some View {
        SettingsSection(
            "Storage",
            footer:
                "Pastry has no cloud or paid storage of its own. To sync, point this at a folder in iCloud Drive or any service you already use. Moving merges with any history already in that folder, and the old files stay. Use a folder on one Mac at a time."
        ) {
            SettingsRow(
                "Location", icon: "folder",
                code: (prefs.storageDirectory.path as NSString).abbreviatingWithTildeInPath
            ) {
                HStack(spacing: Space.s) {
                    if !prefs.storagePath.isEmpty {
                        Button {
                            prefs.storagePath = ""
                        } label: {
                            Image(systemName: "arrow.counterclockwise").font(Typography.iconSmall)
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                        .help("Use the default folder")
                        .accessibilityLabel("Use the default folder")
                    }
                    Button("Choose…") { choose() }
                    Button("Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([prefs.storageDirectory])
                    }
                }
            }
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        panel.directoryURL = prefs.storageDirectory.deletingLastPathComponent()
        NSApp.activate()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let isDefault = url.standardizedFileURL.path == ClipStore.defaultDirectory.standardizedFileURL.path
        prefs.storagePath = isDefault ? "" : url.path
    }
}

struct HistoryPane: View {
    @ObservedObject var prefs: Preferences
    @ObservedObject var controller: AppController

    var body: some View {
        SettingsSection {
            SettingsRow(
                "Keep items for", icon: "calendar",
                subtitle: "Items on a shelf and cards with a keyword are never removed."
            ) {
                ChoiceMenu(selection: $prefs.retention, options: Retention.allCases) { $0.label }
            }
            SettingsRow(
                "Keep pictures for", icon: "photo",
                subtitle: "Pictures take the most space. They can go sooner than everything else."
            ) {
                ChoiceMenu(selection: $prefs.keepImagesFor, options: Retention.allCases) {
                    $0 == .forever ? String(localized: "Same as above") : $0.label
                }
            }
            SettingsRow("Keep at most", icon: "number") {
                ChoiceMenu(selection: $prefs.maxItems, options: Preferences.itemLimits) { "\($0.formatted()) items" }
            }
        }
        StorageSection(prefs: prefs)
        SettingsSection("Move to another Mac") {
            SettingsRow(
                "Export history", icon: "square.and.arrow.up",
                subtitle: "One file with your history, shelves, and images. Copies waiting to be forgotten stay out."
            ) {
                Button("Export…") { controller.exportHistory() }
            }
            SettingsRow(
                "Import history", icon: "square.and.arrow.down", subtitle: "Adds to what's here; nothing is replaced."
            ) {
                Button("Import…") { controller.importHistory() }
            }
        }
        SettingsSection {
            SettingsRow("Clear history", icon: "trash", subtitle: "Items on a shelf and cards with a keyword stay.") {
                Button("Clear History…", role: .destructive) { controller.clearHistory() }
            }
        }
    }
}
