import AppKit
import CoreImage
import Testing

@testable import Pastry

@Suite("QR codes")
struct QRCodeTests {
    /// Reads a QR code back out of an image, the way a phone camera would.
    private func decode(_ image: NSImage) -> String? {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: nil)
        let features = detector?.features(in: CIImage(cgImage: cg)) as? [CIQRCodeFeature]
        return features?.first?.messageString
    }

    @Test(
        "A code scans back to the text it was made from",
        arguments: ["https://example.com/a?b=c", "Wi-Fi: café ☕ 日本語", String(repeating: "pastry ", count: 100)])
    func roundTrip(text: String) throws {
        let image = try #require(QRCode.image(for: text))
        #expect(decode(image) == text)
    }

    @Test("Empty or very long text makes no code")
    func limits() {
        #expect(QRCode.image(for: "") == nil)
        #expect(QRCode.image(for: String(repeating: "x", count: QRCode.maxBytes + 1)) == nil)
        #expect(QRCode.canEncode(String(repeating: "x", count: QRCode.maxBytes)))
    }

    @Test("Text clips and links offer a code; other kinds don't")
    func offeredFor() {
        var link = Clip(kind: .link)
        link.text = "https://example.com"
        var text = Clip(kind: .text)
        text.text = "hello"
        #expect(link.qrText == "https://example.com")
        #expect(text.qrText == "hello")
        #expect(Clip(kind: .image).qrText == nil)
    }
}
