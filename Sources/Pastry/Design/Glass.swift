import SwiftUI

/// A floating capsule of glass: Liquid Glass on macOS 26 and later, frosted material before that.
/// Snapshots (rendered off screen) always use the material, since glass needs a live window behind it.
private struct GlassCapsule: ViewModifier {
    var interactive: Bool
    @Environment(\.snapshotMode) private var snapshotMode
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *), !snapshotMode {
            content.glassEffect(interactive ? .regular.interactive() : .regular, in: Capsule())
        } else {
            content
                .background(.regularMaterial, in: Capsule())
                .background(Capsule().fill(Palette.cardBackground(scheme).opacity(scheme == .dark ? 0.25 : 0.4)))
                .overlay(
                    Capsule().strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(scheme == .dark ? 0.25 : 0.9), .white.opacity(0.15)],
                            startPoint: .top, endPoint: .bottom),
                        lineWidth: 1)
                )
                .elevation(.glass)
        }
    }
}

extension View {
    func glassCapsule(interactive: Bool = false) -> some View {
        modifier(GlassCapsule(interactive: interactive))
    }
}
