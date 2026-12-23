import Testing

@testable import Pastry

@MainActor
struct KeycapTests {
    @Test func groupsKeys() {
        #expect(Keycap.parts("⇧⌘V") == ["⇧", "⌘", "V"])
        #expect(Keycap.parts("⌃⌥Space") == ["⌃", "⌥", "Space"])
        #expect(Keycap.parts("F12") == ["F12"])
        #expect(Keycap.parts("⌘⇥") == ["⌘", "⇥"])
        #expect(Keycap.parts("⌥⇧") == ["⌥", "⇧"])
    }
}
