import AppKit
import Testing

@testable import Pastry

@MainActor
@Suite("Accessibility")
struct AccessibilityTests {
    @Test("Header colors keep white text at 4.5:1, even for yellow and orange icons")
    func headerContrast() {
        let samples: [NSColor] = [
            .systemYellow, .systemOrange, .systemGreen, .systemMint, .systemTeal, .systemPink, .systemRed,
            .systemBlue, .systemPurple, .white, NSColor(srgbRed: 1, green: 0.85, blue: 0.1, alpha: 1),
        ]
        for color in samples {
            let fixed = AppAppearance.readable(color)
            #expect(AppAppearance.headerContrast(fixed) >= 4.5, "\(color)")
        }
    }

    @Test("A color that already reads well is left alone")
    func leavesDarkColorsAlone() {
        let navy = NSColor(srgbRed: 0.05, green: 0.1, blue: 0.4, alpha: 1)
        #expect(AppAppearance.readable(navy) == navy.usingColorSpace(.sRGB)!)
    }
}
