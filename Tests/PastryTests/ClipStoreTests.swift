import Foundation
import Testing

@testable import Pastry

@MainActor
@Suite("Clipboard history")
struct ClipStoreTests {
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

    @Test("Newest copies come first")
    func order() {
        let store = makeStore()
        store.add(text("one"))
        store.add(text("two"))
        #expect(store.clips.map(\.text) == ["two", "one"])
    }

    @Test("Copying the same thing again moves it to the front instead of duplicating it")
    func dedupe() {
        let store = makeStore()
        store.add(text("one"))
        store.add(text("two"))
        store.add(text("one"))
        #expect(store.clips.map(\.text) == ["one", "two"])
    }

    @Test("Delete can be undone in place")
    func deleteAndRestore() {
        let store = makeStore()
        for s in ["c", "b", "a"] { store.add(text(s)) }
        let middle = store.clips[1].id
        let removed = store.delete([middle])
        #expect(store.clips.map(\.text) == ["a", "c"])
        store.restore(removed)
        #expect(store.clips.map(\.text) == ["a", "b", "c"])
    }

    @Test("History limit drops the oldest unpinned items but keeps pinned ones")
    func limitKeepsPins() {
        let store = makeStore()
        let board = store.createPinboard(name: "Keep")
        store.add(text("old pinned"))
        store.togglePin([store.clips[0].id], board: board.id)
        store.maxItems = 2
        for s in ["a", "b", "c"] { store.add(text(s)) }
        #expect(store.clips.map(\.text) == ["c", "b", "old pinned"])
    }

    @Test("Retention removes old unpinned items")
    func retention() {
        let store = makeStore()
        store.replaceAll([text("new", minutesAgo: 5), text("old", minutesAgo: 60 * 24 * 10)], pinboards: [])
        store.prune(olderThan: Date().addingTimeInterval(-7 * 86_400))
        #expect(store.clips.map(\.text) == ["new"])
    }

    @Test("Pictures can be forgotten sooner than everything else, but kept ones stay")
    func pictureRetention() {
        let store = makeStore()
        var oldPicture = Clip(kind: .image)
        oldPicture.imageName = "old.png"
        oldPicture.date = Date().addingTimeInterval(-3 * 86_400)
        var keptPicture = oldPicture
        keptPicture.id = UUID()
        keptPicture.keyword = "logo"
        store.replaceAll([text("old text", minutesAgo: 60 * 24 * 3), oldPicture, keptPicture], pinboards: [])
        let week = Date().addingTimeInterval(-7 * 86_400)
        let twoDays = Date().addingTimeInterval(-2 * 86_400)
        store.prune(olderThan: week, imagesOlderThan: twoDays)
        #expect(store.clips.count == 2)
        #expect(store.clips.contains { $0.text == "old text" })
        #expect(store.clips.contains { $0.keyword == "logo" })
    }

    @Test("Pinning toggles, and deleting a pinboard unpins its items")
    func pinboards() {
        let store = makeStore()
        store.add(text("note"))
        let id = store.clips[0].id
        let board = store.createPinboard(name: "Notes")
        store.togglePin([id], board: board.id)
        #expect(store.clip(id)?.pins == [board.id])
        store.togglePin([id], board: board.id)
        #expect(store.clip(id)?.pins.isEmpty == true)
        store.togglePin([id], board: board.id)
        store.deletePinboard(board.id)
        #expect(store.clip(id)?.pins.isEmpty == true)
        #expect(store.pinboards.isEmpty)
    }

    @Test("Clear history keeps pinned items")
    func clear() {
        let store = makeStore()
        store.add(text("a"))
        store.add(text("b"))
        let board = store.createPinboard(name: "Keep")
        store.togglePin([store.clips[1].id], board: board.id)
        store.clearHistory()
        #expect(store.clips.map(\.text) == ["a"])
    }

    @Test("History survives a relaunch")
    func persistence() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pastry-tests-\(UUID().uuidString)")
        let store = ClipStore(directory: dir)
        store.add(text("saved"))
        store.flush(wait: true)  // normally saves are debounced
        let reopened = ClipStore(directory: dir)
        #expect(reopened.clips.map(\.text) == ["saved"])
    }
}
