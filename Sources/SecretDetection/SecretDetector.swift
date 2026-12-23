import Foundation

/// Shared by the capture monitor and the read-only history helper. Match recognizable formats
/// inside snippets without sending text to a provider or trying a credential.
public enum SecretDetector {
    private static let patterns = [
        #"-----BEGIN (?:[A-Z0-9-]+ ){0,4}PRIVATE KEY(?: BLOCK)?-----"#,
        #"\b(?:gh[pousr]_|github_pat_|glpat-|npm_|pypi-|xox[baprs]-|sk-(?:proj-|ant-)?|[sr]k_live_|[sr]k_test_|AIza|hf_)[A-Za-z0-9_-]{20,}"#,
        #"\b(?:AKIA|ASIA)[A-Z0-9]{16}\b"#,
        #"\beyJ[\w-]{6,}\.eyJ[\w-]{6,}\.[\w-]{8,}"#,
        #"(?i)\b(?:bearer|authorization:[ \t]*basic)[ \t]+[a-z0-9+/_.~=-]{12,}"#,
        #"(?i)\b[a-z][a-z0-9+.-]{1,24}://[^\s/:@]+:[^\s/@]+@"#,
        #"(?i)(?:^|[^a-z0-9])(?:api[_-]?key|(?:access|refresh|auth|id)[_-]?token|token|password|passwd|(?:client[_-]?)?secret|secret[_-]?(?:access[_-]?)?key|x-amz-signature)["']?[ \t]*[:=][ \t]*["']?(?!op://|pastry://|process\.env\.|os\.environ|example\b|placeholder\b|your[_-]|(?:string|optional|undefined|null|true|false)\b|redacted\b|\*+)[^\s"'$<>{}&;,]{8,}"#,
    ]

    private static let matcher: NSRegularExpression? = try? NSRegularExpression(
        pattern: patterns.map { "(?:\($0))" }.joined(separator: "|"))

    public static func matches(_ text: String) -> Bool {
        rawMatch(text) || (text.contains("%") && text.removingPercentEncoding.map(rawMatch) == true)
    }

    private static func rawMatch(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        guard let matcher else { return true }
        return matcher.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }
}
