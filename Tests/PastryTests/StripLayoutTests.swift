import CoreGraphics
import Testing

@testable import Pastry

@Suite("Strip position and size")
struct StripLayoutTests {
    // A 1440×900 screen with a 25 pt menu bar and a 70 pt Dock.
    let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let visible = CGRect(x: 0, y: 70, width: 1440, height: 805)

    @Test func bottomFloatsOverTheDockAndSlidesDown() {
        let frame = StripLayout.frame(position: .bottom, height: 400, screen: screen, visible: visible)
        #expect(frame == CGRect(x: 10, y: 10, width: 1420, height: 400))
        #expect(StripLayout.offscreen(frame, position: .bottom).maxY == 0)
    }

    @Test func topSitsUnderTheMenuBarAndSlidesUp() {
        let frame = StripLayout.frame(position: .top, height: 400, screen: screen, visible: visible)
        #expect(frame == CGRect(x: 10, y: 465, width: 1420, height: 400))
        #expect(StripLayout.offscreen(frame, position: .top).minY == 875)
    }

    @Test func followsTheScreenTheMouseIsOn() {
        let second = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        let frame = StripLayout.frame(position: .bottom, height: 400, screen: second, visible: second)
        #expect(frame.minX == 1450)
        #expect(frame.width == 1900)
    }

    @Test func compactShrinksOnlyTheCards() {
        let saved = Metrics.panelHeight - StripLayout.panelHeight(compact: true)
        #expect(abs(saved - Metrics.cardHeight * (1 - StripLayout.compactScale)) < 0.0001)
        #expect(StripLayout.panelHeight(compact: false) == Metrics.panelHeight)
    }
}
