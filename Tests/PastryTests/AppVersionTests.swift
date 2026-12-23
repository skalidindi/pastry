import Testing

@testable import Pastry

@Suite("App version")
struct AppVersionTests {
    @Test("The version shows its build number")
    func display() {
        #expect(AppVersion(release: "0.1.0", build: "142").display == "Version 0.1.0 (142)")
        #expect(AppVersion(release: "dev", build: nil).display == "Version dev")
    }
}
