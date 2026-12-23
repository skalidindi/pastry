import AppKit
import Foundation
import Testing

@testable import Pastry

@MainActor
@Suite("Storage location")
struct StorageLocationTests {
    private func tempDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("pastry-store-\(UUID().uuidString)")
    }

    private func textClip(_ text: String) -> Clip {
        var clip = Clip(kind: .text)
        clip.text = text
        return clip
    }

    @Test("Moving copies history and images, keeps the old files, and saves to the new folder")
    func copiesToNewFolder() throws {
        let old = tempDirectory()
        let new = tempDirectory()
        let store = ClipStore(directory: old)
        store.add(textClip("hello"))
        let image = store.storeImage(Data([1, 2, 3]))
        try store.relocate(to: new)

        #expect(store.directory == new)
        #expect(ClipStore.hasHistory(in: new))
        #expect(FileManager.default.fileExists(atPath: new.appendingPathComponent("images/\(image)").path))
        #expect(FileManager.default.fileExists(atPath: old.appendingPathComponent("images/\(image)").path))
        #expect(ClipStore(directory: new).clips.map(\.text) == ["hello"])
    }

    @Test("A folder that already has a history is merged with this one, not replaced")
    func mergesWithExisting() throws {
        let shared = tempDirectory()
        let theirs = ClipStore(directory: tempDirectory())
        theirs.add(textClip("from elsewhere"))
        theirs.add(textClip("both"))
        try theirs.relocate(to: shared)

        let ours = ClipStore(directory: tempDirectory())
        ours.add(textClip("local"))
        ours.add(textClip("both"))
        try ours.relocate(to: shared)
        #expect(Set(ours.clips.compactMap(\.text)) == ["from elsewhere", "both", "local"])
        #expect(ours.clips.count == 3)
        #expect(ClipStore(directory: shared).clips.count == 3)
    }

    @Test("Copies waiting to be forgotten keep their expiry")
    func keepsExpiry() throws {
        let ours = ClipStore(directory: tempDirectory())
        var secret = textClip("code 123456")
        secret.expiresAt = Date().addingTimeInterval(60)
        ours.add(secret)
        try ours.relocate(to: tempDirectory())
        #expect(ours.clips.first?.expiresAt != nil)
    }
}

@MainActor
@Suite("Image optimizing")
struct ImageOptimizingTests {
    /// A large noisy-ish PNG that HEIC compresses well.
    private func samplePNG() throws -> Data {
        let size = 600
        let rep = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
                hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        for x in 0..<size {
            for y in 0..<size {
                let v = CGFloat((x * 7 + y * 3) % 255) / 255
                rep.setColor(
                    NSColor(calibratedRed: v, green: 1 - v, blue: CGFloat(x) / CGFloat(size), alpha: 1), atX: x, y: y)
            }
        }
        return try #require(rep.representation(using: .png, properties: [:]))
    }

    private func newStore() -> ClipStore {
        ClipStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("pastry-img-\(UUID())"))
    }

    @Test("Off, images stay PNG; on, they're saved as smaller HEIC")
    func storesAsHEIC() throws {
        let png = try samplePNG()
        let store = newStore()
        let plain = store.storeImage(png)
        #expect(plain.hasSuffix(".png"))

        let other = newStore()
        other.optimizeImages = true
        let name = other.storeImage(png)
        #expect(name.hasSuffix(".heic"))
        let size = try #require(try? Data(contentsOf: other.imagesDirectory.appendingPathComponent(name)).count)
        #expect(size < png.count)
        #expect(other.storeImage(png) == name)  // Same image, same file.
    }

    @Test("Existing PNGs are converted and clips follow, and a clip's content key doesn't change")
    func convertsExisting() async throws {
        let png = try samplePNG()
        let store = newStore()
        var clip = Clip(kind: .image)
        clip.imageName = store.storeImage(png)
        let before = clip.contentKey
        store.add(clip)

        let saved = await store.optimizeStoredImages()
        #expect(saved > 0)
        let updated = try #require(store.clips.first)
        #expect(updated.imageName?.hasSuffix(".heic") == true)
        #expect(updated.contentKey == before)
        #expect(
            !FileManager.default.fileExists(atPath: store.imagesDirectory.appendingPathComponent(clip.imageName!).path))
    }
}
