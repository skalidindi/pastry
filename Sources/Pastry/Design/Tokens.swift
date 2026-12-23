import AppKit
import SwiftUI

/// Gaps and padding. Odd one-off values stay as numbers; anything that repeats belongs here.
enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 20
}

/// Corner radii. Use these instead of raw numbers so shapes stay consistent.
enum Radius {
    static let small: CGFloat = 8  // keycaps, sidebar selection, compact controls
    static let control: CGFloat = 10  // buttons, text fields, banners
    static let card: CGFloat = 12  // grouped settings cards, link previews
    static let panel: CGFloat = 18  // floating panels and dialogs
}

/// Every text style in the app. Pick the role that matches what the text *is*, not the size you want.
///
///     Text(title).font(Typography.title)
///
/// Secondary text uses the same style with `.foregroundStyle(.secondary)`. For the rounded card look add
/// `.fontDesign(.rounded)`.
enum Typography {
    // Headings
    static let display = Font.system(size: 28, weight: .bold)  // tour page titles
    static let heading = Font.system(size: 20, weight: .bold)  // Settings pane titles
    static let title = Font.system(size: 15, weight: .semibold)  // dialog and tour row titles
    static let headline = Font.system(size: 14, weight: .semibold)  // card titles, button labels

    // Reading text
    static let lead = Font.system(size: 15)  // search field, tour introductions
    static let body = Font.system(size: 14)  // the default for rows, inputs, and card text
    static let bodyMedium = Font.system(size: 13, weight: .medium)  // section headings, menu values, tabs
    static let bodyStrong = Font.system(size: 13, weight: .semibold)  // selected items, stack titles
    static let subtitle = Font.system(size: 12)  // the explanation under a title

    // Small text
    static let label = Font.system(size: 12, weight: .medium)  // chips, status, keycaps
    static let labelStrong = Font.system(size: 12, weight: .semibold)  // chip buttons, badges
    static let caption = Font.system(size: 11, weight: .medium)  // timestamps, footers
    static let captionStrong = Font.system(size: 11, weight: .semibold)  // pills on cards

    // Data
    static let mono = Font.system(size: 12, design: .monospaced)  // code, paths, commands
    static let figure = Font.system(size: 24, weight: .bold)  // a big value, like a color's hex

    // Symbols (SF Symbols are sized like text)
    static let iconSmall = Font.system(size: 11, weight: .medium)  // chevrons, inline marks
    static let icon = Font.system(size: 13, weight: .medium)  // buttons and chips
    static let iconRow = Font.system(size: 14)  // the icon at the start of a row
    static let iconLarge = Font.system(size: 20)  // permission and status glyphs
    static let iconHero = Font.system(size: 36, weight: .light)  // empty states and file placeholders
}

enum Colors {
    static let sidebar = surface(light: 0xF5F3F0, dark: 0x252220)
    static let page = surface(light: 0xFCFBF9, dark: 0x211F1D)
    static let card = surface(light: 0xFFFFFF, dark: 0x2C2926)
    static let border = Color.primary.opacity(0.055)
    static let accent = Color(
        nsColor: NSColor(name: nil) { appearance in
            NSColor(Palette.caramel(appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .dark : .light))
        })
    static let selection = surface(light: 0xF5E7D5, dark: 0x493522)
    static let warning = Color.orange

    // Fills for anything clickable. Chips and buttons share these so hover looks the same everywhere.
    static let chip = Color.primary.opacity(0.1)  // a resting chip, or the selected tab
    static let hover = Color.primary.opacity(0.12)
    static let pressed = Color.primary.opacity(0.2)
    static let hoverBorder = accent.opacity(0.45)  // a hovered card's border
    static let hoverGlow = accent.opacity(0.28)

    private static func surface(light: Int, dark: Int) -> Color {
        Color(
            nsColor: NSColor(name: nil) { appearance in
                let base = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
                return NSColor(
                    srgbRed: CGFloat(base >> 16) / 255, green: CGFloat((base >> 8) & 255) / 255,
                    blue: CGFloat(base & 255) / 255, alpha: 1)
            })
    }
}

/// A soft drop shadow. Pick the one that matches how high the thing floats.
struct Elevation {
    var opacity: Double
    var radius: CGFloat
    var y: CGFloat

    static let badge = Self(opacity: 0.15, radius: 4, y: 2)
    static let card = Self(opacity: 0.08, radius: 4, y: 3)
    static let cardSelected = Self(opacity: 0.18, radius: 7, y: 3)
    static let glass = Self(opacity: 0.1, radius: 8, y: 2)
    static let dialog = Self(opacity: 0.25, radius: 30, y: 12)
}

extension View {
    func elevation(_ e: Elevation) -> some View {
        shadow(color: .black.opacity(e.opacity), radius: e.radius, y: e.y)
    }
}
