import Foundation
import Testing

@testable import Pastry

@Suite("Copied-from links")
struct SourceLinkTests {
    private func find(_ strings: [String: String] = [:], _ data: [String: Data] = [:]) -> URL? {
        SourceLink.find(
            types: Array(strings.keys) + Array(data.keys), string: { strings[$0] }, data: { data[$0] })
    }

    private func webArchive(_ url: String) throws -> Data {
        let plist: [String: Any] = ["WebMainResource": ["WebResourceURL": url, "WebResourceData": Data()]]
        return try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
    }

    @Test func readsChromiumSourceURL() {
        #expect(
            find([SourceLink.chromiumType: "https://example.com/a?b=1"])?.absoluteString == "https://example.com/a?b=1")
    }

    @Test func readsSafariWebArchive() throws {
        let url = find([:], ["com.apple.webarchive": try webArchive("https://apple.com/mac/")])
        #expect(url?.absoluteString == "https://apple.com/mac/")
    }

    @Test func ignoresNonWebPagesAndJunk() throws {
        #expect(find([SourceLink.chromiumType: "file:///Users/me/secret.txt"]) == nil)
        #expect(find([SourceLink.chromiumType: "chrome://settings"]) == nil)
        #expect(find([SourceLink.chromiumType: "not a url"]) == nil)
        #expect(find([:], ["com.apple.webarchive": Data("garbage".utf8)]) == nil)
        #expect(find(["public.utf8-plain-text": "hello"]) == nil)
    }

    @Test @MainActor func footerShowsTheAppThenTheSite() {
        #expect(CardFooter.provenance(app: "Safari", host: "www.example.com") == "From Safari · example.com")
        #expect(CardFooter.provenance(app: "Notes", host: nil) == "From Notes")
    }
}
