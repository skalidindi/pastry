import Foundation

/// Keep the order of history intact. Rank a bounded recent pool only on the Suggested tab.
enum SmartOrdering {
    static let displayCount = 5
    static let window = 50

    static let codeApps: Set<String> = [
        "com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.Warp-Stable",
        "com.apple.dt.Xcode", "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92", "dev.zed.Zed",
        "com.sublimetext.4", "com.panic.Nova",
    ]
    static let designApps: Set<String> = [
        "com.figma.Desktop", "com.bohemiancoding.sketch3", "com.adobe.Photoshop", "com.adobe.illustrator",
        "com.pixelmatorteam.pixelmator.x", "com.seriflabs.affinitydesigner2",
    ]

    static func score(_ clip: Clip, app: String) -> Int {
        var score = 0
        if clip.pastedInto?.contains(app) == true { score += 4 }
        let isCodeApp = codeApps.contains(app) || app.hasPrefix("com.jetbrains.")
        if isCodeApp, clip.isCode { score += 2 }
        if designApps.contains(app) || app.hasPrefix("com.adobe."), clip.kind == .color || clip.kind == .image {
            score += 2
        }
        if clip.sourceBundleID == app { score += 1 }
        return score
    }

    static func candidates(_ clips: [Clip], app: String?, ignored: Set<String>) -> [Clip] {
        if let app, ignored.contains(app) { return [] }
        return clips.prefix(window).enumerated().compactMap { offset, clip -> (Int, Int, Clip)? in
            guard eligible(clip, ignored: ignored) else { return nil }
            return (app.map { score(clip, app: $0) } ?? 0, offset, clip)
        }.sorted { lhs, rhs in
            lhs.0 == rhs.0 ? lhs.1 < rhs.1 : lhs.0 > rhs.0
        }.prefix(20).map(\.2)
    }

    static func eligible(_ clip: Clip, ignored: Set<String>) -> Bool {
        if (clip.text?.utf8.count ?? 0) > 64_000 || (clip.recognizedText?.utf8.count ?? 0) > 64_000 { return false }
        if clip.expiresAt != nil || clip.sensitiveImage == true { return false }
        if let source = clip.sourceBundleID, ignored.contains(source) { return false }
        if clip.kind == .image && clip.recognizedText == nil { return false }
        let fields = [
            clip.text, clip.recognizedText, clip.customTitle, clip.linkTitle, clip.keyword, clip.sourceURL,
            clip.sourceAppName,
        ]
        return !fields.compactMap { $0 }.contains(where: CapturePolicy.containsSecret)
            && !(clip.filePaths ?? []).contains(where: CapturePolicy.containsSecret)
            && !(clip.text.map(PasswordDetector.looksLikePassword) ?? false)
    }

    static func summary(_ clip: Clip) -> String {
        let values = [clip.customTitle, clip.linkTitle, clip.text, clip.recognizedText, clip.keyword]
        return values.compactMap { $0.map { String($0.prefix(240)) } }.joined(separator: " ")
    }

    static func prioritizing(_ choices: [Int], in ids: [UUID]) -> [UUID] {
        var seen = Set<UUID>()
        let selected = choices.compactMap { ids.indices.contains($0) ? ids[$0] : nil }
        return (selected + ids).filter { seen.insert($0).inserted }
    }
}
