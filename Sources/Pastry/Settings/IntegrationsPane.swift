import SwiftUI

/// Lets AI tools search history, with ready-to-copy setup commands.
struct IntegrationsPane: View {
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
