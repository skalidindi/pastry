import Foundation

enum ClipKind: String, Codable, CaseIterable, Identifiable {
    case text, link, image, file, color

    var id: String { rawValue }

    var label: String {
        switch self {
        case .text: String(localized: "Text")
        case .link: String(localized: "Link")
        case .image: String(localized: "Image")
        case .file: String(localized: "File")
        case .color: String(localized: "Color")
        }
    }

    var symbol: String {
        switch self {
        case .text: "text.alignleft"
        case .link: "link"
        case .image: "photo"
        case .file: "doc"
        case .color: "paintpalette"
        }
    }
}

/// One thing the user copied.
struct Clip: Identifiable, Codable, Hashable {
    var id = UUID()
    var kind: ClipKind
    var date = Date()

    /// Plain text for text, link, and color clips.
    var text: String?
    /// Rich text as copied, used for formatted pastes.
    var rtf: Data?

    /// File name inside the store's images folder.
    var imageName: String?
    var pixelWidth: Int?
    var pixelHeight: Int?

    var filePaths: [String]?

    var sourceBundleID: String?
    var sourceAppName: String?

    var linkTitle: String?
    var linkImageName: String?
    // Optional so history files saved before this field existed still decode.
    var linkImageIsIcon: Bool?  // swiftlint:disable:this discouraged_optional_boolean

    /// Name the user gave the clip with Rename.
    var customTitle: String?
    var pinboardIDs: [UUID]?
    /// Apps this clip was pasted into from Pastry, most recent last. Used by the Suggested tab.
    var pastedInto: [String]?
    /// The web page a text or image copy came from, when the browser said.
    var sourceURL: String?
    /// When an auto-expiring copy is removed from history. Pinning it or giving it a keyword keeps it.
    var expiresAt: Date?
    /// Snippet keyword. Typing it in search puts this clip first. Clips with a keyword are kept like pinned ones.
    var keyword: String?
    /// Text found in an image clip. `nil` until recognition has run; empty if the image has no text.
    var recognizedText: String?
    /// A positive OCR match suppresses AI access even though we discard the recognized text.
    var sensitiveImage: Bool?  // swiftlint:disable:this discouraged_optional_boolean

    init(kind: ClipKind) {
        self.kind = kind
    }

    /// Two clips with the same key are the same content.
    var contentKey: String {
        switch kind {
        // Without the extension, so the same image matches whether it is stored as PNG or HEIC.
        case .image: "image:\(((imageName ?? "") as NSString).deletingPathExtension)"
        case .file: "file:" + (filePaths ?? []).joined(separator: "\n")
        case .text, .link, .color: "text:\(text ?? "")"
        }
    }

    /// The page this clip was copied from, as a URL.
    var sourcePage: URL? { sourceURL.flatMap(URL.init(string:)) }

    /// What a QR code for this clip would say: the text of a text clip, or the address of a link.
    var qrText: String? {
        switch kind {
        case .text: text
        case .link: linkURL?.absoluteString ?? text
        default: nil
        }
    }

    var isCode: Bool { kind == .text && CodeDetector.looksLikeCode(text ?? "") }

    var typeLabel: String {
        if let customTitle, !customTitle.isEmpty { return customTitle }
        switch kind {
        case .text: return isCode ? String(localized: "Code") : String(localized: "Text")
        case .file:
            let count = filePaths?.count ?? 0
            return count > 1 ? String(localized: "\(count) Files") : String(localized: "File")
        default: return kind.label
        }
    }

    var fileURLs: [URL] { (filePaths ?? []).map { URL(fileURLWithPath: $0) } }

    var linkURL: URL? {
        guard kind == .link, let text else { return nil }
        return URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    var pins: [UUID] { pinboardIDs ?? [] }
    /// Lowercased, with spaces removed. Nil when nothing is left.
    static func normalizeKeyword(_ keyword: String) -> String? {
        let cleaned = keyword.lowercased().filter { !$0.isWhitespace }
        return cleaned.isEmpty ? nil : cleaned
    }

    /// Pinned or has a keyword, so pruning and Clear History leave it alone.
    var isKept: Bool { !pins.isEmpty || keyword != nil }

    var searchableText: String {
        [
            text, linkTitle, sourceAppName, customTitle, keyword, kind.label, recognizedText, sourceURL,
            filePaths?.map { ($0 as NSString).lastPathComponent }.joined(separator: " "),
        ]
        .compactMap { $0 }
        .joined(separator: " ")
    }
}

struct Pinboard: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var colorIndex: Int
}

enum CodeDetector {
    private static let markers = [
        "func ", "let ", "var ", "const ", "def ", "class ", "struct ", "enum ", "import ",
        "return ", "=>", "#include", "public ", "private ", "fn ", "SELECT ", "</", "case ",
    ]

    static func looksLikeCode(_ s: String) -> Bool {
        let sample = String(s.prefix(2000))
        let lines = sample.split(separator: "\n", omittingEmptySubsequences: false)
        guard lines.count >= 2 else { return false }
        var score = 0
        if sample.contains("{") && sample.contains("}") { score += 2 }
        if sample.contains(";\n") || sample.hasSuffix(";") { score += 1 }
        score += markers.filter { sample.contains($0) }.count
        let indented = lines.filter { $0.hasPrefix("    ") || $0.hasPrefix("\t") }.count
        if indented * 3 >= lines.count { score += 1 }
        return score >= 3
    }
}

struct RGBA: Equatable {
    var r, g, b, a: Double

    var hex: String {
        String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }

    var rgbString: String { "rgb(\(Int(r * 255)), \(Int(g * 255)), \(Int(b * 255)))" }

    /// True when dark text reads better on this color.
    var isLight: Bool { 0.299 * r + 0.587 * g + 0.114 * b > 0.62 }
}

enum ColorParser {
    /// Parses `#RGB`, `#RRGGBB`, `#RRGGBBAA`, `rgb(r, g, b)`, and `rgba(r, g, b, a)`.
    static func parse(_ input: String) -> RGBA? {
        let t = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasPrefix("#") {
            var hex = String(t.dropFirst())
            guard [3, 6, 8].contains(hex.count), hex.allSatisfy(\.isHexDigit) else { return nil }
            if hex.count == 3 { hex = hex.map { "\($0)\($0)" }.joined() }
            guard let v = UInt64(hex, radix: 16) else { return nil }
            if hex.count == 8 {
                return RGBA(
                    r: Double((v >> 24) & 0xFF) / 255, g: Double((v >> 16) & 0xFF) / 255,
                    b: Double((v >> 8) & 0xFF) / 255, a: Double(v & 0xFF) / 255)
            }
            return RGBA(
                r: Double((v >> 16) & 0xFF) / 255, g: Double((v >> 8) & 0xFF) / 255,
                b: Double(v & 0xFF) / 255, a: 1)
        }
        let lower = t.lowercased()
        guard lower.hasPrefix("rgb"), lower.hasSuffix(")"), let open = lower.firstIndex(of: "(") else { return nil }
        let inner = lower[lower.index(after: open)..<lower.index(before: lower.endIndex)]
        let parts = inner.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 3 || parts.count == 4 else { return nil }
        let rgb = parts.prefix(3).compactMap { Int($0) }
        guard rgb.count == 3, rgb.allSatisfy({ (0...255).contains($0) }) else { return nil }
        let alpha = parts.count == 4 ? (Double(parts[3]) ?? 1) : 1
        return RGBA(r: Double(rgb[0]) / 255, g: Double(rgb[1]) / 255, b: Double(rgb[2]) / 255, a: alpha)
    }
}

enum LinkDetector {
    static func isLink(_ s: String) -> Bool {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !t.contains(where: \.isWhitespace),
            let url = URL(string: t), let scheme = url.scheme?.lowercased(),
            ["http", "https"].contains(scheme), url.host != nil
        else { return false }
        return true
    }
}
