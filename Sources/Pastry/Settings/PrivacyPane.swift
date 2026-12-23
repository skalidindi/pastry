import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: Privacy

struct PrivacyPane: View {
    @ObservedObject var prefs: Preferences

    var body: some View {
        SettingsSection("Secret Protection") {
            SettingsRow(
                "Skip recognized secrets", icon: "lock.shield",
                subtitle: "Keep recognized API keys, tokens, and private keys out of history, even in longer snippets."
            ) {
                SettingsToggle(isOn: $prefs.skipSecrets)
            }
            SettingsRow(
                "Skip likely passwords", icon: "key",
                subtitle: "Skip single words that mix letters, numbers, and symbols. This can also skip some IDs."
            ) {
                SettingsToggle(isOn: $prefs.skipLikelyPasswords)
            }
            SettingsRow(
                "Clear detected secrets after 30 seconds", icon: "timer",
                subtitle: "Clear recognized secrets from the clipboard only if you haven’t copied anything else."
            ) {
                SettingsToggle(isOn: $prefs.clearSecrets)
            }
            .disabled(!prefs.skipSecrets)
        }
        SettingsSection {
            SettingsRow(
                "Remember the web page a copy came from", icon: "safari",
                subtitle: "Copies from Safari, Chrome, Arc, or Edge show the site and can open the page again."
            ) {
                SettingsToggle(isOn: $prefs.saveSourcePages)
            }
        }
        SettingsSection {
            SettingsRow(
                "Hide the strip from screen sharing", icon: "eye.slash",
                subtitle: "Keeps your clipboard out of screen shares and recordings. It also hides it from screenshots."
            ) {
                SettingsToggle(isOn: $prefs.hideFromScreenSharing)
            }
        }
        SettingsSection(
            "Never save",
            footer: "Pastry also skips anything a password manager marks as concealed."
        ) {
            AppRows(bundleIDs: $prefs.ignoredBundleIDs, removeHelp: "Stop ignoring")
            AddAppRow(bundleIDs: $prefs.ignoredBundleIDs, prompt: "Never Save")
        }
        SettingsSection(
            "Never save these pasteboard types",
            footer:
                "Apps mark copies with types. Add one to skip every copy that carries it, like `com.apple.is-remote-clipboard` for copies from your iPhone."
        ) {
            TypeRows(types: $prefs.ignoredPasteboardTypes)
            AddTypeRow(types: $prefs.ignoredPasteboardTypes)
        }
        SettingsSection(
            "Forget quickly",
            footer:
                "Copies from these apps show up for a short time, then are removed. Put a card on a shelf to keep it."
        ) {
            SettingsRow("Forget after", icon: "timer") {
                ChoiceMenu(selection: $prefs.expireAfter, options: ExpireAfter.allCases) { $0.label }
            }
            AppRows(bundleIDs: $prefs.expiringBundleIDs, removeHelp: "Keep copies as usual")
            AddAppRow(bundleIDs: $prefs.expiringBundleIDs, prompt: "Forget Quickly")
        }
    }
}

/// One row per app, with its icon and a remove button.
private struct AppRows: View {
    @Binding var bundleIDs: [String]
    let removeHelp: String

    var body: some View {
        ForEach(bundleIDs, id: \.self) { bundleID in
            let installed = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil
            SettingsRow(
                verbatim: AppAppearance.name(for: bundleID, fallback: Preferences.knownAppNames[bundleID]), icon: "app",
                subtitle: installed ? nil : "Not installed", iconImage: AppAppearance.icon(for: bundleID)
            ) {
                Button {
                    bundleIDs.removeAll { $0 == bundleID }
                } label: {
                    Image(systemName: "minus.circle").font(Typography.iconRow).foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(removeHelp)
                .accessibilityLabel(removeHelp)
            }
        }
    }
}

/// One row per pasteboard type, with a remove button.
private struct TypeRows: View {
    @Binding var types: [String]

    var body: some View {
        ForEach(types, id: \.self) { type in
            SettingsRow(verbatim: type, icon: "tag") {
                Button {
                    types.removeAll { $0 == type }
                } label: {
                    Image(systemName: "minus.circle").font(Typography.iconRow).foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Stop ignoring")
                .accessibilityLabel("Stop ignoring \(type)")
            }
        }
    }
}

/// A field for a new pasteboard type.
private struct AddTypeRow: View {
    @Binding var types: [String]
    @StateObject private var draft = Box("")

    var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: "plus").font(Typography.icon).frame(width: 20)
                .foregroundStyle(Colors.accent)
            TextField("com.example.type", text: $draft.value)
                .textFieldStyle(.plain)
                .font(Typography.mono)
                .onSubmit(add)
            Button("Add", action: add).disabled(clean.isEmpty)
        }
        .padding(.horizontal, Space.l)
        .frame(height: 44)
    }

    private var clean: String { draft.value.trimmingCharacters(in: .whitespaces) }

    private func add() {
        guard !clean.isEmpty, !types.contains(clean) else { return }
        types.append(clean)
        draft.value = ""
    }
}

/// "Add App…", which opens /Applications.
private struct AddAppRow: View {
    @Binding var bundleIDs: [String]
    let prompt: String

    var body: some View {
        Button(action: addApps) {
            HStack(spacing: Space.m) {
                Image(systemName: "plus").font(Typography.icon).frame(width: 20)
                Text("Add App…").font(Typography.body)
                Spacer()
            }
            .foregroundStyle(Colors.accent)
            .padding(.horizontal, Space.l)
            .frame(height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func addApps() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = true
        panel.prompt = prompt
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            guard let id = Bundle(url: url)?.bundleIdentifier, !bundleIDs.contains(id) else { continue }
            bundleIDs.append(id)
        }
    }
}
