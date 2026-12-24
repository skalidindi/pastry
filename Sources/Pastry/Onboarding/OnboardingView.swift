import AppKit
import SwiftUI

/// The pages of the setup tour, in order.
enum OnboardingStep: Int, CaseIterable {
    case welcome, access, shortcut, tryIt

    var next: Self? { Self(rawValue: rawValue + 1) }
    var previous: Self? { Self(rawValue: rawValue - 1) }
}

/// The setup tour: what Pastry does, the one permission it can use, the shortcut, and a try-it page.
/// It opens on first launch and from Settings → Advanced → Setup tour.
struct OnboardingView: View {
    static let size = CGSize(width: 720, height: 480)

    @ObservedObject var prefs: Preferences
    let onFinish: () -> Void
    @StateObject private var step: Box<OnboardingStep>
    private let size: CGSize
    private let skipAccess: Bool

    init(
        prefs: Preferences, step: OnboardingStep = .welcome, size: CGSize = Self.size, skipAccess: Bool = false,
        onFinish: @escaping () -> Void
    ) {
        self.prefs = prefs
        self.onFinish = onFinish
        self.size = size
        self.skipAccess = skipAccess
        _step = StateObject(wrappedValue: Box(step))
    }

    var body: some View {
        ZStack {
            Colors.page
            page
                .id(step.value)
                .transition(.opacity)
            VStack {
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
                ForEach(OnboardingStep.allCases.filter { !skipAccess || $0 != .access }, id: \.self) { item in
                    Capsule()
                        .fill(item == step.value ? Colors.accent : Color.primary.opacity(0.12))
                        .frame(width: item == step.value ? 22 : 7, height: 7)
                }
            }
            HStack {
                if let previous = step.value.previous {
                    Button("Back") { step.value = skipAccess && previous == .access ? .welcome : previous }.buttonStyle(
                        PillButtonStyle(prominent: false))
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
            if let next = step.value.next { step.value = skipAccess && next == .access ? .shortcut : next }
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
        VStack(spacing: Space.m) {
            Image(nsImage: NSApp?.applicationIconImage ?? NSImage())
                .resizable().interpolation(.high).frame(width: 80, height: 80)
            Text("Everything you copy, one keystroke away.")
                .font(Typography.display).multilineTextAlignment(.center)
            Text(
                "Pastry remembers your clipboard. Press \(shortcut) in any app to bring it back, then pick what to paste."
            )
            .font(Typography.lead).foregroundStyle(.secondary)
            .multilineTextAlignment(.center).frame(maxWidth: 480)
            MiniStrip().accessibilityHidden(true).allowsHitTesting(false)
        }
        .padding(.horizontal, 32).padding(.bottom, 42)
    }
}

/// Reuse the real cards with synthetic clips so the tour never displays personal history.
private struct MiniStrip: View {
    @StateObject private var store = ClipStore(
        directory: FileManager.default.temporaryDirectory.appendingPathComponent("pastry-tour"), persists: false)
    private let examples: [Clip] = [
        example(.text, "Bonjour, Pastry! 🥐", "com.apple.Notes"),
        example(.color, "#FFB65C", "com.apple.TextEdit"),
        example(.text, "let pastry = \"🥐\"", "com.apple.dt.Xcode"),
    ]

    private static func example(_ kind: ClipKind, _ text: String, _ source: String) -> Clip {
        var clip = Clip(kind: kind)
        clip.text = text
        clip.sourceBundleID = source
        return clip
    }

    var body: some View {
        HStack(spacing: Space.m) {
            ForEach(examples.indices, id: \.self) { index in
                ClipCard(clip: examples[index], store: store, now: Date(), isSelected: index == 0)
                    .scaleEffect(0.5)
                    .frame(width: Metrics.cardWidth / 2, height: Metrics.cardHeight / 2)
            }
        }
        .padding(Space.m)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Radius.panel))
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
                if ContextualSuggestions.available {
                    ContextualSuggestionsRow(prefs: prefs, available: true)
                }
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

extension Notification.Name {
    static let pasteIntoTour = Notification.Name("dev.pastry.Pastry.pasteIntoTour")
}

/// A practice destination for a real paste through the strip.
private struct TryItPage: View {
    let shortcut: String
    @StateObject private var copied = Box(false)
    @StateObject private var answer = Box("")
    @FocusState private var focused: Bool
    private let sample = "Bonjour, Pastry! 🥐"

    var body: some View {
        PageLayout(title: "Try it") {
            VStack(spacing: Space.m) {
                HStack {
                    Text(verbatim: sample).font(Typography.headline)
                    Spacer()
                    Button("Copy") {
                        NSPasteboard.general.clearContents()
                        copied.value = NSPasteboard.general.setString(sample, forType: .string)
                        answer.value = ""
                        focused = true
                    }.buttonStyle(PillButtonStyle(prominent: false))
                    if copied.value { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                }
                TryRow(
                    number: 1, done: answer.value == sample, title: "Press \(shortcut)",
                    detail: "Your clipboard slides in. Arrow keys to choose, Return to paste, Esc to close.",
                    keycap: shortcut)
                HStack {
                    TextField("Paste the sample here", text: $answer.value)
                        .textFieldStyle(.roundedBorder).focused($focused)
                        .onReceive(NotificationCenter.default.publisher(for: .pasteIntoTour)) { _ in
                            guard let text = NSPasteboard.general.string(forType: .string) else { return }
                            answer.value = text
                        }
                    if answer.value == sample {
                        Label("Pasted!", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    }
                }
                TryRow(
                    number: 2, done: false, title: "Keep what matters",
                    detail: "Right-click a card and choose Add to Shelf. Shelf items never expire.")
            }
            .padding(.horizontal, Space.l).padding(.vertical, Space.m).cardSurface()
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
    static let tourID = NSUserInterfaceItemIdentifier("setup-tour")
    private var window: NSWindow?
    private let prefs: Preferences

    init(prefs: Preferences) {
        self.prefs = prefs
    }

    func show(firstLaunch: Bool = false) {
        if window == nil {
            let w = NSWindow(
                contentRect: NSRect(origin: .zero, size: OnboardingView.size),
                styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
            w.identifier = Self.tourID
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.contentView = NSHostingView(
                rootView: OnboardingView(prefs: prefs, skipAccess: firstLaunch && PasteService.isTrusted) { [weak w] in
                    w?.close()
                })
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
