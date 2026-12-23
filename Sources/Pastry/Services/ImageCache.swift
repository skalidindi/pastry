import AppKit
import ImageIO
import QuickLookThumbnailing
import UniformTypeIdentifiers

/// Decodes images at the size a card needs, so previews stay sharp without loading 5K originals.
enum ImageCache {
    // NSCache is thread-safe; thumbnails load off the main actor.
    nonisolated(unsafe) private static let cache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 300
        return c
    }()

    private static func key(_ url: URL, _ maxPixel: Int) -> NSString { "\(url.path)#\(maxPixel)" as NSString }

    static func cached(_ url: URL, maxPixel: Int) -> NSImage? {
        cache.object(forKey: key(url, maxPixel))
    }

    static func thumbnail(_ url: URL, maxPixel: Int) -> NSImage? {
        if let hit = cached(url, maxPixel: maxPixel) { return hit }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let image = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        cache.setObject(image, forKey: key(url, maxPixel))
        return image
    }

    static func pixelSize(_ url: URL) -> (Int, Int)? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let w = props[kCGImagePropertyPixelWidth] as? Int,
            let h = props[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        return (w, h)
    }

    /// Finder-quality preview for any file, falling back to its icon.
    static func fileThumbnail(_ url: URL, size: CGSize) async -> NSImage? {
        let key = key(url, Int(size.width))
        if let hit = cache.object(forKey: key) { return hit }
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let request = QLThumbnailGenerator.Request(fileAt: url, size: size, scale: 2, representationTypes: .thumbnail)
        guard let rep = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request) else {
            return nil
        }
        let image = rep.nsImage
        cache.setObject(image, forKey: key)
        return image
    }

    @MainActor
    static func fileIcon(_ url: URL) -> NSImage {
        let image: NSImage
        if FileManager.default.fileExists(atPath: url.path) {
            image = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            let type = UTType(filenameExtension: url.pathExtension) ?? .data
            image = NSWorkspace.shared.icon(for: type)
        }
        image.size = NSSize(width: 256, height: 256)
        return image
    }
}
