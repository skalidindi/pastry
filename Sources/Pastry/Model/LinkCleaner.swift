import Foundation

/// Removes tracking parameters from links, keeping everything else in place.
///
/// Example: `https://shop.com/item?id=42&utm_source=mail&fbclid=abc#reviews` becomes
/// `https://shop.com/item?id=42#reviews`.
enum LinkCleaner {
    /// Exact parameter names that only track clicks.
    static let trackingNames: Set<String> = [
        "fbclid", "gclid", "gclsrc", "dclid", "gbraid", "wbraid", "msclkid", "yclid", "twclid", "ttclid",
        "igshid", "igsh", "mc_cid", "mc_eid", "_hsenc", "_hsmi", "mkt_tok", "oly_anon_id", "oly_enc_id",
        "vero_id", "__s", "ref_src", "ref_url", "si", "spm",
    ]

    /// Parameter name prefixes that only track clicks, such as `utm_source` and `utm_campaign`.
    static let trackingPrefixes = ["utm_", "pk_", "hsa_"]

    static func isTracking(_ name: String) -> Bool {
        let lower = name.lowercased()
        return trackingNames.contains(lower) || trackingPrefixes.contains { lower.hasPrefix($0) }
    }

    /// The link without tracking parameters, or the original text if it isn't an http(s) link or has none.
    static func clean(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: trimmed),
            let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https",
            let items = components.percentEncodedQueryItems, items.contains(where: { isTracking($0.name) })
        else { return text }
        let kept = items.filter { !isTracking($0.name) }
        components.percentEncodedQueryItems = kept.isEmpty ? nil : kept
        return components.string ?? text
    }
}
