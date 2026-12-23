import AppKit
import CoreImage.CIFilterBuiltins

/// Turns text into a QR code, for sending a link or snippet to a phone camera.
enum QRCode {
    /// Longer text makes a dense code that cameras struggle to read, so stop well before the format's limit.
    static let maxBytes = 1000

    static func canEncode(_ text: String) -> Bool {
        let bytes = text.utf8.count
        return bytes > 0 && bytes <= maxBytes
    }

    /// A black-on-white code with a quiet border, `side` points wide. `nil` if the text is empty or too long.
    static func image(for text: String, side: CGFloat = 240) -> NSImage? {
        guard canEncode(text) else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        // The raw code has one pixel per module and no border. Scale without smoothing, then pad with white.
        let border: CGFloat = 4
        let modules = output.extent.width + border * 2
        let scale = max(1, floor(side * 2 / modules))
        let scaled = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let pad = border * scale
        let padded = scaled.composited(
            over: CIImage(color: .white).cropped(
                to: CGRect(
                    x: -pad, y: -pad, width: scaled.extent.width + pad * 2, height: scaled.extent.height + pad * 2)
            ))
        let context = CIContext()
        guard let cg = context.createCGImage(padded, from: padded.extent) else { return nil }
        let image = NSImage(cgImage: cg, size: NSSize(width: side, height: side))
        return image
    }
}
