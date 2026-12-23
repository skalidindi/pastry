import AppKit
import Foundation
import Testing

@testable import Pastry

@MainActor
@Suite("Text in images")
struct TextRecognizerTests {
    /// Draws black text on white and saves it as a PNG, like a screenshot of a document.
    private func imageFile(saying text: String) throws -> URL {
        let size = NSSize(width: 900, height: 220)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.white.setFill()
            rect.fill()
            (text as NSString).draw(
                at: NSPoint(x: 40, y: 80),
                withAttributes: [
                    .font: NSFont.systemFont(ofSize: 56, weight: .medium), .foregroundColor: NSColor.black,
                ])
            return true
        }
        let tiff = try #require(image.tiffRepresentation)
        let rep = try #require(NSBitmapImageRep(data: tiff))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pastry-ocr-\(UUID().uuidString).png")
        try #require(rep.representation(using: .png, properties: [:])).write(to: url)
        return url
    }

    @Test("Finds the words in an image")
    func recognizes() async throws {
        let url = try imageFile(saying: "Invoice 4471 due Friday")
        defer { try? FileManager.default.removeItem(at: url) }
        let text = await TextRecognizer.recognize(imageAt: url)
        #expect(text.contains("Invoice"))
        #expect(text.contains("4471"))
    }

    @Test("Images with text become searchable, and the indexer fills it in")
    func indexes() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pastry-tests-\(UUID().uuidString)")
        let store = ClipStore(directory: dir, persists: false)
        let source = try imageFile(saying: "Quarterly roadmap")
        let png = try Data(contentsOf: source)
        var clip = Clip(kind: .image)
        clip.imageName = store.storeImage(png)
        store.add(clip)

        let indexer = ImageTextIndexer(store: store)
        indexer.start()
        for _ in 0..<100 where store.clips.first?.recognizedText == nil {
            try await Task.sleep(for: .milliseconds(100))
        }
        // Keep the indexer alive until here; Swift may otherwise free it right after `start()`.
        withExtendedLifetime(indexer) {}
        let found = try #require(store.clips.first?.recognizedText)
        #expect(found.contains("roadmap"))
        #expect(store.clips.first?.searchableText.contains("Quarterly") == true)
    }

    @Test("History saved before this feature still loads")
    func oldHistoryDecodes() throws {
        let json = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","kind":"image","date":0,"imageName":"a.png"}"#
        let clip = try JSONDecoder().decode(Clip.self, from: Data(json.utf8))
        #expect(clip.recognizedText == nil)
    }
}
