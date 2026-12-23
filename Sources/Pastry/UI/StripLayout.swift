import CoreGraphics

/// Which screen edge the strip slides in from.
enum StripPosition: String, CaseIterable, Identifiable {
    case bottom, top

    var id: String { rawValue }
    var title: String { self == .bottom ? String(localized: "Bottom") : String(localized: "Top") }
}

/// Where the strip sits on screen and how big its cards are.
enum StripLayout {
    /// Cards in compact mode are this fraction of full size.
    static let compactScale: CGFloat = 0.72

    static func cardScale(compact: Bool) -> CGFloat { compact ? compactScale : 1 }

    /// Panel height: the search bar and padding stay the same; only the cards shrink.
    static func panelHeight(compact: Bool) -> CGFloat {
        Metrics.panelHeight - Metrics.cardHeight * (1 - cardScale(compact: compact))
    }

    /// Gap between the floating strip and the screen edges.
    static let margin: CGFloat = 10

    /// Corner radius of the floating glass strip.
    static let cornerRadius: CGFloat = 26

    /// The strip's frame when shown: a floating panel inset from the screen edges.
    /// At the bottom it covers the Dock; at the top it sits under the menu bar.
    static func frame(position: StripPosition, height: CGFloat, screen: CGRect, visible: CGRect) -> CGRect {
        let x = screen.minX + margin
        let width = screen.width - margin * 2
        return switch position {
        case .bottom: CGRect(x: x, y: screen.minY + margin, width: width, height: height)
        case .top: CGRect(x: x, y: visible.maxY - height - margin, width: width, height: height)
        }
    }

    /// The frame just past the edge, where the show animation starts and the hide animation ends.
    static func offscreen(_ frame: CGRect, position: StripPosition) -> CGRect {
        let distance = frame.height + margin
        return frame.offsetBy(dx: 0, dy: position == .bottom ? -distance : distance)
    }
}
