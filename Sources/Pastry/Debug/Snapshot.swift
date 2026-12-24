import AppKit
import SwiftUI

/// Renders the strip with sample data, so the UI can be checked without a screen.
///
///     Pastry --snapshot out.png [--dark] [--search | --compact | --multiple]
///
/// Snapshot tests use `render(_:dark:)` directly.
@MainActor
enum Snapshot {
    enum Scene: String, CaseIterable {
        /// Full history with the third card selected.
        case history
        /// A Link filter chip plus typed text, showing date suggestions.
        case search
        /// History with compact cards.
        case compact
        case multiple, suggested, suggestionTip
    }

    static func run(arguments: [String]) {
        guard let i = arguments.firstIndex(of: "--snapshot"), i + 1 < arguments.count else {
            print("usage: Pastry --snapshot <out.png> [--dark] [--search | --compact | --multiple]")
            return
        }
        let output = URL(fileURLWithPath: arguments[i + 1])
        let scene: Scene =
            arguments.contains("--multiple")
            ? .multiple
            : arguments.contains("--search") ? .search : arguments.contains("--compact") ? .compact : .history
        guard
            let image = render(
                arguments.contains("--suggestion-tip")
                    ? .suggestionTip : arguments.contains("--suggested") ? .suggested : scene,
                dark: arguments.contains("--dark")),
            let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        else {
            print("snapshot: render failed")
            return
        }
        do {
            try png.write(to: output)
            print("snapshot: wrote \(output.path)")
        } catch {
            print("snapshot: \(error.localizedDescription)")
        }
    }

    static func render(_ scene: Scene, dark: Bool) -> CGImage? {
        let store = SampleData.makeStore()
        let model = StripModel(store: store)
        model.prepareForShow(targetApp: scene == .suggested || scene == .suggestionTip ? "Xcode" : "Mail")
        switch scene {
        case .search:
            model.tokens = [.kind(.link)]
            model.query = "L"
        case .suggested, .suggestionTip:
            model.claimSuggestionTip = { scene == .suggestionTip }
            model.targetBundleID = "com.apple.dt.Xcode"
            model.tab = .suggested
        case .multiple:
            model.selection = store.clips.dropFirst().prefix(2).map(\.id)
        case .history, .compact:
            if store.clips.count > 2 { model.selection = [store.clips[2].id] }
        }
        model.compact = scene == .compact

        let view = StripView(model: model)
            .frame(width: 1720, height: StripLayout.panelHeight(compact: model.compact))
            .background(dark ? Color(white: 0.13) : Color(red: 0.925, green: 0.925, blue: 0.94))
            .environment(\.snapshotMode, true)
            .environment(\.colorScheme, dark ? .dark : .light)

        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        // ImageRenderer returns 16-bit extended-range pixels; flatten to plain 8-bit sRGB so viewers show true colors.
        guard let raw = renderer.cgImage,
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let ctx = CGContext(
                data: nil, width: raw.width, height: raw.height, bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        ctx.draw(raw, in: CGRect(x: 0, y: 0, width: raw.width, height: raw.height))
        return ctx.makeImage()
    }
}
