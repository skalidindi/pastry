import AppKit
import Testing

@testable import Pastry

@MainActor
@Suite("Pasting with and without formatting")
struct PasteTests {
    private let store = ClipStore(
        directory: FileManager.default.temporaryDirectory.appendingPathComponent("pastry-tests-\(UUID().uuidString)"),
        persists: false)

    /// A private pasteboard, so tests never touch the user's clipboard.
    private func withPasteboard(_ body: (NSPasteboard) -> Void) {
        let pb = NSPasteboard(name: NSPasteboard.Name("dev.pastry.tests.\(UUID().uuidString)"))
        body(pb)
        pb.releaseGlobally()
    }

    private func richText() -> Clip {
        var clip = Clip(kind: .text)
        clip.text = "Hello bold"
        let attributed = NSAttributedString(
            string: "Hello bold", attributes: [.font: NSFont.boldSystemFont(ofSize: 12)])
        clip.rtf = attributed.rtf(from: NSRange(location: 0, length: attributed.length))
        return clip
    }

    @Test(
        "Return uses the Settings default; Shift-Return does the opposite",
        arguments: [
            (alternate: false, plainByDefault: false, plain: false),
            (alternate: true, plainByDefault: false, plain: true),
            (alternate: false, plainByDefault: true, plain: true),
            (alternate: true, plainByDefault: true, plain: false),
        ])
    func pasteMode(alternate: Bool, plainByDefault: Bool, plain: Bool) {
        #expect(PasteService.isPlain(alternate: alternate, plainByDefault: plainByDefault) == plain)
    }

    @Test(
        "An app's own rule beats the Settings default; apps with no rule, or no known app, use the default",
        arguments: [
            (app: "com.apple.Terminal", plainByDefault: false, plain: true),
            (app: "com.apple.mail", plainByDefault: true, plain: false),
            (app: "com.apple.Notes", plainByDefault: false, plain: false),
            (app: "com.apple.Notes", plainByDefault: true, plain: true),
            (app: "com.both", plainByDefault: false, plain: true),
            (app: nil, plainByDefault: true, plain: true),
        ] as [(app: String?, plainByDefault: Bool, plain: Bool)])
    func perAppDefault(app: String?, plainByDefault: Bool, plain: Bool) {
        #expect(
            PasteService.defaultIsPlain(
                app: app, plainApps: ["com.apple.Terminal", "com.both"],
                formattedApps: ["com.apple.mail", "com.both"], plainByDefault: plainByDefault) == plain)
    }

    @Test("Formatted paste keeps rich text")
    func keepsFormatting() {
        withPasteboard { pb in
            PasteService.write([richText()], plain: false, store: store, to: pb)
            #expect(pb.data(forType: .rtf) != nil)
            #expect(pb.string(forType: .string) == "Hello bold")
        }
    }

    @Test("Plain paste drops rich text but keeps the words")
    func dropsFormatting() {
        withPasteboard { pb in
            PasteService.write([richText()], plain: true, store: store, to: pb)
            #expect(pb.data(forType: .rtf) == nil)
            #expect(pb.string(forType: .string) == "Hello bold")
        }
    }

    @Test("Links paste as a URL, or as plain text")
    func links() {
        var clip = Clip(kind: .link)
        clip.text = "https://example.com"
        withPasteboard { pb in
            PasteService.write([clip], plain: false, store: store, to: pb)
            #expect(pb.string(forType: .URL) == "https://example.com")
        }
        withPasteboard { pb in
            PasteService.write([clip], plain: true, store: store, to: pb)
            #expect(pb.string(forType: .URL) == nil)
            #expect(pb.string(forType: .string) == "https://example.com")
        }
    }

    @Test("Files paste as files, or as their paths in plain text")
    func files() {
        var clip = Clip(kind: .file)
        clip.filePaths = ["/tmp/a.txt", "/tmp/b.txt"]
        withPasteboard { pb in
            PasteService.write([clip], plain: false, store: store, to: pb)
            let urls = pb.readObjects(forClasses: [NSURL.self]) as? [URL]
            #expect(urls?.map(\.path) == ["/tmp/a.txt", "/tmp/b.txt"])
        }
        withPasteboard { pb in
            PasteService.write([clip], plain: true, store: store, to: pb)
            #expect(pb.string(forType: .string) == "/tmp/a.txt\n/tmp/b.txt")
        }
    }

    @Test("Several selected items paste as one block of text, one per line")
    func multiple() {
        var link = Clip(kind: .link)
        link.text = "https://example.com"
        withPasteboard { pb in
            PasteService.write([richText(), link], plain: false, store: store, to: pb)
            #expect(pb.string(forType: .string) == "Hello bold\nhttps://example.com")
            #expect(pb.data(forType: .rtf) == nil)
        }
    }
}
