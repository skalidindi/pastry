import Testing

@testable import Pastry

@Suite("Setup tour")
struct OnboardingTests {
    @Test("Steps run welcome, access, shortcut, try it, with no step before or after")
    func order() {
        #expect(OnboardingStep.welcome.previous == nil)
        #expect(OnboardingStep.welcome.next == .access)
        #expect(OnboardingStep.access.next == .shortcut)
        #expect(OnboardingStep.shortcut.next == .tryIt)
        #expect(OnboardingStep.tryIt.next == nil)
        #expect(OnboardingStep.tryIt.previous == .shortcut)
    }
}
