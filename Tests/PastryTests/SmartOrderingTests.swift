import Foundation
import Testing

@testable import Pastry

@MainActor
@Suite("Suggested clips")
struct SmartOrderingTests {
    private func text(_ s: String, from app: String? = nil, pastedInto: [String]? = nil) -> Clip {
        var clip = Clip(kind: .text)
        clip.text = s
        clip.sourceBundleID = app
        clip.pastedInto = pastedInto
        return clip
    }

    let code = "func greet() {\n    let name = \"x\"\n    print(name)\n}"

    @Test("Pasted-here, code-in-editor, and same-app clips move up")
    func ordersByFit() {
        let clips = [
            text("newest note"),
            text("plain old note"),
            text("from xcode", from: "com.apple.dt.Xcode"),
            text(code),
            text("pasted here before", pastedInto: ["com.apple.dt.Xcode"]),
        ]
        let ordered = SmartOrdering.candidates(clips, app: "com.apple.dt.Xcode", ignored: []).compactMap(\.text)
        #expect(ordered == ["pasted here before", code, "from xcode", "newest note", "plain old note"])
    }

    @Test("Unknown apps and ties keep newest-first order")
    func stableForUnknownApps() {
        let clips = (0..<5).map { text("clip \($0)") }
        #expect(SmartOrdering.candidates(clips, app: "com.example.unknown", ignored: []).map(\.id) == clips.map(\.id))
        #expect(SmartOrdering.candidates(clips, app: nil, ignored: []).map(\.id) == clips.map(\.id))
    }

    @Test("Only recent clips enter the candidate pool")
    func onlyWithinWindow() {
        var clips = (0..<(SmartOrdering.window + 5)).map { text("clip \($0)") }
        clips[SmartOrdering.window + 2].pastedInto = ["com.apple.Notes"]
        let ordered = SmartOrdering.candidates(clips, app: "com.apple.Notes", ignored: [])
        #expect(ordered.map(\.id) == clips.prefix(20).map(\.id))
    }

    @Test("Pasting records the target app, keeping the last five")
    func recordsPastes() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pastry-tests-\(UUID().uuidString)")
        let store = ClipStore(directory: dir, persists: false)
        store.add(text("a"))
        let id = store.clips[0].id
        for app in ["a", "b", "c", "d", "e", "f", "b"] { store.recordPaste([id], into: app) }
        #expect(store.clip(id)?.pastedInto == ["c", "d", "e", "f", "b"])
    }

    @Test func suggestedLeavesHistoryAlone() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pastry-tests-\(UUID().uuidString)")
        let store = ClipStore(directory: dir, persists: false)
        let all = (0..<9).map { text("note \($0)") } + [text("used before", pastedInto: ["com.apple.Notes"])]
        store.replaceAll(all, pinboards: [])
        let model = StripModel(store: store)
        model.targetBundleID = "com.apple.Notes"
        model.switchTab(1)
        #expect(model.tab == .suggested)
        #expect(model.results.count == 5)
        #expect(model.selectedClips.first?.text == "used before")
        model.query = "note 8"
        #expect(model.results.map(\.text) == ["note 8"])
        model.endSession()
        model.prepareForShow(targetApp: "Notes")
        #expect(model.tab == .history)
        #expect(model.results == all)
        #expect(model.selectedClips == [all[0]])
    }

    @Test func sensitiveInputsAreExcluded() {
        var temporary = text("old")
        temporary.expiresAt = Date.distantFuture
        var image = Clip(kind: .image)
        image.recognizedText = ""
        image.sensitiveImage = true
        var link = text("safe looking label")
        link.sourceURL = "https://example.com/?token=syntheticValue123"
        let clips = [
            text("safe"), text("ignored", from: "private"), temporary, image, link,
            Clip(kind: .image), text("-----BEGIN OPENSSH PRIVATE KEY-----"), text("Tr0ub4dor&3x"),
        ]
        #expect(SmartOrdering.candidates(clips, app: nil, ignored: ["private"]) == [clips[0]])
        #expect(SmartOrdering.candidates(clips, app: "private", ignored: ["private"]).isEmpty)
    }

    @Test func modelCannotInventDuplicateOrRemoveClips() {
        let ids = [UUID(), UUID(), UUID()]
        #expect(SmartOrdering.prioritizing([2, 2, 100, -1], in: ids) == [ids[2], ids[0], ids[1]])
        #expect(SmartOrdering.prioritizing([], in: ids) == ids)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["PASTRY_TEST_LANGUAGE_MODELS"] == "1"))
    func onDeviceSearch() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pastry-tests-\(UUID().uuidString)")
        let store = ClipStore(directory: dir, persists: false)
        let exact = text("flight booking")
        let related = text("booking a flight")
        var secret = text("booking a flight", from: "private")
        secret.keyword = "private"
        let board = Pinboard(name: "Travel", colorIndex: 1)
        store.replaceAll([exact, related, secret], pinboards: [board])
        store.togglePin([exact.id], board: board.id)
        let model = StripModel(store: store)
        model.semanticSearch = true
        model.excludedApps = ["private"]
        model.query = "flight booking"
        #expect(model.results.map(\.id) == [exact.id])
        for _ in 0..<100 where model.findingRelated { try await Task.sleep(for: .milliseconds(50)) }
        #expect(model.results.map(\.id) == [exact.id, related.id])
        #expect(model.selection == [exact.id])
        model.tab = .pinboard(board.id)
        for _ in 0..<100 where model.findingRelated { try await Task.sleep(for: .milliseconds(50)) }
        #expect(model.results.map(\.id) == [exact.id])
    }

    @Test func semanticSimilarity() {
        #expect(SemanticSearch.similarity([1, 0], [2, 0]) == 1)
        #expect(SemanticSearch.similarity([1, 0], [0, 1]) == 0)
        #expect(SemanticSearch.similarity([0, 0], [0, 1]) == 0)
    }

    @Test func cancelPendingSearchOnNavigationAndDismissal() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pastry-tests-\(UUID().uuidString)")
        let store = ClipStore(directory: dir, persists: false)
        store.replaceAll([text("travel itinerary"), text("travel booking")], pinboards: [])
        let model = StripModel(store: store)
        model.semanticSearch = true
        model.query = "travel"
        model.move(1, extend: false)
        #expect(!model.findingRelated)
        #expect(model.selectedClips.first?.text == "travel booking")
        model.query = "itinerary"
        model.endSession()
        #expect(!model.findingRelated)
    }
}
