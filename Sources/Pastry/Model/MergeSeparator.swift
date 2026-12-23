import Foundation

/// How "Paste Merged" joins several cards into one block of text.
enum MergeSeparator: String, CaseIterable, Identifiable {
    case newLine, blankLine, space, comma, tab, bulletList

    var id: String { rawValue }

    var title: String {
        switch self {
        case .newLine: String(localized: "One per Line")
        case .blankLine: String(localized: "Separated by Blank Lines")
        case .space: String(localized: "Separated by Spaces")
        case .comma: String(localized: "Comma-Separated")
        case .tab: String(localized: "Tab-Separated")
        case .bulletList: String(localized: "Bulleted List")
        }
    }

    /// Joins `texts` in order, skipping empty ones and trimming outer whitespace from each.
    func merge(_ texts: [String]) -> String {
        let parts = texts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        switch self {
        case .newLine: return parts.joined(separator: "\n")
        case .blankLine: return parts.joined(separator: "\n\n")
        case .space: return parts.joined(separator: " ")
        case .comma: return parts.joined(separator: ", ")
        case .tab: return parts.joined(separator: "\t")
        case .bulletList: return parts.map { "• " + $0 }.joined(separator: "\n")
        }
    }
}
