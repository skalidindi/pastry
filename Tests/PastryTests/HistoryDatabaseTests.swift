import Foundation
import Testing

@testable import Pastry

@MainActor
@Suite("History database")
struct HistoryDatabaseTests {
    private func tempDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("pastry-db-\(UUID().uuidString)")
    }

    private func textClip(_ text: String) -> Clip {
        var clip = Clip(kind: .text)
        clip.text = text
        return clip
    }

    @Test("Changes are saved, and a new store reads them back, including rich text and shelves")
    func roundTrip() throws {
        let directory = tempDirectory()
        let store = ClipStore(directory: directory)
        var clip = textClip("hello")
        clip.rtf = Data([1, 2, 3])
        store.add(clip)
        store.add(textClip("world"))
        let board = store.createPinboard(name: "Trip")
        store.togglePin([clip.id], board: board.id)
        store.flush(wait: true)

        let reopened = ClipStore(directory: directory)
        #expect(reopened.clips.compactMap(\.text) == ["world", "hello"])
        #expect(reopened.clips.first { $0.text == "hello" }?.rtf == Data([1, 2, 3]))
        #expect(reopened.pinboards.map(\.name) == ["Trip"])
        #expect(reopened.clips.first { $0.text == "hello" }?.pins == [board.id])
    }

    @Test("Deleting and clearing remove rows")
    func deletes() throws {
        let directory = tempDirectory()
        let store = ClipStore(directory: directory)
        let a = textClip("a")
        store.add(a)
        store.add(textClip("b"))
        store.delete([a.id])
        store.flush(wait: true)
        #expect(ClipStore(directory: directory).clips.compactMap(\.text) == ["b"])
    }

    @Test("An older history.json is imported once and kept as a backup")
    func migratesLegacyJSON() throws {
        let directory = tempDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        struct Legacy: Encodable {
            var clips: [Clip]
            var pinboards: [Pinboard]
        }
        let data = try JSONEncoder().encode(
            Legacy(clips: [textClip("old")], pinboards: [Pinboard(name: "Old", colorIndex: 1)]))
        try data.write(to: directory.appendingPathComponent("history.json"))

        let store = ClipStore(directory: directory)
        #expect(store.clips.compactMap(\.text) == ["old"])
        #expect(store.pinboards.map(\.name) == ["Old"])
        #expect(!FileManager.default.fileExists(atPath: directory.appendingPathComponent("history.json").path))
        #expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent("history.json.bak").path))
        #expect(ClipStore(directory: directory).clips.compactMap(\.text) == ["old"])
    }
}
