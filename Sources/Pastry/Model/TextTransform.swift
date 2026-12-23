import Foundation

/// A one-off change to text before it is pasted, such as "UPPERCASE" or "Format JSON".
enum TextTransform: String, CaseIterable, Identifiable {
    case uppercase, lowercase, titleCase
    case trimWhitespace, sortLines, removeDuplicateLines
    case formatJSON, minifyJSON
    case urlEncode, urlDecode
    case base64Encode, base64Decode

    var id: String { rawValue }

    var title: String {
        switch self {
        case .uppercase: String(localized: "UPPERCASE")
        case .lowercase: String(localized: "lowercase")
        case .titleCase: String(localized: "Title Case")
        case .trimWhitespace: String(localized: "Trim Whitespace")
        case .sortLines: String(localized: "Sort Lines")
        case .removeDuplicateLines: String(localized: "Remove Duplicate Lines")
        case .formatJSON: String(localized: "Format JSON")
        case .minifyJSON: String(localized: "Minify JSON")
        case .urlEncode: String(localized: "URL Encode")
        case .urlDecode: String(localized: "URL Decode")
        case .base64Encode: String(localized: "Base64 Encode")
        case .base64Decode: String(localized: "Base64 Decode")
        }
    }

    /// Menu sections, separated by dividers.
    static let groups: [[Self]] = [
        [.uppercase, .lowercase, .titleCase],
        [.trimWhitespace, .sortLines, .removeDuplicateLines],
        [.formatJSON, .minifyJSON],
        [.urlEncode, .urlDecode, .base64Encode, .base64Decode],
    ]

    /// The transforms that would change `text`, grouped for the menu.
    static func available(for text: String) -> [[Self]] {
        groups.map { $0.filter { $0.apply(text) != nil } }.filter { !$0.isEmpty }
    }

    /// The transformed text, or nil when the transform doesn't apply (invalid JSON, not Base64) or changes nothing.
    func apply(_ text: String) -> String? {
        let result = transform(text)
        return result == text ? nil : result
    }

    private func transform(_ text: String) -> String? {
        switch self {
        case .uppercase: return text.uppercased()
        case .lowercase: return text.lowercased()
        case .titleCase: return text.capitalized
        case .trimWhitespace:
            let lines = text.components(separatedBy: .newlines).map { line in
                String(line.reversed().drop(while: \.isWhitespace).reversed())
            }
            return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        case .sortLines:
            let lines = text.components(separatedBy: .newlines)
            guard lines.count > 1 else { return nil }
            return lines.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.joined(separator: "\n")
        case .removeDuplicateLines:
            var seen = Set<String>()
            return text.components(separatedBy: .newlines).filter { seen.insert($0).inserted }.joined(separator: "\n")
        case .formatJSON: return Self.json(text, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        case .minifyJSON: return Self.json(text, options: [.withoutEscapingSlashes])
        case .urlEncode:
            return text.addingPercentEncoding(withAllowedCharacters: .urlQueryValueAllowed)
        case .urlDecode: return text.removingPercentEncoding
        case .base64Encode: return Data(text.utf8).base64EncodedString()
        case .base64Decode:
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, let data = Data(base64Encoded: Self.padded(trimmed)) else { return nil }
            guard let decoded = String(data: data, encoding: .utf8),
                decoded.unicodeScalars.allSatisfy({
                    !CharacterSet.controlCharacters.contains($0) || "\n\r\t".unicodeScalars.contains($0)
                })
            else { return nil }
            return decoded
        }
    }

    private static func json(_ text: String, options: JSONSerialization.WritingOptions) -> String? {
        guard let data = text.trimmingCharacters(in: .whitespacesAndNewlines).data(using: .utf8),
            let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
            object is [Any] || object is [String: Any],
            let out = try? JSONSerialization.data(withJSONObject: object, options: options)
        else { return nil }
        return String(data: out, encoding: .utf8)
    }

    private static func padded(_ base64: String) -> String {
        let remainder = base64.count % 4
        return remainder == 0 ? base64 : base64 + String(repeating: "=", count: 4 - remainder)
    }
}

extension CharacterSet {
    /// Characters that can stay as-is inside a URL query value.
    fileprivate static let urlQueryValueAllowed: CharacterSet = {
        CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
    }()
}
