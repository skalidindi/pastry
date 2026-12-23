import Testing

@testable import Pastry

@Suite struct MergeSeparatorTests {
    let texts = ["  alpha\n", "", "beta", "gamma  "]

    @Test func joinsInOrderSkippingEmptyAndTrimming() {
        #expect(MergeSeparator.newLine.merge(texts) == "alpha\nbeta\ngamma")
        #expect(MergeSeparator.blankLine.merge(texts) == "alpha\n\nbeta\n\ngamma")
        #expect(MergeSeparator.space.merge(texts) == "alpha beta gamma")
        #expect(MergeSeparator.comma.merge(texts) == "alpha, beta, gamma")
        #expect(MergeSeparator.tab.merge(texts) == "alpha\tbeta\tgamma")
        #expect(MergeSeparator.bulletList.merge(texts) == "• alpha\n• beta\n• gamma")
    }

    @Test func mergesNothingToEmpty() {
        #expect(MergeSeparator.comma.merge(["", " \n"]).isEmpty)
    }
}
