import AppKit
import SwiftUI

/// The pages of the setup tour, in order.
enum OnboardingStep: Int, CaseIterable {
    case welcome, access, shortcut, tryIt

    var next: Self? { Self(rawValue: rawValue + 1) }
    var previous: Self? { Self(rawValue: rawValue - 1) }
}

/// The setup tour: what Pastry does, the one permission it can use, the shortcut, and a try-it page.
/// It opens on first launch and from Settings → General → Setup tour.
struct OnboardingView: View {
    static let size = CGSize(width: 720, height: 520)

    @ObservedObject var prefs: Preferences
    let onFinish: () -> Void
    @StateObject private var step: Box<OnboardingStep>
    private let size: CGSize

    init(
        prefs: Preferences, step: OnboardingStep = .welcome, size: CGSize = Self.size,
        onFinish: @escaping () -> Void
    ) {
        self.prefs = prefs
        self.onFinish = onFinish
        self.size = size
        _step = StateObject(wrappedValue: Box(step))
    }

    var body: some View {
        ZStack {
            Colors.page
            page
                .id(step.value)
                .transition(.opacity)
            VStack {
                HStack {
                    Spacer()
                    Button(action: onFinish) {
                        Image(systemName: "xmark").font(Typography.icon)
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Close the tour")
                    .accessibilityLabel("Close the tour")
                }
                .padding(.top, 14)
                .padding(.trailing, 14)
                Spacer()
                footer
            }
        }
        .ignoresSafeArea()
        .frame(width: size.width, height: size.height)
        .animation(.easeOut(duration: 0.18), value: step.value)
    }

    @ViewBuilder private var page: some View {
        switch step.value {
        case .welcome: WelcomePage(shortcut: prefs.openShortcut.display)
        case .access: AccessPage()
        case .shortcut: ShortcutPage(prefs: prefs)
        case .tryIt: TryItPage(shortcut: prefs.openShortcut.display)
        }
    }

    private var footer: some View {
        ZStack {
            HStack(spacing: Space.s) {
                ForEach(OnboardingStep.allCases, id: \.self) { item in
                    Capsule()
                        .fill(item == step.value ? Colors.accent : Color.primary.opacity(0.12))
                        .frame(width: item == step.value ? 22 : 7, height: 7)
                }
            }
            HStack {
                if let previous = step.value.previous {
                    Button("Back") { step.value = previous }.buttonStyle(PillButtonStyle(prominent: false))
                }
                Spacer()
                primaryButton
            }
        }
        .padding(.horizontal, 40)
        .padding(.bottom, 34)
    }

    @ViewBuilder private var primaryButton: some View {
        switch step.value {
        case .welcome: advance("Get started")
        case .access:
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                let trusted = PasteService.isTrusted
                advance(trusted ? "Continue" : "Skip for now", prominent: trusted)
            }
        case .shortcut: advance("Continue")
        case .tryIt:
            Button(action: onFinish) { Text("Done") }.buttonStyle(PillButtonStyle(prominent: true))
        }
    }

    private func advance(_ title: String, prominent: Bool = true) -> some View {
        Button {
            if let next = step.value.next { step.value = next }
        } label: {
            HStack(spacing: Space.s) {
                Text(title)
                Image(systemName: "arrow.right").font(Typography.icon)
            }
        }
        .buttonStyle(PillButtonStyle(prominent: prominent))
    }
}

// MARK: Pages

private struct PageLayout<Content: View>: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 14) {
            Text(title).font(Typography.display).multilineTextAlignment(.center)
            if let subtitle {
                Text(subtitle)
                    .font(Typography.lead)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 460)
            }
            content
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 30)
    }
}

private struct WelcomePage: View {
    let shortcut: String

    var body: some View {
        PageLayout(
            title: "Everything you copy, one keystroke away.",
            subtitle:
                "Pastry remembers your clipboard. Press \(shortcut) in any app to bring it back, then pick what to paste."
        ) {
            Image(nsImage: NSApp?.applicationIconImage ?? NSImage())
                .resizable()
                .interpolation(.high)
                .frame(width: 96, height: 96)
                .padding(18)
                .padding(.bottom, 10)
        }
        .padding(.top, 40)
    }
}

/// The Accessibility card. Pastry works without it: you press ⌘V yourself.
private struct AccessPage: View {
    var body: some View {
        PageLayout(title: "Let Pastry paste for you") {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                let trusted = PasteService.isTrusted
                VStack(spacing: Space.m) {
                    HStack(spacing: 14) {
                        Image(systemName: trusted ? "lock.open" : "lock").font(Typography.iconLarge).frame(width: 28)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Accessibility").font(Typography.title)
                            Text("Needed to press ⌘V for you in the app you were using.")
                                .font(Typography.body).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 12)
                        if trusted {
                            StatusDot(isOn: true, text: "Allowed")
                        } else {
                            Button("Allow") { PasteService.requestTrust() }
                                .buttonStyle(PillButtonStyle(prominent: true))
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, Space.l)
                    .cardSurface()
                    Text(
                        trusted
                            ? "All set. Pastry can paste straight into the front app."
                            : "Click Allow, then switch Pastry on in System Settings. This page notices right away. You can skip this: Pastry then copies the item and you press ⌘V."
                    )
                    .font(Typography.subtitle)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: 520)
            .padding(.top, Space.m)
        }
    }
}

private struct ShortcutPage: View {
    @ObservedObject var prefs: Preferences
    @StateObject private var refresh = Box(0)

    var body: some View {
        PageLayout(title: "Make it yours") {
            SettingsSection {
                SettingsRow("Open Pastry", icon: "keyboard", subtitle: "Click the keys to record a new shortcut.") {
                    ShortcutRecorder(combo: $prefs.openShortcut)
                }
                SettingsRow("Launch at login", icon: "power", subtitle: loginSubtitle) {
                    SettingsToggle(isOn: launchAtLogin).disabled(!LaunchAtLogin.isAvailable)
                }
                .id(refresh.value)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 520)
            .padding(.top, Space.m)
        }
    }

    private var loginSubtitle: LocalizedStringKey {
        LaunchAtLogin.isAvailable
            ? "Start Pastry when you log in, so it never misses a copy."
            : "Available when you run Pastry.app."
    }

    private var launchAtLogin: Binding<Bool> {
        Binding(
            get: { LaunchAtLogin.isEnabled || LaunchAtLogin.needsApproval },
            set: { on in
                try? LaunchAtLogin.set(on)
                refresh.value += 1
            }
        )
    }
}

/// Waits for a copy, which Pastry records, then points at the shortcut.
private struct TryItPage: View {
    let shortcut: String
    @StateObject private var baseline = Box(NSPasteboard.general.changeCount)

    var body: some View {
        PageLayout(title: "Try it") {
            TimelineView(.periodic(from: .now, by: 0.4)) { _ in
                let copied = NSPasteboard.general.changeCount != baseline.value
                VStack(spacing: 0) {
                    TryRow(number: 1, done: copied, title: "Copy anything", detail: "Select some text and press ⌘C.")
                    Rectangle().fill(Colors.border).frame(height: 1)
                    TryRow(
                        number: 2, done: false, title: "Press \(shortcut)",
                        detail: "Your clipboard slides in. Arrow keys to choose, Return to paste, Esc to close.",
                        keycap: shortcut)
                    Rectangle().fill(Colors.border).frame(height: 1)
                    TryRow(
                        number: 3, done: false, title: "Keep what matters",
                        detail: "Right-click a card and choose Add to Shelf. Shelf items never expire.")
                }
                .cardSurface()
            }
            .frame(maxWidth: 520)
            .padding(.top, Space.m)
        }
    }
}

private struct TryRow: View {
    let number: Int
    let done: Bool
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var keycap: String?

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(done ? Color.green : Color.primary.opacity(0.08)).frame(width: 26, height: 26)
                if done {
                    Image(systemName: "checkmark").font(Typography.icon).foregroundStyle(.white)
                } else {
                    Text("\(number)").font(Typography.labelStrong).foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Typography.title)
                Text(detail).font(Typography.body).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            if let keycap { Keycap(text: keycap) }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }
}

// MARK: Window

/// Owns the tour window. Closing it, any way, counts as finishing, so it doesn't reopen on the next launch.
@MainActor
final class OnboardingWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private let prefs: Preferences

    init(prefs: Preferences) {
        self.prefs = prefs
    }

    func show() {
        if window == nil {
            let w = NSWindow(
                contentRect: NSRect(origin: .zero, size: OnboardingView.size),
                styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.contentView = NSHostingView(
                rootView: OnboardingView(prefs: prefs) { [weak w] in w?.close() })
            w.center()
            window = w
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_: Notification) {
        prefs.hasCompletedOnboarding = true
        // A fresh view next time, so the tour starts on the first page.
        window?.contentView = nil
        window = nil
    }
}
