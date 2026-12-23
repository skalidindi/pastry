import Foundation
import Testing

@testable import Pastry

@MainActor
@Suite("Forget quickly")
struct ExpiryTests {
    private func makeStore() -> ClipStore {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pastry-tests-\(UUID().uuidString)")
        return ClipStore(directory: dir, persists: false)
    }

    private func text(_ s: String, expiresAt: Date? = nil) -> Clip {
        var clip = Clip(kind: .text)
        clip.text = s
        clip.expiresAt = expiresAt
        return clip
    }

    @Test("Copies expire only when a forget-quickly app was in front")
    func expiryFromApps() {
        let now = Date(timeIntervalSince1970: 1000)
        let bank: Set = ["com.bank.app"]
        #expect(CapturePolicy.expiry(apps: ["com.apple.Notes"], expiring: bank, after: 60, now: now) == nil)
        #expect(
            CapturePolicy.expiry(apps: ["com.apple.Notes", "com.bank.app"], expiring: bank, after: 60, now: now)
                == now.addingTimeInterval(60))
    }

    @Test("Expired copies are removed; pinned or keyworded ones stay")
    func removesExpired() {
        let store = makeStore()
        let past = Date().addingTimeInterval(-1)
        store.add(text("code 123456", expiresAt: past))
        store.add(text("later", expiresAt: Date().addingTimeInterval(600)))
        store.add(text("pinned", expiresAt: past))
        store.add(text("keyword", expiresAt: past))
        store.add(text("normal"))
        let board = store.createPinboard(name: "Keep")
        let pinned = store.clips.first { $0.text == "pinned" }!.id
        store.togglePin([pinned], board: board.id)
        store.setKeyword(store.clips.first { $0.text == "keyword" }!.id, "kw")

        let removed = store.removeExpired()
        #expect(removed.map(\.text) == ["code 123456"])
        #expect(Set(store.clips.compactMap(\.text)) == ["later", "pinned", "keyword", "normal"])
    }

    @Test("Copying the same thing again uses the latest copy's expiry")
    func recopyUpdatesExpiry() {
        let store = makeStore()
        store.add(text("shared", expiresAt: Date().addingTimeInterval(-1)))
        store.add(text("shared"))
        #expect(store.removeExpired().isEmpty)
        #expect(store.clips.count == 1)
    }
}
