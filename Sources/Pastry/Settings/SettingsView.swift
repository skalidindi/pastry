import AppKit
import SwiftUI

/// The sections in the Settings sidebar.
enum SettingsPane: String, CaseIterable, Identifiable {
    case general, pasting, history, privacy, labs

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .general: "General"
        case .pasting: "Pasting"
        case .history: "History"
        case .privacy: "Privacy"
        case .labs: "Labs"
        }
    }

    var symbol: String {
        switch self {
        case .general: "slider.horizontal.3"
        case .pasting: "doc.on.clipboard"
        case .history: "clock.arrow.circlepath"
        case .privacy: "hand.raised"
        case .labs: "flask"
        }
    }
}

struct SettingsView: View {
    static let size = CGSize(width: 860, height: 620)

    @ObservedObject var prefs: Preferences
    @ObservedObject var controller: AppController
    @ObservedObject var updates: Updater
    @StateObject private var pane: Box<SettingsPane>
    private let size: CGSize

    init(
        prefs: Preferences, controller: AppController, updates: Updater, pane: SettingsPane = .general,
        size: CGSize = Self.size
    ) {
        self.size = size
        self.prefs = prefs
        self.controller = controller
        self.updates = updates
        _pane = StateObject(wrappedValue: Box(pane))
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Rectangle().fill(Colors.border).frame(width: 1)
            VStack(alignment: .leading, spacing: 0) {
                Text(pane.value.title)
                    .font(Typography.heading)
                    .padding(.horizontal, 24)
                    .frame(height: 64, alignment: .bottom)
                    .padding(.bottom, 14)
                Rectangle().fill(Colors.border).frame(height: 1)
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        detail(for: pane.value)
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, Space.xl)
                }
                .id(pane.value)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Colors.page)
        }
        .tint(Colors.accent)
        .ignoresSafeArea()
        .frame(width: size.width, height: size.height)
        .onAppear { if updates.status == .idle { updates.check() } }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(SettingsPane.allCases) { item in
                SidebarRow(pane: item, isSelected: pane.value == item) { pane.value = item }
            }
            Spacer()
            VersionFooter(updates: updates).padding(.horizontal, 10)
        }
        .padding(.horizontal, 10)
        // Clears the window's close, minimize, and zoom buttons.
        .padding(.top, 52)
        .padding(.bottom, Space.l)
        .frame(width: 210)
        .frame(maxHeight: .infinity)
        .background(Colors.sidebar)
    }

    @ViewBuilder
    private func detail(for pane: SettingsPane) -> some View {
        panes(pane).font(Typography.body)  // buttons and menus inherit it
    }

    @ViewBuilder
    private func panes(_ pane: SettingsPane) -> some View {
        switch pane {
        case .general: GeneralPane(prefs: prefs, controller: controller)
        case .pasting: PastingPane(prefs: prefs)
        case .history: HistoryPane(prefs: prefs, controller: controller)
        case .privacy: PrivacyPane(prefs: prefs)
        case .labs: LabsPane(prefs: prefs)
        }
    }
}

/// One section in the sidebar. The selected one has a tinted icon and a soft highlight.
private struct SidebarRow: View {
    let pane: SettingsPane
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: pane.symbol)
                    .font(Typography.iconRow)
                    .foregroundStyle(isSelected ? AnyShapeStyle(Colors.accent) : AnyShapeStyle(.secondary))
                    .frame(width: 20)
                Text(pane.title)
                    .font(isSelected ? Typography.bodyStrong : Typography.body)
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                    .fill(isSelected ? Colors.selection : .clear)
            )
            .hoverFill(RoundedRectangle(cornerRadius: Radius.small, style: .continuous), enabled: !isSelected)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The refresh arrow. Turns while `isSpinning` and rests at zero otherwise, so it never spins backwards.
private struct SpinningRefresh: View {
    let isSpinning: Bool

    var body: some View {
        TimelineView(.animation(paused: !isSpinning)) { context in
            Image(systemName: "arrow.clockwise")
                .font(Typography.label)
                .rotationEffect(
                    .degrees(
                        isSpinning
                            ? (context.date.timeIntervalSinceReferenceDate * 360).truncatingRemainder(dividingBy: 360)
                            : 0))
        }
    }
}

/// Update status, then the version with a button to check again.
private struct VersionFooter: View {
    @ObservedObject var updates: Updater

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            status
            HStack {
                Text(updates.version.display)
                Spacer()
                Button {
                    updates.check()
                } label: {
                    SpinningRefresh(isSpinning: updates.status == .checking)
                }
                .buttonStyle(.plain)
                .disabled(updates.status == .checking || !updates.isAvailable)
                .help("Check for updates")
                .accessibilityLabel("Check for updates")
            }
        }
        .font(Typography.subtitle)
        .foregroundStyle(.secondary)
    }

    @ViewBuilder private var status: some View {
        switch updates.status {
        case .idle: Text("Not checked yet")
        case .checking: Text("Checking for updates…")
        case .upToDate: Text("Pastry is up to date")
        case .available(let version): Text("\(version) is available")
        case .failed(let message): Text(message).lineLimit(2)
        }
    }
}

@MainActor
final class SettingsWindowController {
    private var window: NSWindow?
    private let controller: AppController
    private var updates: Updater { controller.updater }

    init(controller: AppController) {
        self.controller = controller
    }

    func show() {
        if window == nil {
            let w = NSWindow(
                contentRect: NSRect(origin: .zero, size: SettingsView.size),
                styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered,
                defer: false)
            w.title = String(localized: "Pastry Settings")
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(
                rootView: SettingsView(prefs: .shared, controller: controller, updates: updates))
            w.center()
            window = w
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}
