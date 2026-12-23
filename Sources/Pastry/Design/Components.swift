import SwiftUI

// Shared building blocks. Reach for these before writing another background, border, or button style.

extension View {
    /// A grouped card: the settings card color, a hairline border, and rounded corners.
    func cardSurface(radius: CGFloat = Radius.card) -> some View {
        background(Colors.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Colors.border))
    }

    /// A quiet filled field, for text inputs and editors.
    func fieldSurface() -> some View {
        background(
            RoundedRectangle(cornerRadius: Radius.control, style: .continuous).fill(Color.primary.opacity(0.05)))
    }
}

/// Lights up on hover and darkens while pressed. Put it on anything clickable that has no fill of its own.
private struct HoverFill<S: InsettableShape>: ViewModifier {
    let shape: S
    var pressed = false
    var enabled = true
    @StateObject private var hovering = Box(false)

    func body(content: Content) -> some View {
        content
            .background(shape.fill(fill))
            .onHover { hovering.value = $0 }
            .animation(Motion.ease(0.12), value: hovering.value)
    }

    private var fill: Color {
        guard enabled else { return .clear }
        return pressed ? Colors.pressed : (hovering.value ? Colors.hover : .clear)
    }
}

extension View {
    /// Hover and press feedback in the shape of the control. Pass `enabled: false` for an item that already shows
    /// it is selected.
    func hoverFill<S: InsettableShape>(_ shape: S, pressed: Bool = false, enabled: Bool = true)
        -> some View
    {
        modifier(HoverFill(shape: shape, pressed: pressed, enabled: enabled))
    }
}

/// A borderless capsule button with hover and press feedback. Give it a label that already has its own padding.
struct ChipButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.hoverFill(Capsule(), pressed: configuration.isPressed)
    }
}

/// A prominent or plain rounded button, as used in the tour.
struct PillButtonStyle: ButtonStyle {
    let prominent: Bool
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.headline)
            .foregroundStyle(prominent ? (scheme == .dark ? Color.black : Color.white) : Color.primary)
            .padding(.horizontal, Space.l)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                    .fill(
                        prominent
                            ? (scheme == .dark ? Palette.caramel(scheme) : Color(red: 0.596, green: 0.314, blue: 0.051))
                            : Colors.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                    .strokeBorder(prominent ? Color.clear : Color.primary.opacity(0.15))
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(Rectangle())
    }
}

/// A floating dialog over a dimmed backdrop. Clicking the backdrop calls `onDismiss`.
struct Dialog<Content: View>: View {
    var spacing: CGFloat = 14
    var alignment: HorizontalAlignment = .center
    var width: CGFloat?
    let onDismiss: () -> Void
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Color.black.opacity(0.15)
                .onTapGesture(perform: onDismiss)
            VStack(alignment: alignment, spacing: spacing) { content }
                .padding(Space.xl)
                .frame(width: width)
                .background(
                    RoundedRectangle(cornerRadius: Radius.panel, style: .continuous)
                        .fill(Palette.cardBackground(scheme))
                        .elevation(.dialog)
                )
        }
    }
}

/// Shows a "done" state briefly, such as the check after copying.
@MainActor
final class Flash: ObservableObject {
    @Published private(set) var isOn = false
    private var task: Task<Void, Never>?

    func trigger(for seconds: Double = 1.2) {
        isOn = true
        task?.cancel()
        task = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { self?.isOn = false }
        }
    }
}
