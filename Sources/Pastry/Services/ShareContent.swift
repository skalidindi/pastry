import AppKit

enum ShareFormat {
    case original, airDrop, image, qr, file, archive
}

enum ShareFailure: Error {
    case missing, incompatible, tooLarge
}

/// The snapshot of the user's selection. Never pass a Clip (or its history metadata) to a service.
enum ShareContent: Sendable {
    case text(String, rtf: Data?)
    case link(URL)
    case file(URL)

    static func items(_ clips: [Clip], images: URL) throws -> [Self] {
        guard !clips.isEmpty else { throw ShareFailure.missing }
        return try clips.flatMap { clip -> [Self] in
            switch clip.kind {
            case .file:
                guard let paths = clip.filePaths, !paths.isEmpty, paths.allSatisfy({ $0.hasPrefix("/") }) else {
                    throw ShareFailure.missing
                }
                return try clip.fileURLs.map(checkedFile)
            case .image:
                guard let name = clip.imageName, !name.isEmpty, name == (name as NSString).lastPathComponent,
                    name != ".", name != ".."
                else { throw ShareFailure.missing }
                return [try checkedFile(images.appendingPathComponent(name))]
            case .link:
                // A copied file: string must never turn into permission to send a local file.
                if let url = clip.linkURL, url.scheme != nil, !url.isFileURL { return [.link(url)] }
                fallthrough
            case .text, .color:
                guard let text = clip.text, !text.isEmpty else { throw ShareFailure.missing }
                return [.text(text, rtf: clip.kind == .text && !clip.isCode ? clip.rtf : nil)]
            }
        }
    }

    private static func checkedFile(_ url: URL) throws -> Self {
        guard FileManager.default.isReadableFile(atPath: url.path) else { throw ShareFailure.missing }
        return .file(url)
    }

    @MainActor
    private var native: Any {
        switch self {
        case .file(let url), .link(let url): return url
        case .text(let text, let rtf):
            if let rtf, let rich = NSAttributedString(rtf: rtf, documentAttributes: nil), rich.string == text {
                return rich
            }
            return text
        }
    }

    @MainActor
    static func nativeItems(_ items: [Self]) -> [Any] {
        let values = items.map(\.native)
        guard values.count > 1, items.allSatisfy({ if case .text = $0 { true } else { false } }) else {
            return values
        }
        if let strings = values as? [String] { return [strings.joined(separator: "\n")] }
        let combined = NSMutableAttributedString(string: "")
        for value in values {
            if combined.length > 0 { combined.append(NSAttributedString(string: "\n")) }
            if let rich = value as? NSAttributedString {
                combined.append(rich)
            } else if let text = value as? String {
                combined.append(NSAttributedString(string: text))
            }
        }
        return [combined]
    }

    static func joinedText(_ clips: [Clip]) throws -> String {
        try clips.map { clip in
            guard [.text, .color, .link].contains(clip.kind), let text = clip.text, !text.isEmpty else {
                throw ShareFailure.missing
            }
            return text
        }.joined(separator: "\n")
    }
}

/// One private directory per share, retained until the service finishes or the picker is cancelled.
final class ShareExport: Sendable {
    let directory: URL

    init() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("Pastry-\(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    }

    deinit {
        do { try FileManager.default.removeItem(at: directory) } catch {
            Log.app.error("Could not remove temporary share files")
        }
    }

    func write(_ data: Data, extension suffix: String) throws -> URL {
        let url = directory.appendingPathComponent("Pastry").appendingPathExtension(suffix)
        try data.write(to: url)
        return url
    }

    func archive(_ items: [ShareContent]) throws -> URL {
        let folder = directory.appendingPathComponent("Clips", isDirectory: true)
        let manager = FileManager.default
        try manager.createDirectory(at: folder, withIntermediateDirectories: false)
        for (offset, item) in items.enumerated() {
            try Task.checkCancellation()
            let name = String(format: "%04d", offset + 1)
            switch item {
            case .file(let url):
                let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                guard values.isRegularFile == true, values.isSymbolicLink != true else {
                    throw ShareFailure.incompatible
                }
                try manager.copyItem(at: url, to: folder.appendingPathComponent(name + "-" + url.lastPathComponent))
            case .link(let link):
                try Data(link.absoluteString.utf8).write(to: folder.appendingPathComponent(name + ".txt"))
            case .text(let text, let rtf):
                try (rtf ?? Data(text.utf8)).write(
                    to: folder.appendingPathComponent(name + (rtf == nil ? ".txt" : ".rtf")))
            }
        }
        let output = directory.appendingPathComponent("Pastry.zip")
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        task.arguments = ["-c", "-k", "--norsrc", "--noextattr", folder.path, output.path]
        task.standardError = FileHandle.nullDevice
        try task.run()
        task.waitUntilExit()
        guard task.terminationStatus == 0 else { throw ShareFailure.missing }
        try manager.removeItem(at: folder)
        return output
    }

    static func fileExtension(for text: String) -> String {
        let sample = String(text.prefix(2000)).trimmingCharacters(in: .whitespacesAndNewlines)
        if sample.hasPrefix("# ") || sample.hasPrefix("## ") { return "md" }
        if sample.hasPrefix("{") || sample.hasPrefix("["),
            (try? JSONSerialization.jsonObject(with: Data(text.utf8))) != nil
        {
            return "json"
        }
        if sample.hasPrefix("import Swift") || sample.hasPrefix("import Foundation") || sample.hasPrefix("func ") {
            return "swift"
        }
        if sample.hasPrefix("def ") || sample.hasPrefix("from ") && sample.contains(" import ") { return "py" }
        if sample.hasPrefix("function ") || sample.hasPrefix("const ") { return "js" }
        if sample.uppercased().hasPrefix("SELECT ") { return "sql" }
        return "txt"
    }
}
