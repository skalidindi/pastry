import AppKit
import SnapshotTesting
import Testing

@testable import Pastry

/// Pixel snapshots of the strip, rendered with sample data.
///
/// They depend on this Mac's installed apps and wallpapers, so CI renders them as artifacts instead of comparing.
/// Re-record after an intended UI change with: `make snapshots-record`.
@MainActor
@Suite(
    "Strip snapshots",
    .snapshots(record: ProcessInfo.processInfo.environment["SNAPSHOT_RECORD"] == "1" ? .all : .missing),
    .enabled(if: ProcessInfo.processInfo.environment["CI"] == nil, "Snapshots depend on the local Mac's apps"))
struct SnapshotTests {
    @Test(arguments: Snapshot.Scene.allCases, [false, true])
    func strip(scene: Snapshot.Scene, dark: Bool) throws {
        let image = try #require(Snapshot.render(scene, dark: dark))
        let nsImage = NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
        assertSnapshot(
            of: nsImage, as: .image(precision: 0.99, perceptualPrecision: 0.98),
            named: "\(scene.rawValue)-\(dark ? "dark" : "light")")
    }
}
