import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct AdvancedPane: View {
    @ObservedObject var prefs: Preferences
    @ObservedObject var controller: AppController
    var body: some View {
        ConfigSection(
            sync: controller.configSync, runTour: { controller.showOnboarding() }, report: controller.diagnosticsReport)
        LabsPane(prefs: prefs)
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
