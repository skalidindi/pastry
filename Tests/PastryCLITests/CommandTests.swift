import Foundation
import Testing

@testable import PastryCLI

@Suite("pastry command")
struct CommandTests {
    let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    let images = URL(fileURLWithPath: "/tmp/pastry-images")

    private func run(_ args: String..., allowed: Bool = true) throws -> String {
        let data = Fixture.historyJSON(now: now)
        return try Command(
            arguments: args, history: { try History.decode(data) }, allowed: { allowed }, imagesDirectory: { images },
            now: now
        ).run()
    }

    @Test func filtersSecretsBeforeSearchAndLookup() throws {
        let sample = "ghp_" + String(repeating: "x", count: 40)
        let original = try #require(String(data: Fixture.historyJSON(now: now), encoding: .utf8))
        for field in ["text", "sourceURL", "linkTitle", "keyword", "customTitle"] {
            let changed = original.replacingOccurrences(
                of: #""text":"https://swift.org""#, with: "\"\(field)\":\"\(sample)\"")
            let history = try History.decode(Data(changed.utf8))
            #expect(history.clip(idPrefix: "bbbb") == nil)
            #expect(history.search(.init()).count == 2)
        }
        for replacement in ["null", "\"\(sample)\"", #" "", "sensitiveImage":true"#] {
            let changed = original.replacingOccurrences(of: #""Invoice total 42""#, with: replacement)
            let history = try History.decode(Data(changed.utf8))
            #expect(history.clip(idPrefix: "dddd") == nil)
        }
    }

    @Test func refusesWhileSwitchIsOff() {
        #expect(throws: Command.Failure.notAllowed) { try run("recent", allowed: false) }
        #expect((try? run("--help", allowed: false))?.contains("Usage") == true)
    }

    @Test func recentIsNewestFirstAndSkipsExpiringCopies() throws {
        let out = try run("recent")
        let ids = out.split(separator: "\n").map { $0.prefix(8) }
        #expect(ids == ["aaaaaaaa", "bbbbbbbb", "dddddddd"])
        #expect(!out.contains("123456"))
    }

    @Test func searchMatchesAllWordsAndFilters() throws {
        #expect(try run("search", "select", "orders").hasPrefix("aaaaaaaa"))
        #expect(try run("search", "select", "nothing-here").isEmpty)
        #expect(try run("search", "--kind", "link").hasPrefix("bbbbbbbb"))
        #expect(try run("search", "--app", "safari").hasPrefix("bbbbbbbb"))
        #expect(try run("search", "--shelf", "work").hasPrefix("aaaaaaaa"))
        #expect(try run("search", "--shelf", "missing").isEmpty)
        #expect(try run("search", "--pinboard", "work").hasPrefix("aaaaaaaa"))
        #expect(try run("search", "invoice").hasPrefix("dddddddd"))
        #expect(try run("search", "--since", "1d").split(separator: "\n").count == 2)
    }

    @Test func jsonOutputHasFullIDs() throws {
        let out = try run("search", "swift", "--json")
        let items = try JSONSerialization.jsonObject(with: Data(out.utf8)) as? [[String: Any]]
        #expect(items?.first?["id"] as? String == "bbbbbbbb-0000-0000-0000-000000000002")
        #expect(items?.first?["app"] as? String == "Safari")
    }

    @Test func getReturnsFullContentByShortID() throws {
        #expect(try run("get", "aaaaaaaa") == "SELECT u.id FROM users u\nJOIN orders o")
        #expect(try run("get", "dddddddd") == "/tmp/pastry-images/shot.png\n\nInvoice total 42")
        #expect(throws: Command.Failure.notFound("cccccccc")) { try run("get", "cccccccc") }
        #expect(throws: Command.Failure.notFound("aa")) { try run("get", "aa") }
    }

    @Test func listsShelves() throws {
        #expect(try run("shelves") == "Work")
        #expect(try run("pinboards") == "Work")
    }

    @Test func rejectsBadArguments() {
        #expect(throws: Command.Failure.self) { try run("search") }
        #expect(throws: Command.Failure.self) { try run("search", "x", "--limit", "zero") }
        #expect(throws: Command.Failure.self) { try run("search", "x", "--bogus") }
        #expect(throws: Command.Failure.self) { try run("frobnicate") }
    }

    @Test func parsesSince() {
        let cal = Calendar(identifier: .gregorian)
        #expect(SinceParser.parse("2h", now: now) == now.addingTimeInterval(-7200))
        #expect(SinceParser.parse("today", now: now, calendar: cal) == cal.startOfDay(for: now))
        #expect(SinceParser.parse("2026-12-20", calendar: cal) != nil)
        #expect(SinceParser.parse("soon") == nil)
    }
}
