import Foundation
import Testing

@testable import Pastry

@MainActor
@Suite("Search, filters, and selection")
struct StripModelTests {
    private func makeModel() -> StripModel {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pastry-tests-\(UUID().uuidString)")
        let store = ClipStore(directory: dir, persists: false)
        func clip(_ kind: ClipKind, _ text: String, app: String, daysAgo: Double) -> Clip {
            var c = Clip(kind: kind)
            c.text = text
            c.sourceBundleID = app
            c.date = Date().addingTimeInterval(-daysAgo * 86_400)
            return c
        }
        store.replaceAll(
            [
                clip(.text, "Meeting notes", app: "com.apple.Notes", daysAgo: 0),
                clip(.link, "https://apple.com", app: "com.apple.Safari", daysAgo: 2),
                clip(.color, "#FF0000", app: "com.figma.Desktop", daysAgo: 20),
                clip(.link, "https://swift.org", app: "com.apple.MobileSMS", daysAgo: 40),
            ], pinboards: [])
        let model = StripModel(store: store)
        model.prepareForShow(targetApp: "Test")
        return model
    }

    @Test func newShelfOpensWithoutOldSearch() throws {
        let model = makeModel()
        let id = try #require(model.selection.first)
        model.query = "apple"
        model.commitEditor(.newPinboard(pinning: [id]), text: "Travel")
        let shelf = try #require(model.store.pinboards.first)
        #expect(model.tab == .pinboard(shelf.id))
        #expect(!model.hasSearch)
        #expect(model.selection == [id])
    }

    @Test("Opening selects the newest item")
    func selectsFirst() {
        let model = makeModel()
        #expect(model.selectedClips.map(\.text) == ["Meeting notes"])
    }

    @Test("Collapsing a multi-selection keeps the last card")
    func collapse() {
        let model = makeModel()
        model.move(1, extend: true)
        model.move(1, extend: true)
        #expect(model.selection.count == 3)
        let last = model.selection.last
        model.collapseSelection()
        #expect(model.selection == [last].compactMap { $0 })
    }

    @Test("Typing searches text")
    func textSearch() {
        let model = makeModel()
        model.query = "swift"
        #expect(model.results.map(\.text) == ["https://swift.org"])
        #expect(model.selectedClips.map(\.text) == ["https://swift.org"])
    }

    @Test("Filter chips combine")
    func tokens() {
        let model = makeModel()
        model.apply(.kind(.link))
        #expect(model.results.count == 2)
        model.apply(.date(.lastWeek))
        #expect(model.results.map(\.text) == ["https://apple.com"])
        #expect(model.query.isEmpty)
    }

    @Test("Suggestions match types and dates by word prefix, and skip chips already applied")
    func suggestions() {
        let model = makeModel()
        model.query = "l"
        #expect(model.suggestions.contains(.kind(.link)))
        #expect(model.suggestions.contains(.date(.lastWeek)))
        #expect(model.suggestions.contains(.date(.lastMonth)))
        model.apply(.kind(.link))
        model.query = "l"
        #expect(!model.suggestions.contains(.kind(.link)))
        model.query = "week"
        #expect(model.suggestions == [.date(.lastWeek)])
    }

    @Test("Arrow keys move and clamp at the ends")
    func movement() {
        let model = makeModel()
        model.move(-1, extend: false)
        #expect(model.selectedClips.first?.text == "Meeting notes")
        model.move(1, extend: false)
        model.move(1, extend: false)
        #expect(model.selectedClips.map(\.text) == ["#FF0000"])
        model.selectEdge(first: false)
        model.move(1, extend: false)
        #expect(model.selectedClips.map(\.text) == ["https://swift.org"])
    }

    @Test("Shift-arrow extends a range from the anchor, and shrinks it going back")
    func extendSelection() {
        let model = makeModel()
        model.move(1, extend: true)
        model.move(1, extend: true)
        #expect(model.selection.count == 3)
        model.move(-1, extend: true)
        #expect(model.selection.count == 2)
    }

    @Test("Pinboard tabs show only pinned items")
    func pinboardTab() {
        let model = makeModel()
        let board = model.store.createPinboard(name: "Links")
        model.store.togglePin([model.store.clips[1].id], board: board.id)
        model.tab = .pinboard(board.id)
        #expect(model.results.map(\.text) == ["https://apple.com"])
        model.switchTab(1)
        #expect(model.tab == .history)
    }
}
