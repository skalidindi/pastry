import Foundation
import Testing

/// The string catalog is the source of truth for every language. These checks keep a translation from
/// shipping half-done or with a broken placeholder.
@Suite("Localization")
struct LocalizationTests {
    private static let languages = ["es", "zh-Hans", "fr", "de", "ja", "pt-BR", "ko", "ru"]

    private struct Entry {
        let key: String
        let en: String
        let translations: [String: String]
    }

    private static func catalog() throws -> [Entry] {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/Localizable.xcstrings")
        let root = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let strings = try #require(root["strings"] as? [String: [String: Any]])
        return strings.compactMap { key, value in
            // Keys that are only a placeholder or empty have nothing to translate.
            let words = key.replacingOccurrences(
                of: #"%(?:\d+\$)?(?:lld|ld|@|d|f)"#, with: "", options: .regularExpression)
            guard words.contains(where: \.isLetter) else { return nil }
            let locs = value["localizations"] as? [String: [String: Any]] ?? [:]
            func text(_ lang: String) -> String? { (locs[lang]?["stringUnit"] as? [String: Any])?["value"] as? String }
            var translations: [String: String] = [:]
            for lang in languages { translations[lang] = text(lang) }
            return Entry(key: key, en: text("en") ?? key, translations: translations.compactMapValues { $0 })
        }
    }

    private static func placeholders(_ text: String) throws -> [String] {
        let regex = try NSRegularExpression(pattern: #"%(?:\d+\$)?(?:lld|ld|@|d|f)"#)
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range)
            .map {
                String(text[Range($0.range, in: text)!]).replacingOccurrences(
                    of: #"\d+\$"#, with: "", options: .regularExpression)
            }
            .sorted()
    }

    @Test("Every string is translated into every language")
    func complete() throws {
        for entry in try Self.catalog() {
            for lang in Self.languages {
                #expect(entry.translations[lang] != nil, "\(lang) is missing: \(entry.key)")
            }
        }
    }

    @Test("Translations keep the English placeholders")
    func placeholdersMatch() throws {
        for entry in try Self.catalog() {
            for (lang, text) in entry.translations {
                #expect(
                    try Self.placeholders(text) == Self.placeholders(entry.en),
                    "\(lang): \(entry.key) -> \(text)")
            }
        }
    }
}
