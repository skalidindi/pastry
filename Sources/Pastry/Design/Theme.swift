import AppKit
import SwiftUI

enum Metrics {
    static let cardWidth: CGFloat = 236
    static let cardHeight: CGFloat = 262
    static let headerHeight: CGFloat = 48
    static let corner: CGFloat = 23
    static let cardSpacing: CGFloat = 16
    static let panelHeight: CGFloat = 410
    /// Pixel budget for card images: card width × 2x display × room for the selected-card zoom.
    static let thumbnailPixels = 1000
}

enum Palette {
    static func caramel(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 1, green: 0.74, blue: 0.39) : Color(red: 0.61, green: 0.37, blue: 0.08)
    }
    /// Header colors for apps whose icons have no strong color.
    static let vivid: [NSColor] = [
        NSColor(srgbRed: 0.94, green: 0.55, blue: 0.20, alpha: 1),  // orange
        NSColor(srgbRed: 0.27, green: 0.70, blue: 0.30, alpha: 1),  // green
        NSColor(srgbRed: 0.22, green: 0.48, blue: 0.96, alpha: 1),  // blue
        NSColor(srgbRed: 0.69, green: 0.30, blue: 0.88, alpha: 1),  // purple
        NSColor(srgbRed: 0.95, green: 0.31, blue: 0.42, alpha: 1),  // pink
        NSColor(srgbRed: 0.13, green: 0.66, blue: 0.73, alpha: 1),  // teal
        NSColor(srgbRed: 0.36, green: 0.36, blue: 0.90, alpha: 1),  // indigo
    ]

    /// Pinboard dot colors, in the order new pinboards get them.
    static let pinboard: [Color] = [
        Color(red: 0.96, green: 0.26, blue: 0.30),
        Color(red: 0.97, green: 0.58, blue: 0.16),
        Color(red: 0.20, green: 0.75, blue: 0.35),
        Color(red: 0.10, green: 0.56, blue: 1.00),
        Color(red: 0.66, green: 0.33, blue: 0.95),
        Color(red: 0.98, green: 0.36, blue: 0.62),
        Color(red: 0.98, green: 0.78, blue: 0.10),
        Color(red: 0.20, green: 0.72, blue: 0.80),
    ]

    static func pinboardColor(_ index: Int) -> Color { pinboard[index % pinboard.count] }

    /// The faint warm wash over the whole strip.
    static let stripTint = Color(red: 0.78, green: 0.55, blue: 0.29).opacity(0.075)
    /// The cards peeking out behind a multi-selection.
    static let stackLayer = Color(red: 0.98, green: 0.82, blue: 0.57)
    /// The warmth added to the strip's glass.
    static let glassTint = NSColor(srgbRed: 1.0, green: 0.72, blue: 0.50, alpha: 0.16)

    /// A keycap's face, light on top and darker below.
    static func keycap(_ scheme: ColorScheme) -> [Color] {
        scheme == .dark
            ? [Color(white: 0.35), Color(white: 0.24)]
            : [.white, Color(red: 0.96, green: 0.95, blue: 0.92)]
    }

    static func cardBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(white: 0.16) : .white
    }

    /// The card's body: warm cream like pastry dough in light mode, toasted brown-gray in dark. A little translucent,
    /// so the glass behind the strip shows through at the edges.
    static func cardSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.185, green: 0.16, blue: 0.145).opacity(0.89)
            : Color(red: 1, green: 0.986, blue: 0.956).opacity(0.86)
    }

    /// A non-template colored dot, so menus keep its color.
    @MainActor
    static func dot(_ color: Color) -> NSImage {
        let size = NSSize(width: 12, height: 12)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor(color).setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1)).fill()
            return true
        }
        image.isTemplate = false
        return image
    }
}
