import SwiftUI

@main
struct PastryApp: App {
    @NSApplicationDelegateAdaptor(AppController.self) private var controller

    var body: some Scene {
        MenuBarExtra {
            MenuContent(controller: controller)
        } label: {
            MenuBarLabel(controller: controller)
        }
    }
}

/// The menu bar glyph, faded while capture is paused.
private struct MenuBarLabel: View {
    @ObservedObject var controller: AppController

    var body: some View {
        Image(nsImage: MenuBarIcon.image(paused: controller.isPaused))
    }
}

private struct MenuContent: View {
    @ObservedObject var controller: AppController

    var body: some View {
        Button("Open Pastry") { controller.togglePanel() }
            .keyboardShortcut("v", modifiers: [.command, .shift])
        if let stack = controller.pasteStack {
            PasteStackMenuItem(stack: stack)
        }
        Toggle("Pause Capture", isOn: $controller.isPaused)
        Toggle("Skip Next Copy", isOn: $controller.skipsNextCopy)
        Divider()
        Button("Settings…") { controller.openSettings() }
            .keyboardShortcut(",")
        Button("Clear History…") { controller.clearHistory() }
        Button("Check for Updates…") { controller.updater.check() }
            .disabled(!controller.updater.isAvailable)
        Divider()
        Button("Quit Pastry") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}

private struct PasteStackMenuItem: View {
    @ObservedObject var stack: PasteStackController

    var body: some View {
        Button(stack.isActive ? "Stop Paste Stack" : "Start Paste Stack") { stack.toggle() }
    }
}
