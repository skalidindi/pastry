import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Icons, names, and header colors for the apps clips come from.
@MainActor
enum AppAppearance {
    private static var icons: [String: NSImage] = [:]
    private static var colors: [String: Color] = [:]
    private static var names: [String: String] = [:]

    static func icon(for bundleID: String?) -> NSImage {
        guard let bundleID else { return NSWorkspace.shared.icon(for: .application) }
        if let cached = icons[bundleID] { return cached }
        let image: NSImage
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            image = ImageCache.fileIcon(url)
        } else {
            image = NSWorkspace.shared.icon(for: .application)
            image.size = NSSize(width: 256, height: 256)
        }
        icons[bundleID] = image
        return image
    }

    static func name(for bundleID: String?, fallback: String? = nil) -> String {
        guard let bundleID else { return fallback ?? "Unknown" }
        if let cached = names[bundleID] { return cached }
        var name = fallback ?? bundleID
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        }
        names[bundleID] = name
        return name
    }

    /// A vivid header color taken from the app's icon.
    static func color(for bundleID: String?) -> Color {
        let key = bundleID ?? ""
        if let cached = colors[key] { return cached }
        let ns = bundleID.flatMap { dominantColor(of: icon(for: $0)) } ?? fallbackColor(for: key)
        let color = Color(nsColor: readable(ns))
        colors[key] = color
        return color
    }

    private static func fallbackColor(for key: String) -> NSColor {
        let hash = key.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return Palette.vivid[hash % Palette.vivid.count]
    }

    /// Finds the most common saturated hue in the icon, then tunes it so white text stays readable.
    private static func dominantColor(of image: NSImage) -> NSColor? {
        let side = 40
        var rect = NSRect(x: 0, y: 0, width: 128, height: 128)
        guard let cg = image.cgImage(forProposedRect: &rect, context: nil, hints: nil),
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let ctx = CGContext(
                data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
            let data = ctx.data
        else { return nil }
        ctx.interpolationQuality = .medium
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
        let px = data.bindMemory(to: UInt8.self, capacity: side * side * 4)

        let binCount = 18
        var weights = [Double](repeating: 0, count: binCount)
        var sums = [(Double, Double, Double)](repeating: (0, 0, 0), count: binCount)
        var total = 0.0

        for i in stride(from: 0, to: side * side * 4, by: 4) {
            let a = Double(px[i + 3]) / 255
            guard a > 0.8 else { continue }
            let r = Double(px[i]) / 255 / a
            let g = Double(px[i + 1]) / 255 / a
            let b = Double(px[i + 2]) / 255 / a
            let maxV = max(r, g, b)
            let minV = min(r, g, b)
            let sat = maxV == 0 ? 0 : (maxV - minV) / maxV
            guard sat > 0.3, maxV > 0.25 else { continue }
            let hue = hueOf(r, g, b, maxV, minV)
            let bin = min(binCount - 1, Int(hue * Double(binCount)))
            let w = sat * maxV
            weights[bin] += w
            sums[bin].0 += r * w
            sums[bin].1 += g * w
            sums[bin].2 += b * w
            total += w
        }
        guard total > 25, let best = weights.indices.max(by: { weights[$0] < weights[$1] }) else { return nil }
        let w = weights[best]
        let avg = NSColor(srgbRed: sums[best].0 / w, green: sums[best].1 / w, blue: sums[best].2 / w, alpha: 1)

        var h: CGFloat = 0
        var s: CGFloat = 0
        var v: CGFloat = 0
        avg.getHue(&h, saturation: &s, brightness: &v, alpha: nil)
        // Yellows wash out behind white text, so push them toward amber.
        if (0.1...0.2).contains(h) { h = 0.105 }
        s = min(max(s, 0.62), 0.88)
        v = min(max(v, 0.78), 0.93)
        if (0.2...0.45).contains(h) { v = min(v, 0.78) }  // greens look neon when bright
        return NSColor(hue: h, saturation: s, brightness: v, alpha: 1)
    }

    /// White header text needs 4.5:1 (WCAG AA) against the header, measured where the top glaze
    /// (white at 12%) is lightest. Darkens the color until it passes; yellows and oranges need it most.
    static func readable(_ color: NSColor) -> NSColor {
        var h: CGFloat = 0
        var s: CGFloat = 0
        var v: CGFloat = 0
        (color.usingColorSpace(.sRGB) ?? color).getHue(&h, saturation: &s, brightness: &v, alpha: nil)
        var result = NSColor(hue: h, saturation: s, brightness: v, alpha: 1)
        while v > 0.2, headerContrast(result) < 4.5 {
            v -= 0.02
            result = NSColor(hue: h, saturation: s, brightness: v, alpha: 1)
        }
        return result
    }

    /// Contrast of white text against `color` under the header's top glaze.
    static func headerContrast(_ color: NSColor) -> Double {
        let c = color.usingColorSpace(.sRGB) ?? color
        func lin(_ x: CGFloat) -> Double {
            let v = Double(x)
            return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        func glazed(_ x: CGFloat) -> CGFloat { x * 0.88 + 0.12 }
        let l =
            0.2126 * lin(glazed(c.redComponent)) + 0.7152 * lin(glazed(c.greenComponent))
            + 0.0722 * lin(glazed(c.blueComponent))
        return 1.05 / (l + 0.05)
    }

    private static func hueOf(_ r: Double, _ g: Double, _ b: Double, _ maxV: Double, _ minV: Double) -> Double {
        let d = maxV - minV
        guard d > 0 else { return 0 }
        var h: Double
        if maxV == r {
            h = (g - b) / d + (g < b ? 6 : 0)
        } else if maxV == g {
            h = (b - r) / d + 2
        } else {
            h = (r - g) / d + 4
        }
        return h / 6
    }
}
