import Foundation

/// One file holding history, pinboards, and images, for moving Pastry to another Mac or keeping a backup.
/// JSON, with images inlined as Base64 so the file stands alone.
struct HistoryArchive: Codable {
    static let currentVersion = 1

    var version = Self.currentVersion
    var exportedAt = Date()
    var clips: [Clip]
    var pinboards: [Pinboard]
    /// Image files by name, the same names clips use in `imageName` and `linkImageName`.
    var images: [String: Data]

    enum ImportError: LocalizedError {
        case unreadable
        case newerVersion(Int)

        var errorDescription: String? {
            switch self {
            case .unreadable: "This file isn't a Pastry history export."
            case .newerVersion(let v):
                "This export is from a newer Pastry (format \(v)). Update Pastry, then try again."
            }
        }
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }

    static func decode(_ data: Data) throws -> Self {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let archive = try? decoder.decode(Self.self, from: data) else { throw ImportError.unreadable }
        guard archive.version <= currentVersion else { throw ImportError.newerVersion(archive.version) }
        return archive
    }
}

extension ClipStore {
    /// Everything worth keeping. Copies waiting to be forgotten are left out.
    func exportArchive() -> HistoryArchive {
        let kept = clips.filter { $0.expiresAt == nil || $0.isKept }
        var images: [String: Data] = [:]
        for name in Set(kept.flatMap { [$0.imageName, $0.linkImageName].compactMap { $0 } }) {
            if let url = imageURL(name), let data = try? Data(contentsOf: url) { images[name] = data }
        }
        return HistoryArchive(clips: kept, pinboards: pinboards, images: images)
    }

    /// Adds an export's clips and pinboards to the current history. Returns how many clips were new.
    @discardableResult
    func importArchive(_ archive: HistoryArchive) -> Int {
        for (name, data) in archive.images where !name.contains("/") && !name.hasPrefix(".") {
            let url = imagesDirectory.appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: url.path) { try? data.write(to: url, options: .atomic) }
        }
        return merge(archive.clips, pinboards: archive.pinboards)
    }
}
