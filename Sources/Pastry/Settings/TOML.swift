import Foundation

/// The part of TOML that Pastry's config file uses: `[tables]`, `key = value`, comments, strings, booleans,
/// integers, and arrays of those. Inline tables and dates aren't supported and are reported as errors.
enum TOML {
    enum Value: Equatable {
        case string(String)
        case bool(Bool)
        case int(Int)
        case array([Self])
    }

    struct ParseError: Error, Equatable, CustomStringConvertible {
        let line: Int
        let message: String
        var description: String { "Line \(line): \(message)" }
    }

    struct Entry: Equatable {
        /// "table.key", or just "key" before any table header.
        let key: String
        let value: Value
        let line: Int
    }

    static func parse(_ text: String) throws -> [Entry] {
        var entries: [Entry] = []
        var table = ""
        var seen = Set<String>()
        let lines = text.components(separatedBy: .newlines)
        var index = 0
        while index < lines.count {
            let lineNumber = index + 1
            var line = stripComment(lines[index]).trimmingCharacters(in: .whitespaces)
            index += 1
            if line.isEmpty { continue }
            if line.hasPrefix("[") {
                guard line.hasSuffix("]"), !line.hasPrefix("[["), line.count > 2 else {
                    throw ParseError(line: lineNumber, message: "Expected a table header like [general].")
                }
                table = String(line.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
                guard isBareKey(table) else {
                    throw ParseError(line: lineNumber, message: "Bad table name [\(table)].")
                }
                continue
            }
            guard let equals = line.firstIndex(of: "=") else {
                throw ParseError(line: lineNumber, message: "Expected key = value.")
            }
            let key = line[..<equals].trimmingCharacters(in: .whitespaces)
            guard isBareKey(key) else { throw ParseError(line: lineNumber, message: "Bad key name \"\(key)\".") }
            var valueText = line[line.index(after: equals)...].trimmingCharacters(in: .whitespaces)
            // Arrays may span lines until the brackets balance.
            while valueText.hasPrefix("["), !bracketsBalance(valueText), index < lines.count {
                line = stripComment(lines[index]).trimmingCharacters(in: .whitespaces)
                index += 1
                valueText += " " + line
            }
            var scanner = Scanner(text: valueText, line: lineNumber)
            let value = try scanner.value()
            scanner.skipSpaces()
            guard scanner.atEnd else { throw ParseError(line: lineNumber, message: "Unexpected text after the value.") }
            let fullKey = table.isEmpty ? key : "\(table).\(key)"
            guard seen.insert(fullKey).inserted else {
                throw ParseError(line: lineNumber, message: "\(key) is set twice.")
            }
            entries.append(Entry(key: fullKey, value: value, line: lineNumber))
        }
        return entries
    }

    /// A TOML basic string, with quotes and escapes.
    static func quote(_ text: String) -> String {
        var out = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\t": out += "\\t"
            case "\r": out += "\\r"
            default:
                if scalar.value < 0x20 || scalar.value == 0x7F {
                    out += String(format: "\\u%04X", scalar.value)
                } else {
                    out.unicodeScalars.append(scalar)
                }
            }
        }
        return out + "\""
    }

    private static func isBareKey(_ key: String) -> Bool {
        !key.isEmpty && key.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    }

    /// Drops a `#` comment that isn't inside a string.
    private static func stripComment(_ line: String) -> String {
        var inBasic = false
        var inLiteral = false
        var escaped = false
        for (offset, char) in line.enumerated() {
            if escaped {
                escaped = false
                continue
            }
            switch char {
            case "\\" where inBasic: escaped = true
            case "\"" where !inLiteral: inBasic.toggle()
            case "'" where !inBasic: inLiteral.toggle()
            case "#" where !inBasic && !inLiteral: return String(line.prefix(offset))
            default: break
            }
        }
        return line
    }

    private static func bracketsBalance(_ text: String) -> Bool {
        var depth = 0
        var inString = false
        var escaped = false
        for char in text {
            if escaped {
                escaped = false
                continue
            }
            if char == "\\" && inString {
                escaped = true
            } else if char == "\"" {
                inString.toggle()
            } else if !inString {
                if char == "[" { depth += 1 }
                if char == "]" { depth -= 1 }
            }
        }
        return depth <= 0
    }

    private struct Scanner {
        let chars: [Character]
        let line: Int
        var position = 0

        init(text: String, line: Int) {
            chars = Array(text)
            self.line = line
        }

        var atEnd: Bool { position >= chars.count }

        mutating func skipSpaces() {
            while !atEnd, chars[position] == " " || chars[position] == "\t" { position += 1 }
        }

        func fail(_ message: String) -> ParseError { ParseError(line: line, message: message) }

        mutating func value() throws -> Value {
            skipSpaces()
            guard !atEnd else { throw fail("Missing value.") }
            switch chars[position] {
            case "\"": return .string(try basicString())
            case "'": return .string(try literalString())
            case "[": return .array(try array())
            case "{": throw fail("Inline tables aren't supported.")
            default: return try bare()
            }
        }

        private mutating func basicString() throws -> String {
            position += 1
            var out = ""
            while !atEnd {
                let char = chars[position]
                position += 1
                switch char {
                case "\"": return out
                case "\\":
                    guard !atEnd else { throw fail("Unfinished escape in string.") }
                    let escape = chars[position]
                    position += 1
                    switch escape {
                    case "n": out.append("\n")
                    case "t": out.append("\t")
                    case "r": out.append("\r")
                    case "\"": out.append("\"")
                    case "\\": out.append("\\")
                    case "u", "U":
                        let length = escape == "u" ? 4 : 8
                        guard position + length <= chars.count,
                            let code = UInt32(String(chars[position..<position + length]), radix: 16),
                            let scalar = Unicode.Scalar(code)
                        else { throw fail("Bad \\\(escape) escape in string.") }
                        out.unicodeScalars.append(scalar)
                        position += length
                    default: throw fail("Unknown escape \\\(escape) in string.")
                    }
                default: out.append(char)
                }
            }
            throw fail("String is missing its closing quote.")
        }

        private mutating func literalString() throws -> String {
            position += 1
            var out = ""
            while !atEnd {
                let char = chars[position]
                position += 1
                if char == "'" { return out }
                out.append(char)
            }
            throw fail("String is missing its closing quote.")
        }

        private mutating func array() throws -> [Value] {
            position += 1
            var items: [Value] = []
            while true {
                skipSpaces()
                guard !atEnd else { throw fail("Array is missing its closing ].") }
                if chars[position] == "]" {
                    position += 1
                    return items
                }
                items.append(try value())
                skipSpaces()
                guard !atEnd else { throw fail("Array is missing its closing ].") }
                if chars[position] == "," {
                    position += 1
                } else if chars[position] != "]" {
                    throw fail("Expected , or ] in array.")
                }
            }
        }

        private mutating func bare() throws -> Value {
            var token = ""
            while !atEnd, ![" ", "\t", ",", "]"].contains(chars[position]) {
                token.append(chars[position])
                position += 1
            }
            switch token {
            case "true": return .bool(true)
            case "false": return .bool(false)
            default:
                let digits = token.replacingOccurrences(of: "_", with: "")
                if let number = Int(digits) { return .int(number) }
                throw fail("Unknown value \(token). Put text in quotes.")
            }
        }
    }
}
