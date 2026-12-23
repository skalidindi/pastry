// Renders Pastry's app icon.
//
//     swift run IconRenderer <output-dir>
//
// Writes to <output-dir>:
// - AppIcon.icon: the Icon Composer document, one group per element. This is the source of truth; open it in
//   Icon Composer (inside Xcode) to preview Default, Dark, Clear, and Tinted.
// - AppIcon.icns: every size as macOS 26 renders the document, for macOS 14-15. Made with Apple's ictool.
// - AppIcon-1024.png: the same rendering at full size, for the README.
//
// Builds also compile AppIcon.icon with actool into Assets.car, which macOS 26+ renders live.
import AppKit
import SwiftUI

let outputDir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "Resources")
let ictool = "/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"

/// The Icon Composer document. Apple doesn't publish this schema; keys follow files saved by Icon Composer.
/// Groups are listed front to back.
func iconJSON() -> String {
    let groups = IconLayer.allCases.map { layer in
        """
            {
              "name" : "\(layer.rawValue)",
              "layers" : [ { "name" : "\(layer.rawValue)", "image-name" : "\(layer.rawValue).png", "glass" : true } ],
              "shadow" : { "kind" : "neutral", "opacity" : 0.5 },
              "specular" : true,
              "translucency" : { "enabled" : true, "value" : 0.2 }
            }
        """
    }
    return """
        {
          "fill" : {
            "linear-gradient" : [ "srgb:1.00000,0.98500,0.94000,1.00000", "srgb:0.96000,0.85500,0.73000,1.00000" ],
            "orientation" : { "start" : { "x" : 0.5, "y" : 0 }, "stop" : { "x" : 0.5, "y" : 1 } }
          },
          "groups" : [
        \(groups.joined(separator: ",\n"))
          ],
          "supported-platforms" : { "squares" : [ "macOS" ] }
        }

        """
}

@MainActor
func renderPNG(_ view: some View) -> Data? {
    let renderer = ImageRenderer(content: view)
    renderer.scale = 1
    guard let raw = renderer.cgImage,
        let space = CGColorSpace(name: CGColorSpace.sRGB),
        let ctx = CGContext(
            data: nil, width: raw.width, height: raw.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    ctx.draw(raw, in: CGRect(x: 0, y: 0, width: raw.width, height: raw.height))
    guard let image = ctx.makeImage() else { return nil }
    return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
}

func run(_ path: String, _ arguments: [String]) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = arguments
    process.standardOutput = FileHandle.nullDevice
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { fail("\(path) failed") }
}

/// ictool fills the whole canvas, but macOS 14-15 icons sit in an 824-of-1024 square with a margin around it.
func addClassicMargin(_ file: URL) throws {
    guard let source = NSImage(contentsOf: file)?.cgImage(forProposedRect: nil, context: nil, hints: nil),
        let space = CGColorSpace(name: CGColorSpace.sRGB),
        let ctx = CGContext(
            data: nil, width: source.width, height: source.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { fail("could not read \(file.lastPathComponent)") }
    let size = CGFloat(source.width)
    let inset = size * 100 / 1024
    ctx.interpolationQuality = .high
    ctx.draw(source, in: CGRect(x: inset, y: inset, width: size - 2 * inset, height: size - 2 * inset))
    guard let image = ctx.makeImage(),
        let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { fail("could not write \(file.lastPathComponent)") }
    try png.write(to: file)
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("IconRenderer: \(message)\n".utf8))
    exit(1)
}

MainActor.assumeIsolated {
    do {
        let document = outputDir.appendingPathComponent("AppIcon.icon", isDirectory: true)
        let assets = document.appendingPathComponent("Assets", isDirectory: true)
        try? FileManager.default.removeItem(at: document)
        try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        for layer in IconLayer.allCases {
            guard let png = renderPNG(layer.view) else { fail("render \(layer.rawValue) failed") }
            try png.write(to: assets.appendingPathComponent("\(layer.rawValue).png"))
        }
        try Data(iconJSON().utf8).write(to: document.appendingPathComponent("icon.json"))

        func export(_ file: URL, points: Int, scale: Int) throws {
            try run(
                ictool,
                [
                    document.path, "--export-image", "--output-file", file.path, "--platform", "macOS",
                    "--rendition", "Default", "--width", "\(points)", "--height", "\(points)", "--scale", "\(scale)",
                ])
        }
        try export(outputDir.appendingPathComponent("AppIcon-1024.png"), points: 1024, scale: 1)

        let iconset = outputDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
        try? FileManager.default.removeItem(at: iconset)
        try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
        for points in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
                let file = iconset.appendingPathComponent(name)
                try export(file, points: points, scale: scale)
                try addClassicMargin(file)
            }
        }
        try run(
            "/usr/bin/iconutil",
            ["-c", "icns", iconset.path, "-o", outputDir.appendingPathComponent("AppIcon.icns").path])
        try FileManager.default.removeItem(at: iconset)
        print("IconRenderer: wrote AppIcon.icon, AppIcon.icns, and AppIcon-1024.png to \(outputDir.path)")
    } catch {
        fail(error.localizedDescription)
    }
}
