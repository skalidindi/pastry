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
        }
        SettingsSection("Feel") {
            SettingsRow(
                "Animations", icon: "sparkles",
                subtitle: "Cards ease in and out, and the strip slides. Follows macOS Reduce Motion."
            ) {
                SettingsToggle(isOn: $prefs.animations)
            }
            SettingsRow(
                "Sound effects", icon: "speaker.wave.2", subtitle: "A soft tick when you copy and a pop when you paste."
            ) {
                SettingsToggle(isOn: $prefs.soundEffects)
            }
        }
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
        AgentSection(prefs: prefs)
        ConfigSection(
            sync: controller.configSync, runTour: { controller.showOnboarding() }, report: controller.diagnosticsReport)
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

/// Where config.toml lives, and what's wrong with it, if anything.
private struct ConfigSection: View {
    let sync: ConfigSync?
    let runTour: () -> Void
    let report: () -> String

    var body: some View {
        if let sync {
            ConfigRows(sync: sync, runTour: runTour, report: report)
        } else {
            SettingsSection("Configuration") {
                ConfigFileRow(url: ConfigSync.defaultURL, problem: nil)
                TourRow(run: runTour)
                DiagnosticsRow(report: report)
            }
        }
    }
}

private struct ConfigRows: View {
    @ObservedObject var sync: ConfigSync
    let runTour: () -> Void
    let report: () -> String

    var body: some View {
        SettingsSection("Configuration") {
            ConfigFileRow(url: sync.url, problem: sync.problem)
            TourRow(run: runTour)
            DiagnosticsRow(report: report)
        }
    }
}

private struct TourRow: View {
    let run: () -> Void

    var body: some View {
        SettingsRow("Setup tour", icon: "sparkles", subtitle: "Permissions, shortcut, and a quick try.") {
            Button("Run", action: run)
        }
    }
}

/// Copies a bug-report summary: versions, counts, and recent log lines, never what you copied.
private struct DiagnosticsRow: View {
    let report: () -> String
    @StateObject private var copied = Flash()

    var body: some View {
        SettingsRow(
            "Copy diagnostics", icon: "stethoscope",
            subtitle: "Versions, counts, and recent log lines for a bug report. Nothing you copied is included."
        ) {
            Button(copied.isOn ? "Copied" : "Copy") {
                Pasteboard.copy(report())
                copied.trigger(for: 1.5)
            }
        }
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

private struct ConfigFileRow: View {
    let url: URL
    let problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsRow(
                "config.toml", icon: "doc.text",
                code: (url.path as NSString).abbreviatingWithTildeInPath
            ) {
                HStack(spacing: Space.s) {
                    Button("Open") { NSWorkspace.shared.open(url) }
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                }
            }
            if let problem {
                Label {
                    Text(problem).font(Typography.subtitle).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                }
                .foregroundStyle(.orange)
                .padding(.leading, 48)
                .padding(.trailing, Space.l)
                .padding(.bottom, Space.m)
            }
        }
    }
}

/// Lets AI tools search history, with ready-to-copy setup commands.
private struct AgentSection: View {
    @ObservedObject var prefs: Preferences

    static let command = "/Applications/Pastry.app/Contents/Helpers/pastry"

    var body: some View {
        SettingsSection(title: "Search with an AI agent", footer: nil) {
            StatusDot(isOn: prefs.allowHistoryAccess, text: prefs.allowHistoryAccess ? "Ready" : "Off")
        } content: {
            SettingsRow(
                "Allow AI tools to read history", icon: "sparkles",
                subtitle: "Read-only. Copies waiting to be forgotten are never shared."
            ) {
                SettingsToggle(isOn: $prefs.allowHistoryAccess)
            }
            CommandRow(
                title: "Add to Claude Code", icon: "terminal",
                command: "claude mcp add pastry -- \(Self.command) mcp")
            CommandRow(
                title: "Add to Claude Desktop or Cursor", icon: "curlybraces",
                command: #"{ "mcpServers": { "pastry": { "command": "\#(Self.command)", "args": ["mcp"] } } }"#,
                shown: "mcpServers → pastry → \(Self.command) mcp")
            CommandRow(
                title: "Find what I copied today", icon: "magnifyingglass", command: "pastry search --since today")
        }
    }
}

private struct CommandRow: View {
    let title: LocalizedStringKey
    let icon: String
    let command: String
    var shown: String?

    var body: some View {
        SettingsRow(title, icon: icon, code: shown ?? command) {
            CopyButton(text: command)
        }
    }
}
