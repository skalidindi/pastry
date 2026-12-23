import SwiftUI

/// Icon Composer supplies the glass edges, reflections and shadows.
enum IconLayer: String, CaseIterable {
    case front, middle, back

    var view: some View {
        fold.fill(LinearGradient(colors: glaze.map { Color(hex: $0) }, startPoint: .top, endPoint: .bottom))
            .frame(width: 1024, height: 1024)
    }

    private var glaze: [UInt32] {
        switch self {
        case .front: [0xFFE196, 0xFFA52C, 0xCE5915]
        case .middle: [0xFFCB68, 0xF28B1C, 0xAD4212]
        case .back: [0xFFAE38, 0xD96515, 0x853D22]
        }
    }

    private var fold: Path {
        var path = Path()
        func curve(_ end: (CGFloat, CGFloat), _ first: (CGFloat, CGFloat), _ second: (CGFloat, CGFloat)) {
            path.addCurve(
                to: CGPoint(x: end.0, y: end.1), control1: CGPoint(x: first.0, y: first.1),
                control2: CGPoint(x: second.0, y: second.1))
        }
        switch self {
        case .front:
            path.move(to: CGPoint(x: 512, y: 298))
            curve((605, 309), (543, 298), (579, 304))
            curve((653, 400), (648, 317), (654, 348))
            curve((599, 637), (651, 474), (625, 586))
            curve((512, 680), (579, 674), (554, 680))
            curve((425, 637), (470, 680), (445, 674))
            curve((371, 400), (399, 586), (373, 474))
            curve((419, 309), (370, 348), (376, 317))
            curve((512, 298), (445, 304), (481, 298))
        case .middle:
            path.move(to: CGPoint(x: 400, y: 333))
            curve((227, 416), (328, 354), (253, 392))
            curve((209, 497), (209, 432), (204, 454))
            curve((304, 665), (217, 570), (261, 647))
            curve((345, 670), (318, 672), (329, 673))
            curve((465, 648), (384, 664), (423, 655))
            curve((400, 333), (447, 548), (426, 437))
        case .back:
            path.move(to: CGPoint(x: 230, y: 437))
            curve((103, 588), (190, 475), (135, 545))
            curve((168, 690), (53, 657), (115, 714))
            curve((315, 652), (212, 669), (263, 661))
            curve((230, 437), (299, 572), (268, 490))
        }
        path.closeSubpath()
        if self != .front {
            let mirror = CGAffineTransform(translationX: 1024, y: 0).scaledBy(x: -1, y: 1)
            path.addPath(path, transform: mirror)
        }
        return path
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}
