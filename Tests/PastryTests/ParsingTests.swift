import Testing

@testable import Pastry

@Suite("Detecting what was copied")
struct ParsingTests {
    @Test(
        "Recognizes color formats",
        arguments: [
            ("#5E5CE6", "#5E5CE6"),
            ("#fff", "#FFFFFF"),
            ("#11223344", "#112233"),
            ("rgb(94, 92, 230)", "#5E5CE6"),
            ("rgba(0,0,0,0.5)", "#000000"),
            ("  #abcdef \n", "#ABCDEF"),
        ])
    func colors(input: String, hex: String) {
        #expect(ColorParser.parse(input)?.hex == hex)
    }

    @Test(
        "Ignores text that only looks like a color",
        arguments: ["abc", "123456", "#12345", "#ggg", "rgb(300, 0, 0)", "rgb(1,2)"])
    func notColors(input: String) {
        #expect(ColorParser.parse(input) == nil)
    }

    @Test("Picks readable text color for a swatch")
    func lightness() throws {
        #expect(try #require(ColorParser.parse("#FFFFFF")).isLight)
        #expect(try !#require(ColorParser.parse("#5E5CE6")).isLight)
    }

    @Test("Recognizes web links", arguments: ["https://apple.com", "http://example.com/path?q=1", " https://a.b/c "])
    func links(input: String) {
        #expect(LinkDetector.isLink(input))
    }

    @Test(
        "Treats other text as text",
        arguments: ["apple.com", "ftp://files.example.com", "see https://apple.com", "https://", "hello"])
    func notLinks(input: String) {
        #expect(!LinkDetector.isLink(input))
    }

    @Test("Spots code")
    func code() {
        let swift = """
            enum DayOfWeek {
                case monday
                case tuesday
            }
            """
        #expect(CodeDetector.looksLikeCode(swift))
    }

    @Test("Leaves prose alone")
    func prose() {
        let note = """
            Project kick-off meeting
            Please join us on Friday for a kick-off meeting at 10 am. Let me know if you can't make it.
            """
        #expect(!CodeDetector.looksLikeCode(note))
        #expect(!CodeDetector.looksLikeCode("one line"))
    }
}
