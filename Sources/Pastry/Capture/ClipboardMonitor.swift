import AppKit

/// Watches the system pasteboard and adds new copies to the store.
///
/// macOS has no "pasteboard changed" notification, so this polls `changeCount`.
@MainActor
final class ClipboardMonitor {
    private let store: ClipStore
    private var timer: Timer?
    private var pendingClear: SecretExpiry?
    private var lastChangeCount: Int
    private var recentApps: RecentApps
    private var activationObserver: NSObjectProtocol?
    var isPaused = false { didSet { if isPaused { pendingClear = nil } } }
    /// Set to leave out the next copy only, then back to normal. Cleared by the first copy it skips.
    var skipsNextCopy = false {
        didSet { onSkipNextChange?(skipsNextCopy) }
    }
    var onSkipNextChange: ((Bool) -> Void)?
    /// Called after each new copy is recorded, for the paste stack.
    var onCapture: ((Clip) -> Void)?

    init(store: ClipStore) {
        self.store = store
        lastChangeCount = NSPasteboard.general.changeCount
        recentApps = RecentApps(front: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
    }

    func start() {
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard let id = app?.bundleIdentifier else { return }
            MainActor.assumeIsolated { self?.recentApps.activated(id) }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
        timer?.tolerance = 0.1
    }

    func poll() {
        let pb = NSPasteboard.general
        let front = NSWorkspace.shared.frontmostApplication
        let apps = recentApps.take(front: front?.bundleIdentifier)
        let change = pb.changeCount
        if let pendingClear {
            if !Preferences.shared.skipSecrets || !Preferences.shared.clearSecrets || change != pendingClear.change {
                self.pendingClear = nil
            } else if pendingClear.isDue(change: change, now: .now) {
                self.pendingClear = nil
                if pb.changeCount == change { lastChangeCount = pb.clearContents() }
                return
            }
        }
        guard change != lastChangeCount else { return }
        lastChangeCount = change
        if skipsNextCopy, !isPaused {
            skipsNextCopy = false
            return
        }
        guard !isPaused, let clip = read(pb, apps: apps, front: front) else { return }
        guard pb.changeCount == change else { return }
        store.add(clip)
        Sounds.play(.copy)
        onCapture?(clip)
    }

    /// Treats the clipboard's current contents as already seen, so Pastry's own writes aren't recorded as copies.
    func ignoreCurrentChange() {
        lastChangeCount = NSPasteboard.general.changeCount
    }

    private func read(_ pb: NSPasteboard, apps: [String], front app: NSRunningApplication?) -> Clip? {
        let types = pb.types ?? []
        let prefs = Preferences.shared
        lazy var string = pb.string(forType: .string)
        switch CapturePolicy.decision(
            types: types.map(\.rawValue), apps: apps, ignored: Set(prefs.ignoredBundleIDs), text: string,
            skipSecrets: prefs.skipSecrets, skipLikelyPasswords: prefs.skipLikelyPasswords,
            ignoredTypes: Set(prefs.ignoredPasteboardTypes))
        {
        case .skip: return nil
        case .secret:
            if prefs.clearSecrets { pendingClear = SecretExpiry(change: lastChangeCount) }
            return nil
        case .save: break
        }

        let imageTypes: [NSPasteboard.PasteboardType] = [.png, .tiff]
        var clip: Clip

        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
            !urls.isEmpty
        {
            clip = Clip(kind: .file)
            clip.filePaths = urls.map(\.path)
        } else if let first = types.first,
            imageTypes.contains(first) || (string == nil && types.contains(where: imageTypes.contains)),
            let image = Self.pngData(pb)
        {
            clip = Clip(kind: .image)
            clip.imageName = store.storeImage(image.png)
            clip.pixelWidth = image.width
            clip.pixelHeight = image.height
        } else if let string, !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if ColorParser.parse(string) != nil {
                clip = Clip(kind: .color)
                clip.text = string.trimmingCharacters(in: .whitespacesAndNewlines)
            } else if LinkDetector.isLink(string) {
                clip = Clip(kind: .link)
                let link = string.trimmingCharacters(in: .whitespacesAndNewlines)
                clip.text = prefs.cleanLinks ? LinkCleaner.clean(link) : link
            } else {
                clip = Clip(kind: .text)
                clip.text = string
                if let rtf = pb.data(forType: .rtf), rtf.count < 512_000 { clip.rtf = rtf }
            }
        } else {
            return nil
        }

        clip.sourceBundleID = app?.bundleIdentifier
        clip.sourceAppName = app?.localizedName
        if prefs.saveSourcePages, clip.kind == .text || clip.kind == .image,
            let page = SourceLink.find(
                types: types.map(\.rawValue), string: { pb.string(forType: .init($0)) },
                data: { pb.data(forType: .init($0)) }), !CapturePolicy.containsSecret(page.absoluteString)
        {
            clip.sourceURL = (prefs.cleanLinks ? LinkCleaner.clean(page.absoluteString) : page.absoluteString)
        }
        // Any app in front since the last check counts, as with ignored apps.
        clip.expiresAt = CapturePolicy.expiry(
            apps: apps, expiring: Set(prefs.expiringBundleIDs), after: prefs.expireAfter.interval)
        return clip
    }

    private static func pngData(_ pb: NSPasteboard) -> (png: Data, width: Int, height: Int)? {
        if let png = pb.data(forType: .png), let rep = NSBitmapImageRep(data: png) {
            return (png, rep.pixelsWide, rep.pixelsHigh)
        }
        if let tiff = pb.data(forType: .tiff), let rep = NSBitmapImageRep(data: tiff),
            let png = rep.representation(using: .png, properties: [:])
        {
            return (png, rep.pixelsWide, rep.pixelsHigh)
        }
        return nil
    }
}

/// The deadline retains only the pasteboard generation, never the copied value.
struct SecretExpiry {
    let change: Int
    let deadline: ContinuousClock.Instant

    init(change: Int, now: ContinuousClock.Instant = .now) {
        self.change = change
        deadline = now.advanced(by: .seconds(30))
    }

    func isDue(change: Int, now: ContinuousClock.Instant) -> Bool {
        self.change == change && now >= deadline
    }
}
