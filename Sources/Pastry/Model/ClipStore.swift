import AppKit
import CryptoKit

/// Holds clipboard history and pinboards, and saves them to disk.
@MainActor
final class ClipStore: ObservableObject {
    @Published private(set) var clips: [Clip] = []
    @Published private(set) var pinboards: [Pinboard] = []

    private(set) var directory: URL
    let persists: Bool
    var maxItems = 2000
    /// Labs: save new images as HEIC when it is smaller.
    var optimizeImages = false

    private var saveTask: Task<Void, Never>?
    private var database: HistoryDatabase?
    /// What the database holds, so a save writes only what changed.
    private var savedClips: [UUID: Clip] = [:]
    private var savedBoards: [Pinboard] = []

    static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Pastry", isDirectory: true)
    }

    /// Whether `directory` already holds a saved history.
    static func hasHistory(in directory: URL) -> Bool { HistoryDatabase.exists(in: directory) }

    var imagesDirectory: URL { directory.appendingPathComponent("images", isDirectory: true) }

    init(directory: URL, persists: Bool = true) {
        self.directory = directory
        self.persists = persists
        try? FileManager.default.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)
        if persists {
            do {
                database = try HistoryDatabase(directory: directory)
            } catch {
                // Without a database nothing is saved, so history is gone at quit. Say so in the log.
                Log.storage.error("Couldn't open the history database: \(error.localizedDescription, privacy: .public)")
            }
        }
        load()
    }

    // MARK: Persistence

    private func load() {
        guard let contents = database?.load() else { return }
        clips = contents.clips
        pinboards = contents.pinboards
        savedClips = Dictionary(contents.clips.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        savedBoards = contents.pinboards
    }

    /// Points the store at another folder. Copies the images over and, if the folder already holds a history,
    /// merges the two so nothing from either is lost. The old files stay where they were.
    func relocate(to newDirectory: URL) throws {
        guard persists, newDirectory.standardizedFileURL.path != directory.standardizedFileURL.path else { return }
        saveTask?.cancel()
        flush(wait: true)
        let fm = FileManager.default
        let newImages = newDirectory.appendingPathComponent("images", isDirectory: true)
        try fm.createDirectory(at: newImages, withIntermediateDirectories: true)
        for name in (try? fm.contentsOfDirectory(atPath: imagesDirectory.path)) ?? [] {
            let target = newImages.appendingPathComponent(name)
            if !fm.fileExists(atPath: target.path) {
                try fm.copyItem(at: imagesDirectory.appendingPathComponent(name), to: target)
            }
        }
        let mine = (clips: clips, pinboards: pinboards)
        let newDatabase = try HistoryDatabase(directory: newDirectory)
        flush(wait: true)
        database = newDatabase
        directory = newDirectory
        load()  // Whatever the folder already had.
        merge(mine.clips, pinboards: mine.pinboards, keepExpiry: true)
        flush(wait: true)
    }

    private func scheduleSave() {
        guard database != nil else { return }
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            flush()
        }
    }

    /// Writes what changed since the last save. Pass `wait` to return only once it's on disk, like at quit.
    func flush(wait: Bool = false) {
        guard let database else { return }
        saveTask?.cancel()
        let current = Set(clips.map(\.id))
        let upserts = clips.filter { savedClips[$0.id] != $0 }
        let deletes = savedClips.keys.filter { !current.contains($0) }
        let boards = pinboards != savedBoards ? pinboards : nil
        guard !upserts.isEmpty || !deletes.isEmpty || boards != nil else { return }
        database.write(upserts: upserts, deletes: Array(deletes), pinboards: boards, wait: wait)
        for id in deletes { savedClips[id] = nil }
        for clip in upserts { savedClips[clip.id] = clip }
        savedBoards = pinboards
    }

    // MARK: Clips

    func replaceAll(_ clips: [Clip], pinboards: [Pinboard]) {
        self.clips = clips
        self.pinboards = pinboards
        scheduleSave()
    }

    /// Adds a clip at the front. A clip with the same content moves to the front instead.
    func add(_ clip: Clip) {
        if let i = clips.firstIndex(where: { $0.contentKey == clip.contentKey }) {
            var existing = clips.remove(at: i)
            existing.date = clip.date
            // The latest copy decides: copying it again from a "forget quickly" app makes it expire, and vice versa.
            existing.expiresAt = clip.expiresAt
            clips.insert(existing, at: 0)
        } else {
            clips.insert(clip, at: 0)
            trim()
        }
        scheduleSave()
    }

    /// Adds clips from elsewhere, newest first. A clip already here gains the other's pins and keyword.
    /// Pinboards are added by id. Returns how many clips were new. Imported copies waiting to be forgotten become
    /// permanent unless `keepExpiry`.
    @discardableResult
    func merge(_ incoming: [Clip], pinboards incomingBoards: [Pinboard], keepExpiry: Bool = false) -> Int {
        let knownBoards = Set(pinboards.map(\.id))
        pinboards += incomingBoards.filter { !knownBoards.contains($0.id) }
        var indexByKey = Dictionary(
            clips.enumerated().map { ($1.contentKey, $0) }, uniquingKeysWith: { first, _ in first })
        var added = 0
        for clip in incoming {
            if let i = indexByKey[clip.contentKey] {
                let pins = Array(Set(clips[i].pins + clip.pins))
                clips[i].pinboardIDs = pins.isEmpty ? nil : pins
                if clips[i].keyword == nil { clips[i].keyword = clip.keyword }
            } else {
                var new = clip
                if !keepExpiry { new.expiresAt = nil }
                if clips.contains(where: { $0.id == new.id }) { new.id = UUID() }
                clips.append(new)
                indexByKey[new.contentKey] = clips.count - 1
                added += 1
            }
        }
        // A keyword belongs to one clip; the first one keeps it.
        var seenKeywords = Set<String>()
        for i in clips.indices {
            guard let keyword = clips[i].keyword else { continue }
            if !seenKeywords.insert(keyword).inserted { clips[i].keyword = nil }
        }
        clips.sort { $0.date > $1.date }
        trim()
        scheduleSave()
        return added
    }

    func clip(_ id: UUID) -> Clip? { clips.first { $0.id == id } }

    /// Remembers that these clips were pasted into an app, keeping the last few apps per clip.
    func recordPaste(_ ids: [UUID], into app: String) {
        for id in ids {
            guard let i = clips.firstIndex(where: { $0.id == id }) else { continue }
            var apps = (clips[i].pastedInto ?? []).filter { $0 != app }
            apps.append(app)
            clips[i].pastedInto = Array(apps.suffix(5))
        }
        scheduleSave()
    }

    func update(_ id: UUID, _ mutate: (inout Clip) -> Void) {
        guard let i = clips.firstIndex(where: { $0.id == id }) else { return }
        mutate(&clips[i])
        scheduleSave()
    }

    /// Removes clips and returns what is needed to undo it.
    func delete(_ ids: Set<UUID>) -> [(index: Int, clip: Clip)] {
        let removed = clips.enumerated().filter { ids.contains($0.element.id) }.map {
            (index: $0.offset, clip: $0.element)
        }
        clips.removeAll { ids.contains($0.id) }
        scheduleSave()
        return removed
    }

    func restore(_ removed: [(index: Int, clip: Clip)]) {
        for item in removed.sorted(by: { $0.index < $1.index }) {
            clips.insert(item.clip, at: min(item.index, clips.count))
        }
        scheduleSave()
    }

    /// Removes auto-expiring clips whose time is up, unless pinned or given a keyword. Returns what was removed.
    @discardableResult
    func removeExpired(now: Date = Date()) -> [Clip] {
        let expired = clips.filter { clip in
            guard let expiresAt = clip.expiresAt else { return false }
            return expiresAt <= now && !clip.isKept
        }
        guard !expired.isEmpty else { return [] }
        let ids = Set(expired.map(\.id))
        clips.removeAll { ids.contains($0.id) }
        removeUnusedImages()
        scheduleSave()
        return expired
    }

    /// Gives a clip a snippet keyword, taking it from any other clip that had it. Empty removes it.
    func setKeyword(_ id: UUID, _ keyword: String) {
        let normalized = Clip.normalizeKeyword(keyword)
        for i in clips.indices {
            if clips[i].id == id {
                clips[i].keyword = normalized
            } else if let normalized, clips[i].keyword == normalized {
                clips[i].keyword = nil
            }
        }
        scheduleSave()
    }

    /// Clears history but keeps anything pinned or with a keyword.
    func clearHistory() {
        clips.removeAll { !$0.isKept }
        removeUnusedImages()
        scheduleSave()
    }

    /// Removes unpinned clips older than the cutoff, and enforces `maxItems`.
    /// Forgets old clips. Pictures can have a sooner cutoff of their own. Kept clips (on a shelf, or with a
    /// keyword) stay either way.
    func prune(olderThan cutoff: Date?, imagesOlderThan imageCutoff: Date? = nil) {
        let before = clips.count
        if let cutoff { clips.removeAll { !$0.isKept && $0.date < cutoff } }
        if let imageCutoff { clips.removeAll { !$0.isKept && $0.kind == .image && $0.date < imageCutoff } }
        trim()
        guard clips.count != before else { return }
        removeUnusedImages()
        scheduleSave()
    }

    private func trim() {
        var unpinned = 0
        var keep: [Clip] = []
        for clip in clips {
            if !clip.isKept {
                unpinned += 1
                if unpinned > maxItems { continue }
            }
            keep.append(clip)
        }
        guard keep.count != clips.count else { return }
        clips = keep
        removeUnusedImages()
    }

    private func removeUnusedImages() {
        let used = Set(clips.flatMap { [$0.imageName, $0.linkImageName].compactMap { $0 } })
        let files = (try? FileManager.default.contentsOfDirectory(atPath: imagesDirectory.path)) ?? []
        for name in files where !used.contains(name) {
            try? FileManager.default.removeItem(at: imagesDirectory.appendingPathComponent(name))
        }
    }

    // MARK: Images

    /// Saves PNG data under a name taken from its hash, so the same image is stored once. With `optimizeImages`
    /// on it is saved as HEIC when that is smaller.
    func storeImage(_ png: Data) -> String {
        let stem = String(SHA256.hash(data: png).map { String(format: "%02x", $0) }.joined().prefix(32))
        for ext in ["png", "heic"] {
            let name = "\(stem).\(ext)"
            if FileManager.default.fileExists(atPath: imagesDirectory.appendingPathComponent(name).path) {
                return name
            }
        }
        if optimizeImages, let heic = ImageOptimizer.heic(from: png) {
            let name = "\(stem).heic"
            try? heic.write(to: imagesDirectory.appendingPathComponent(name), options: .atomic)
            return name
        }
        let name = "\(stem).png"
        try? png.write(to: imagesDirectory.appendingPathComponent(name), options: .atomic)
        return name
    }

    /// Re-encodes images already stored as PNG to HEIC where that is smaller, and points clips at the new files.
    /// Returns the bytes saved.
    @discardableResult
    func optimizeStoredImages() async -> Int {
        let directory = imagesDirectory
        let names = Set(clips.flatMap { [$0.imageName, $0.linkImageName].compactMap { $0 } }).filter {
            $0.hasSuffix(".png")
        }
        let results = await Task.detached(priority: .utility) { () -> [String: (name: String, saved: Int)] in
            var done: [String: (name: String, saved: Int)] = [:]
            for name in names {
                let url = directory.appendingPathComponent(name)
                guard let png = try? Data(contentsOf: url), let heic = ImageOptimizer.heic(from: png) else { continue }
                let newName = (name as NSString).deletingPathExtension + ".heic"
                guard (try? heic.write(to: directory.appendingPathComponent(newName), options: .atomic)) != nil
                else { continue }
                done[name] = (newName, png.count - heic.count)
            }
            return done
        }.value
        guard !results.isEmpty, directory == imagesDirectory else { return 0 }
        for i in clips.indices {
            if let name = clips[i].imageName, let new = results[name] { clips[i].imageName = new.name }
            if let name = clips[i].linkImageName, let new = results[name] { clips[i].linkImageName = new.name }
        }
        removeUnusedImages()
        scheduleSave()
        return results.values.reduce(0) { $0 + $1.saved }
    }

    func imageURL(_ name: String?) -> URL? {
        name.map { imagesDirectory.appendingPathComponent($0) }
    }

    // MARK: Pinboards

    @discardableResult
    func createPinboard(name: String) -> Pinboard {
        let board = Pinboard(name: name, colorIndex: pinboards.count % Palette.pinboard.count)
        pinboards.append(board)
        scheduleSave()
        return board
    }

    func renamePinboard(_ id: UUID, to name: String) {
        guard let i = pinboards.firstIndex(where: { $0.id == id }) else { return }
        pinboards[i].name = name
        scheduleSave()
    }

    func deletePinboard(_ id: UUID) {
        pinboards.removeAll { $0.id == id }
        for i in clips.indices { clips[i].pinboardIDs?.removeAll { $0 == id } }
        scheduleSave()
    }

    func togglePin(_ clipIDs: Set<UUID>, board: UUID) {
        let allPinned = clips.filter { clipIDs.contains($0.id) }.allSatisfy { $0.pins.contains(board) }
        for i in clips.indices where clipIDs.contains(clips[i].id) {
            var pins = clips[i].pins
            if allPinned { pins.removeAll { $0 == board } } else if !pins.contains(board) { pins.append(board) }
            clips[i].pinboardIDs = pins
        }
        scheduleSave()
    }
}
