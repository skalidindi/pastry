import AppKit
import XCTest

/// End-to-end tests: launch the real app with sample data and drive it like a user.
///
/// `--demo` uses an in-memory store and opens the strip at launch, so tests never touch real history.
final class StripUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()
    }

    override func tearDownWithError() throws {
        app.terminate()
    }

    private var cards: XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: "clip-card")
    }

    func testStripOpensWithSampleCards() {
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(cards.count, 5)
    }

    func testSuggestedAndBack() {
        let suggested = app.buttons["suggested-tab"]
        XCTAssertTrue(suggested.waitForExistence(timeout: 5))
        suggested.click()
        XCTAssertTrue(suggested.isSelected)
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 2))
        XCTAssertLessThanOrEqual(cards.count, 5)
        app.typeKey(.leftArrow, modifierFlags: .command)
        XCTAssertFalse(suggested.isSelected)
        XCTAssertGreaterThanOrEqual(cards.count, 5)
    }

    func testTypingFiltersCards() {
        let search = app.textFields["search-field"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.typeText("Time Out")
        let match = cards.firstMatch
        XCTAssertTrue(match.waitForExistence(timeout: 2))
        XCTAssertEqual(cards.count, 1)
        XCTAssertTrue(match.label.hasPrefix("Link"))
    }

    func testClickInEmptyPartOfCardSelectsIt() {
        let text = cards.element(boundBy: 1)
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        text.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.82)).click()
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 2))
    }

    func testCommandCCopiesTheSelectedItem() {
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 5))
        // The second sample item is the "Release notes draft" text.
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 2))
        app.typeKey("c", modifierFlags: .command)
        let copied = NSPasteboard.general.string(forType: .string) ?? ""
        XCTAssertTrue(copied.hasPrefix("Release notes draft"), "Pasteboard had: \(copied)")
    }

    @MainActor
    func testEscapeCancelsShortcutRecording() {
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 5))
        app.typeKey(",", modifierFlags: .command)
        let button = app.buttons["open-shortcut"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        let original = button.value as? String
        let idleLabel = button.label
        button.click()
        let recording = expectation(for: NSPredicate(format: "label != %@", idleLabel), evaluatedWith: button)
        wait(for: [recording], timeout: 3)
        app.typeKey(.escape, modifierFlags: [])
        let idle = expectation(for: NSPredicate(format: "label == %@", idleLabel), evaluatedWith: button)
        wait(for: [idle], timeout: 3)
        XCTAssertEqual(button.value as? String, original)
    }

    @MainActor
    func testCancelShareKeepsSelectionAndClipboard() {
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 5))
        app.typeKey(.rightArrow, modifierFlags: [])
        let edit = app.buttons["Edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 2))
        let change = NSPasteboard.general.changeCount
        app.buttons["share-selection"].click()
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(edit.waitForExistence(timeout: 3))
        app.typeKey("s", modifierFlags: .command)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(edit.waitForExistence(timeout: 3))
        XCTAssertEqual(NSPasteboard.general.changeCount, change)
    }

    func testEscapeClosesTheStrip() {
        let strip = app.descendants(matching: .any)["strip"]
        XCTAssertTrue(strip.waitForExistence(timeout: 5))
        app.typeKey(.escape, modifierFlags: [])
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: strip)
        wait(for: [gone], timeout: 3)
    }
}
