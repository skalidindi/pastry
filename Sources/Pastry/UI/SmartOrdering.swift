import Foundation

/// Labs: moves clips that suit the app you're pasting into toward the front.
///
/// The newest clip always stays first, so ⌘1 and Return still paste what you just copied.
/// Among the next clips, ones you've pasted into this app before come first, then ones whose kind
/// fits the app (code in editors and terminals, colors in design tools), then ones copied from it.
/// Ties keep newest-first order.
enum SmartOrdering {
    /// Only the most recent clips are reordered, so old ones don't jump ahead of today's.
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

    static func order(_ clips: [Clip], app: String?) -> [Clip] {
        guard let app, clips.count > 2 else { return clips }
        let head = clips.prefix(window)
        let rest = clips.dropFirst(window)
        // Spelled out step by step: one long chained expression took the compiler seconds to type-check.
        struct Ranked {
            let offset: Int
            let score: Int
            let clip: Clip
        }
        var ranked: [Ranked] = []
        for (offset, clip) in head.dropFirst().enumerated() {
            ranked.append(Ranked(offset: offset, score: score(clip, app: app), clip: clip))
        }
        ranked.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.offset < rhs.offset
        }
        let reordered: [Clip] = ranked.map(\.clip)
        let tail: [Clip] = Array(rest)
        return [clips[0]] + reordered + tail
    }
}
