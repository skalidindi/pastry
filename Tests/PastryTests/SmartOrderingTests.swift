import Foundation
import Testing

@testable import Pastry

@MainActor
@Suite("Smart ordering")
struct SmartOrderingTests {
    private func text(_ s: String, from app: String? = nil, pastedInto: [String]? = nil) -> Clip {
        var clip = Clip(kind: .text)
        clip.text = s
        clip.sourceBundleID = app
        clip.pastedInto = pastedInto
        return clip
    }

    let code = "func greet() {\n    let name = \"x\"\n    print(name)\n}"

    @Test("Newest stays first; pasted-here, code-in-editor, and same-app clips move up")
    func ordersByFit() {
        let clips = [
            text("newest note"),
            text("plain old note"),
            text("from xcode", from: "com.apple.dt.Xcode"),
            text(code),
            text("pasted here before", pastedInto: ["com.apple.dt.Xcode"]),
        ]
        let ordered = SmartOrdering.order(clips, app: "com.apple.dt.Xcode").compactMap(\.text)
        #expect(ordered == ["newest note", "pasted here before", code, "from xcode", "plain old note"])
    }

    @Test("Unknown apps and ties keep newest-first order")
    func stableForUnknownApps() {
        let clips = (0..<5).map { text("clip \($0)") }
        #expect(SmartOrdering.order(clips, app: "com.example.unknown").map(\.id) == clips.map(\.id))
        #expect(SmartOrdering.order(clips, app: nil).map(\.id) == clips.map(\.id))
    }

    @Test("Only recent clips are reordered")
    func onlyWithinWindow() {
        var clips = (0..<(SmartOrdering.window + 5)).map { text("clip \($0)") }
        clips[SmartOrdering.window + 2].pastedInto = ["com.apple.Notes"]
        let ordered = SmartOrdering.order(clips, app: "com.apple.Notes")
        #expect(ordered.map(\.id) == clips.map(\.id))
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

    @Test("The strip uses smart ordering only when on and not searching")
    func modelAppliesOnlyWhenOn() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("pastry-tests-\(UUID().uuidString)")
        let store = ClipStore(directory: dir, persists: false)
        store.replaceAll([text("new"), text("mid"), text("old", pastedInto: ["com.apple.Notes"])], pinboards: [])
        let model = StripModel(store: store)
        model.targetBundleID = "com.apple.Notes"
        #expect(model.results.compactMap(\.text) == ["new", "mid", "old"])
        model.smartOrdering = true
        #expect(model.results.compactMap(\.text) == ["new", "old", "mid"])
        model.query = "d"
        #expect(model.results.compactMap(\.text) == ["mid", "old"])
    }
}
