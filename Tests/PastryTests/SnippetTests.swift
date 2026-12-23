import Foundation
import Testing

@testable import Pastry

@MainActor
@Suite("Snippet keywords")
struct SnippetTests {
    private func makeStore(_ texts: [String]) -> ClipStore {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pastry-tests-\(UUID().uuidString)")
        let store = ClipStore(directory: dir, persists: false)
        store.replaceAll(
            texts.enumerated().map { index, text in
                var clip = Clip(kind: .text)
                clip.text = text
                clip.date = Date().addingTimeInterval(-Double(index) * 60)
                return clip
            }, pinboards: [])
        return store
    }

    @Test("Keywords are lowercased with spaces removed")
    func normalizes() {
        #expect(Clip.normalizeKeyword(" My Sig ") == "mysig")
        #expect(Clip.normalizeKeyword("  ") == nil)
    }

    @Test("A keyword belongs to one clip at a time, and empty removes it")
    func unique() throws {
        let store = makeStore(["first", "second"])
        let first = store.clips[0].id
        let second = store.clips[1].id
        store.setKeyword(first, "sig")
        store.setKeyword(second, "SIG")
        #expect(store.clip(first)?.keyword == nil)
        #expect(store.clip(second)?.keyword == "sig")
        store.setKeyword(second, "")
        #expect(store.clip(second)?.keyword == nil)
    }

    @Test("Typing the exact keyword puts that snippet first and selects it")
    func searchRanksKeywordFirst() {
        let store = makeStore(["design sig review", "other", "Best regards,\nSam"])
        let snippet = store.clips[2].id
        store.setKeyword(snippet, "sig")
        let model = StripModel(store: store)
        model.prepareForShow(targetApp: "Test")
        model.query = "si"
        #expect(model.results.first?.id != snippet)
        model.query = "sig"
        #expect(model.results.first?.id == snippet)
        #expect(model.selection == [snippet])
    }

    @Test("Clear History and pruning keep snippets")
    func keptLikePins() {
        let store = makeStore(["keep me", "old", "new"])
        let snippet = store.clips[0].id
        store.setKeyword(snippet, "keep")
        store.update(snippet) { $0.date = .distantPast }
        store.prune(olderThan: Date().addingTimeInterval(-3600))
        #expect(store.clip(snippet) != nil)
        store.clearHistory()
        #expect(store.clips.map(\.id) == [snippet])
    }
}
