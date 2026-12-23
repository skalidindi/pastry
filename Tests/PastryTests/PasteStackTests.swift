import CoreGraphics
import Testing

@testable import Pastry

@Suite("Paste stack")
struct PasteStackTests {
    private func clip(_ text: String) -> Clip {
        var clip = Clip(kind: .text)
        clip.text = text
        return clip
    }

    @Test("Items paste one after another, in order, then the stack ends")
    func order() {
        var stack = PasteStack(items: [clip("A"), clip("B"), clip("C")])
        #expect(stack.current?.text == "A")
        #expect(stack.remaining == 3)
        let second = stack.advance()
        let third = stack.advance()
        #expect(second?.text == "B")
        #expect(third?.text == "C")
        #expect(stack.remaining == 1)
        let afterLast = stack.advance()
        #expect(afterLast == nil)
        #expect(stack.remaining == 0)
    }

    @Test("Copying into an empty stack makes that copy the next paste")
    func startEmpty() {
        var stack = PasteStack()
        #expect(stack.current == nil)
        let firstBecameCurrent = stack.append(clip("A"))
        let secondBecameCurrent = stack.append(clip("B"))
        #expect(firstBecameCurrent)
        #expect(!secondBecameCurrent)
        #expect(stack.current?.text == "A")
        #expect(stack.upcoming.map(\.text) == ["A", "B"])
    }

    @Test("Copying after everything was pasted starts the stack again from the new copy")
    func appendAfterFinishing() {
        var stack = PasteStack(items: [clip("A")])
        let next = stack.advance()
        let becameCurrent = stack.append(clip("B"))
        #expect(next == nil)
        #expect(becameCurrent)
        #expect(stack.current?.text == "B")
    }

    @Test(
        "Only ⌘V counts as a paste",
        arguments: [
            (9, CGEventFlags.maskCommand, true),
            (9, CGEventFlags([.maskCommand, .maskShift, .maskAlternate]), true),  // paste and match style
            (9, CGEventFlags(), false),  // plain V
            (9, CGEventFlags([.maskCommand, .maskControl]), false),
            (8, CGEventFlags.maskCommand, false),  // ⌘C
        ])
    func pasteKeys(keyCode: Int64, flags: CGEventFlags, isPaste: Bool) {
        #expect(PasteStackKeys.isPaste(keyCode: keyCode, flags: flags) == isPaste)
    }
}
