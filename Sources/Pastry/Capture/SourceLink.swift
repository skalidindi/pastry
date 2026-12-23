import Foundation

/// Finds the web page a copy came from, from what browsers put on the pasteboard alongside the text.
enum SourceLink {
    /// Chrome, Edge, Arc, Brave, and other Chromium browsers.
    static let chromiumType = "org.chromium.source-url"
    /// Safari and other WebKit apps put a web archive whose main resource is the page.
    static let webArchiveTypes = ["com.apple.webarchive", "Apple Web Archive pasteboard type"]
    /// Skip parsing web archives bigger than this; they hold whole pages with images.
    static let maxArchiveBytes = 8_000_000

    /// The page's URL, if a browser recorded one. Only http and https pages count.
    /// - Parameters:
    ///   - types: Pasteboard type identifiers.
    ///   - string: Reads a type as text.
    ///   - data: Reads a type as bytes.
    static func find(types: [String], string: (String) -> String?, data: (String) -> Data?) -> URL? {
        if types.contains(chromiumType), let url = web(string(chromiumType)) { return url }
        for type in webArchiveTypes where types.contains(type) {
            guard let bytes = data(type), bytes.count <= maxArchiveBytes,
                let plist = try? PropertyListSerialization.propertyList(from: bytes, format: nil) as? [String: Any],
                let main = plist["WebMainResource"] as? [String: Any],
                let url = web(main["WebResourceURL"] as? String)
            else { continue }
            return url
        }
        return nil
    }

    private static func web(_ text: String?) -> URL? {
        guard let text, let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
            let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https", url.host != nil
        else { return nil }
        return url
    }
}
