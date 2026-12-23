import Foundation
import Testing

@testable import Pastry

@MainActor
@Suite("Import and export")
struct HistoryArchiveTests {
    private func makeStore() -> ClipStore {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pastry-tests-\(UUID().uuidString)")
        return ClipStore(directory: dir, persists: false)
    }

    private func text(_ s: String, minutesAgo: Double = 0) -> Clip {
        var clip = Clip(kind: .text)
        clip.text = s
        clip.date = Date().addingTimeInterval(-minutesAgo * 60)
        return clip
    }

    @Test("Export then import restores clips, pinboards, keywords, and images on another Mac")
    func roundTrip() throws {
        let source = makeStore()
        source.add(text("older", minutesAgo: 10))
        source.add(text("newer"))
        let board = source.createPinboard(name: "Work")
        source.togglePin([source.clips[1].id], board: board.id)
        source.setKeyword(source.clips[0].id, "nw")
        var image = Clip(kind: .image)
        image.imageName = "abc.png"
        image.date = Date().addingTimeInterval(-3600)
        try Data([1, 2, 3]).write(to: source.imagesDirectory.appendingPathComponent("abc.png"))
        source.add(image)

        let data = try source.exportArchive().encoded()
        let target = makeStore()
        let added = target.importArchive(try HistoryArchive.decode(data))

        #expect(added == 3)
        #expect(target.clips.compactMap(\.text) == ["newer", "older"])
        #expect(target.clips.last?.kind == .image)
        #expect(target.pinboards.map(\.name) == ["Work"])
        #expect(target.clips.first { $0.text == "older" }?.pins == [board.id])
        #expect(target.clips.first { $0.text == "newer" }?.keyword == "nw")
        let copied = try Data(contentsOf: target.imagesDirectory.appendingPathComponent("abc.png"))
        #expect(copied == Data([1, 2, 3]))
    }

    @Test("Importing twice adds nothing new and merges pins into existing clips")
    func mergesDuplicates() throws {
        let source = makeStore()
        source.add(text("shared"))
        let board = source.createPinboard(name: "Keep")
        source.togglePin([source.clips[0].id], board: board.id)
        let archive = source.exportArchive()

        let target = makeStore()
        target.add(text("shared"))
        #expect(target.importArchive(archive) == 0)
        #expect(target.importArchive(archive) == 0)
        #expect(target.clips.count == 1)
        #expect(target.clips[0].pins == [board.id])
        #expect(target.pinboards.count == 1)
    }

    @Test("Copies waiting to be forgotten are not exported")
    func skipsExpiring() {
        let store = makeStore()
        var code = text("123456")
        code.expiresAt = Date().addingTimeInterval(60)
        store.add(code)
        store.add(text("normal"))
        #expect(store.exportArchive().clips.compactMap(\.text) == ["normal"])
    }

    @Test("Rejects files that aren't exports, or come from a newer version")
    func rejectsBadFiles() throws {
        #expect(throws: HistoryArchive.ImportError.self) { try HistoryArchive.decode(Data("{}".utf8)) }
        var future = HistoryArchive(clips: [], pinboards: [], images: [:])
        future.version = HistoryArchive.currentVersion + 1
        let data = try future.encoded()
        #expect(throws: HistoryArchive.ImportError.self) { try HistoryArchive.decode(data) }
    }

    @Test("Image names can't escape the images folder")
    func ignoresUnsafeImageNames() throws {
        let target = makeStore()
        let archive = HistoryArchive(
            clips: [], pinboards: [], images: ["../evil.json": Data([0]), ".hidden": Data([0])])
        target.importArchive(archive)
        let parent = target.imagesDirectory.deletingLastPathComponent()
        #expect(!FileManager.default.fileExists(atPath: parent.appendingPathComponent("evil.json").path))
        #expect(!FileManager.default.fileExists(atPath: target.imagesDirectory.appendingPathComponent(".hidden").path))
    }
}
