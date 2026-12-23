import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Re-encodes stored PNGs as HEIC, which is usually several times smaller for screenshots and photos.
enum ImageOptimizer {
    /// Images under this size aren't worth the quality loss.
    static let minimumSize = 50_000

    /// HEIC data for a PNG, or nil when it isn't worth it: too small, not decodable, or not actually smaller.
    static func heic(from png: Data, quality: Double = 0.8) -> Data? {
        guard png.count >= minimumSize,
            let source = CGImageSourceCreateWithData(png as CFData, nil),
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        let out = NSMutableData()
        guard
            let destination = CGImageDestinationCreateWithData(
                out, UTType.heic.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(
            destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination), out.length < png.count else { return nil }
        return out as Data
    }
}
