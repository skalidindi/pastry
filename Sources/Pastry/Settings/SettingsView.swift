import AppKit
import SwiftUI

/// The sections in the Settings sidebar.
enum SettingsPane: String, CaseIterable, Identifiable {
    case general, appearance, pasting, history, privacy, integrations, advanced

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .general: "General"
        case .pasting: "Pasting"
        case .history: "History"
        case .privacy: "Privacy"
        case .appearance: "Appearance"
        case .integrations: "Integrations"
        case .advanced: "Advanced"
        }
    }

    var symbol: String {
        switch self {
        case .general: "slider.horizontal.3"
        case .pasting: "doc.on.clipboard"
        case .history: "clock.arrow.circlepath"
        case .privacy: "hand.raised"
        case .appearance: "paintpalette"
        case .integrations: "puzzlepiece.extension"
        case .advanced: "gearshape.2"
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
        .ignoresSafeArea()
        .frame(width: size.width, height: size.height)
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
        case .appearance: AppearancePane(prefs: prefs)
        case .integrations: IntegrationsPane(prefs: prefs)
        case .advanced: AdvancedPane(prefs: prefs, controller: controller)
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

/// Keep detailed failures out of the narrow sidebar.
private struct VersionFooter: View {
    @StateObject private var details = Box(false)
    @ObservedObject var updates: Updater

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack {
                if case .failed(let message) = updates.status {
                    Button {
                        details.value.toggle()
                    } label: {
                        Image(systemName: "exclamationmark.circle").foregroundStyle(Colors.warning)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(message))
                    .popover(isPresented: $details.value) {
                        VStack(alignment: .leading, spacing: Space.m) {
                            Text(message).fixedSize(horizontal: false, vertical: true)
                            Button("Check for updates") {
                                details.value = false
                                updates.check()
                            }
                        }.padding().frame(width: 300)
                    }
                } else {
                    status
                }
            }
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
        case .checking: Text("Checking for updates…")
        case .upToDate: Text("Pastry is up to date")
        case .available(let version): Text("\(version) is available")
        case .failed, .idle: EmptyView()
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
