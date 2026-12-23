import Testing

@testable import Pastry

@Suite("Diagnostics")
struct DiagnosticsTests {
    private let facts = Diagnostics.Facts(
        version: "0.1.0 (43)", macOS: "Version 27.2", architecture: "arm64", language: "es-US",
        accessibilityAllowed: false, customStorage: true, clipCounts: ["text": 12, "image": 3], shelfCount: 2,
        updaterAvailable: true)

    @Test("The report has versions, state, counts, and the log")
    func contents() {
        let report = Diagnostics.report(facts, log: ["10:00:01 [storage] Save failed"])
        #expect(report.contains("Pastry 0.1.0 (43)"))
        #expect(report.contains("Accessibility: not allowed"))
        #expect(report.contains("Storage: custom folder"))
        #expect(report.contains("History: image 3, text 12; 2 shelves"))
        #expect(report.contains("10:00:01 [storage] Save failed"))
    }

    @Test("It says when there is nothing to show")
    func empty() {
        var empty = facts
        empty.clipCounts = [:]
        let report = Diagnostics.report(empty, log: [])
        #expect(report.contains("History: empty"))
        #expect(report.contains("(nothing logged)"))
    }

    @Test("The report never includes the storage path")
    func noPath() {
        #expect(!Diagnostics.report(facts, log: []).contains("/"))
    }
}
