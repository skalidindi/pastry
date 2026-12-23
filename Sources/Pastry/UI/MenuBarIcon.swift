import AppKit

/// A small template version of the app icon. Wider seams keep the folds distinct at menu bar size.
enum MenuBarIcon {
    static func image(paused: Bool = false) -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: true) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.setAlpha(paused ? 0.4 : 1)
            ctx.translateBy(x: 11, y: 0)
            for _ in 0..<2 {
                ctx.move(to: CGPoint(x: 0, y: 3))
                ctx.addCurve(
                    to: CGPoint(x: 3, y: 5), control1: CGPoint(x: 2.6, y: 3), control2: CGPoint(x: 3.2, y: 3.5))
                ctx.addCurve(
                    to: CGPoint(x: 0, y: 14), control1: CGPoint(x: 2.5, y: 12), control2: CGPoint(x: 1.6, y: 14))
                ctx.closePath()

                ctx.move(to: CGPoint(x: 4.2, y: 4.7))
                ctx.addCurve(
                    to: CGPoint(x: 7.6, y: 8), control1: CGPoint(x: 6, y: 5.4), control2: CGPoint(x: 7.9, y: 6.3))
                ctx.addCurve(
                    to: CGPoint(x: 2.6, y: 13.3), control1: CGPoint(x: 6.6, y: 14.6), control2: CGPoint(x: 5, y: 14))
                ctx.addQuadCurve(to: CGPoint(x: 4.2, y: 4.7), control: CGPoint(x: 4, y: 10))

                ctx.move(to: CGPoint(x: 8.6, y: 9))
                ctx.addCurve(
                    to: CGPoint(x: 9, y: 15), control1: CGPoint(x: 12, y: 13), control2: CGPoint(x: 11, y: 15.6))
                ctx.addLine(to: CGPoint(x: 6.7, y: 14.2))
                ctx.addQuadCurve(to: CGPoint(x: 8.6, y: 9), control: CGPoint(x: 8.1, y: 12.6))
                ctx.scaleBy(x: -1, y: 1)
            }
            ctx.fillPath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Pastry"
        return image
    }
}
