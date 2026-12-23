import SwiftUI

/// A small, language-agnostic highlighter: keywords, strings, numbers, comments, and types.
enum CodeHighlighter {
    private static let keywords: Set<String> = [
        "func", "let", "var", "if", "else", "for", "while", "return", "import", "struct", "class", "enum",
        "case", "switch", "default", "break", "continue", "in", "guard", "self", "Self", "true", "false",
        "nil", "null", "none", "None", "True", "False", "const", "function", "def", "public", "private",
        "static", "async", "await", "try", "catch", "throw", "throws", "new", "this", "extends", "implements",
        "interface", "type", "export", "from", "package", "fn", "pub", "mut", "impl", "where", "match",
        "protocol", "extension", "init", "lazy", "weak", "override", "final", "int", "void", "string", "bool",
        "SELECT", "FROM", "WHERE", "JOIN", "ON", "AND", "OR", "GROUP", "BY", "ORDER", "LIMIT", "AS",
    ]

    struct Colors {
        let keyword: Color
        let type: Color
        let string: Color
        let number: Color
        let comment: Color
        let plain: Color

        static func forScheme(_ scheme: ColorScheme) -> Self {
            scheme == .dark
                ? Self(
                    keyword: Color(red: 0.99, green: 0.37, blue: 0.64), type: Color(red: 0.36, green: 0.85, blue: 0.85),
                    string: Color(red: 0.99, green: 0.42, blue: 0.36),
                    number: Color(red: 0.82, green: 0.75, blue: 0.46),
                    comment: Color(white: 0.5), plain: Color(white: 0.9))
                : Self(
                    keyword: Color(red: 0.61, green: 0.14, blue: 0.58), type: Color(red: 0.11, green: 0.46, blue: 0.56),
                    string: Color(red: 0.77, green: 0.10, blue: 0.09), number: Color(red: 0.11, green: 0.0, blue: 0.81),
                    comment: Color(white: 0.5), plain: Color(white: 0.15))
        }
    }

    static func highlight(_ code: String, colors: Colors) -> AttributedString {
        var out = AttributedString()
        let chars = Array(code)
        var i = 0

        func emit(_ s: String, _ color: Color) {
            var piece = AttributedString(s)
            piece.foregroundColor = color
            out += piece
        }

        while i < chars.count {
            let c = chars[i]
            // Line comments: // and #
            if (c == "/" && i + 1 < chars.count && chars[i + 1] == "/")
                || (c == "#" && (i == 0 || chars[i - 1] == "\n"))
            {
                var j = i
                while j < chars.count && chars[j] != "\n" { j += 1 }
                emit(String(chars[i..<j]), colors.comment)
                i = j
            } else if c == "\"" || c == "'" || c == "`" {
                var j = i + 1
                while j < chars.count && chars[j] != c && chars[j] != "\n" {
                    if chars[j] == "\\" { j += 1 }
                    j += 1
                }
                j = min(j + 1, chars.count)
                emit(String(chars[i..<j]), colors.string)
                i = j
            } else if c.isNumber {
                var j = i
                while j < chars.count && (chars[j].isNumber || chars[j] == "." || chars[j] == "_") { j += 1 }
                emit(String(chars[i..<j]), colors.number)
                i = j
            } else if c.isLetter || c == "_" || c == "@" {
                var j = i
                while j < chars.count && (chars[j].isLetter || chars[j].isNumber || chars[j] == "_" || chars[j] == "@")
                { j += 1 }
                let word = String(chars[i..<j])
                let color: Color
                if keywords.contains(word) {
                    color = colors.keyword
                } else if word.first?.isUppercase == true {
                    color = colors.type
                } else {
                    color = colors.plain
                }
                emit(word, color)
                i = j
            } else {
                var j = i
                while j < chars.count
                    && !(chars[j].isLetter || chars[j].isNumber || chars[j] == "_" || chars[j] == "@"
                        || chars[j] == "\"" || chars[j] == "'" || chars[j] == "`" || chars[j] == "/" || chars[j] == "#")
                { j += 1 }
                if j == i { j = i + 1 }
                emit(String(chars[i..<j]), colors.plain)
                i = j
            }
        }
        return out
    }
}
