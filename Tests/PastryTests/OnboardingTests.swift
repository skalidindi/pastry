import Foundation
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

    @MainActor
    @Test func tipWaitsForAvailabilityAndOnlyAppearsOnce() throws {
        let suite = "PastrySuggestionTest-\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = Preferences(defaults: defaults)
        #expect(!prefs.claimSuggestionTip(available: false))
        #expect(prefs.claimSuggestionTip(available: true))
        #expect(!prefs.contextualSuggestions)
        let relaunched = Preferences(defaults: defaults)
        #expect(!relaunched.claimSuggestionTip(available: true))
    }

    @MainActor
    @Test func explicitTourChoicePreventsPrompt() throws {
        let suite = "PastrySuggestionTest-\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = Preferences(defaults: defaults)
        prefs.contextualSuggestions = true
        #expect(!prefs.claimSuggestionTip(available: true))
        prefs.contextualSuggestions = false
        #expect(!Preferences(defaults: defaults).claimSuggestionTip(available: true))
    }

    @MainActor
    @Test(arguments: [true, false])
    func suggestionTipDoesNotChangeSelection(enable: Bool) {
        let store = SampleData.makeStore()
        let model = StripModel(store: store)
        var offers = 0
        var enabled = false
        model.claimSuggestionTip = {
            offers += 1
            return offers == 1
        }
        model.enableContextualSuggestions = { enabled = true }
        model.targetBundleID = "ignored"
        model.excludedApps = ["ignored"]
        model.tab = .suggested
        #expect(offers == 0)
        model.tab = .history
        model.targetBundleID = "com.apple.dt.Xcode"
        model.query = "notes"
        model.tab = .suggested
        #expect(offers == 0)
        model.clearSearch()
        #expect(model.showsSuggestionTip)
        let selection = model.selection
        #expect(!selection.isEmpty)
        model.respondToSuggestionTip(enable: enable)
        #expect(!model.showsSuggestionTip)
        #expect(enabled == enable)
        #expect(model.contextualSuggestions == enable)
        #expect(model.selection == selection)
        model.tab = .history
        model.tab = .suggested
        #expect(!model.showsSuggestionTip)
    }
}
