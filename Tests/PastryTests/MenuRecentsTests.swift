import Foundation
import Testing

@testable import Pastry

@Suite("Menu bar recent clips")
struct MenuRecentsTests {
    private func clip(_ text: String, kind: ClipKind = .text, age: TimeInterval = 0, expires: Bool = false) -> Clip {
        var clip = Clip(kind: kind)
        clip.text = text
        clip.date = Date(timeIntervalSince1970: 1_000_000 - age)
        if expires { clip.expiresAt = Date(timeIntervalSince1970: 2_000_000) }
        return clip
    }

    @Test("Shows the newest five text and link clips")
    func newestFive() {
        let clips = (0..<8).map { clip("clip \($0)", age: TimeInterval($0)) }
        #expect(MenuRecents.pick(from: clips).map(\.text) == (0..<5).map { "clip \($0)" })
    }

    @Test("Leaves out images, files, colors, empty text, and clips waiting to be forgotten")
    func skipsWhatDoesNotBelong() {
        let clips = [
            clip("secret code", expires: true), clip("   \n"), clip("#ff0000", kind: .color),
            clip("/tmp/a.txt", kind: .file), clip("hello", age: 1), clip("https://example.com", kind: .link, age: 2),
        ]
        #expect(MenuRecents.pick(from: clips).map(\.text) == ["hello", "https://example.com"])
    }

    @Test("A title is one line and long text is cut with an ellipsis")
    func titles() {
        #expect(MenuRecents.title(for: clip("one\n  two\t three")) == "one two three")
        #expect(MenuRecents.title(for: clip(String(repeating: "a", count: 60)), length: 10) == "aaaaaaaaaa…")
        #expect(MenuRecents.title(for: clip("short"), length: 10) == "short")
    }
}
