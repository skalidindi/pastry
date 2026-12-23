import Testing

@testable import Pastry

@Suite("Clean links")
struct LinkCleanerTests {
    @Test(
        "Tracking parameters are removed; everything else stays",
        arguments: [
            ("https://shop.com/item?id=42&utm_source=mail&fbclid=abc#reviews", "https://shop.com/item?id=42#reviews"),
            ("https://example.com/?utm_source=x&utm_medium=y", "https://example.com/"),
            ("https://example.com/a?UTM_Campaign=Spring", "https://example.com/a"),
            ("https://youtu.be/dQw4w9WgXcQ?si=abc123", "https://youtu.be/dQw4w9WgXcQ"),
            ("https://www.google.com/search?q=swift+ui&gclid=xyz", "https://www.google.com/search?q=swift+ui"),
            ("https://example.com/p?a=1&b=%20two&mc_eid=9", "https://example.com/p?a=1&b=%20two"),
        ])
    func cleans(input: String, expected: String) {
        #expect(LinkCleaner.clean(input) == expected)
    }

    @Test(
        "Links without tracking, and things that aren't web links, are left exactly as they were",
        arguments: [
            "https://example.com/search?q=utm&page=2",
            "https://example.com/path#utm_source=fragment",
            "  https://example.com/?id=1  ",
            "mailto:jane@example.com?subject=utm_source",
            "not a link ?utm_source=x",
        ])
    func untouched(input: String) {
        #expect(LinkCleaner.clean(input) == input)
    }
}
