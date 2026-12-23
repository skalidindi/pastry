import Foundation

/// Fake history for `--demo` and `--snapshot`. Never written to the real store.
@MainActor
enum SampleData {
    static func makeStore() -> ClipStore {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("pastry-demo-\(ProcessInfo.processInfo.processIdentifier)", isDirectory: true)
        let store = ClipStore(directory: dir, persists: false)
        let now = Date()

        func wallpaper(_ file: String) -> (name: String, width: Int, height: Int)? {
            let source = URL(fileURLWithPath: "/System/Library/Desktop Pictures/\(file)")
            let name = "sample-" + file.replacingOccurrences(of: " ", with: "-")
            let target = store.imagesDirectory.appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: target.path) {
                try? FileManager.default.copyItem(at: source, to: target)
            }
            guard let size = ImageCache.pixelSize(target) else { return nil }
            return (name, size.0, size.1)
        }

        let boards = [
            Pinboard(name: "Trip", colorIndex: 0),
            Pinboard(name: "Launch", colorIndex: 1),
            Pinboard(name: "Swift", colorIndex: 3),
        ]

        var clips: [Clip] = []
        func add(_ kind: ClipKind, from app: String, minutesAgo: Double, _ configure: (inout Clip) -> Void) {
            var clip = Clip(kind: kind)
            clip.sourceBundleID = app
            clip.date = now.addingTimeInterval(-minutesAgo * 60)
            configure(&clip)
            clips.append(clip)
        }

        add(.image, from: "com.apple.mail", minutesAgo: 12) {
            if let w = wallpaper("Sonoma.heic") {
                $0.imageName = w.name
                $0.pixelWidth = w.width
                $0.pixelHeight = w.height
            }
        }
        add(.text, from: "com.apple.iWork.Pages", minutesAgo: 240) {
            $0.text = """
                Release notes draft
                Pastry 1.2 adds shelves you can share between Macs with AirDrop, a faster search index, and a \
                command for AI tools that reads your history without it ever leaving this machine.
                """
            $0.keyword = "notes"
            $0.sourceURL = "https://www.example.com/pastry"
        }
        add(.link, from: "com.apple.MobileSMS", minutesAgo: 2 * 1440) {
            $0.text = "https://maps.apple.com/?address=Lisbon,%20Portugal&q=Time%20Out%20Market"
            $0.linkTitle = "Time Out Market Lisboa"
            if let w = wallpaper("iMac Blue.heic") { $0.linkImageName = w.name }
            $0.pinboardIDs = [boards[0].id]
        }
        add(.text, from: "com.apple.Terminal", minutesAgo: 14 * 1440) {
            $0.text = """
                struct Point: Hashable {
                    var x = 0.0
                    var y = 0.0

                    var length: Double {
                        (x * x + y * y)
                            .squareRoot()
                    }
                }
                """
            $0.pinboardIDs = [boards[2].id]
        }
        add(.file, from: "com.apple.finder", minutesAgo: 3 * 1440) {
            $0.filePaths = [NSHomeDirectory() + "/Documents/taxes/2026-receipts.zip"]
        }
        add(.color, from: "com.figma.Desktop", minutesAgo: 4 * 1440) {
            $0.text = "#5E5CE6"
        }
        add(.text, from: "com.apple.Notes", minutesAgo: 6 * 1440) {
            $0.text = """
                Launch checklist
                Ship the beta to testers by Thursday at 4 pm, then post the changelog and update the Homebrew cask. \
                Ping the docs channel once screenshots are re-recorded.

                Venue for the launch dinner:
                Rua da Boavista 82, Lisbon
                """
            $0.pinboardIDs = [boards[1].id]
        }
        add(.image, from: "com.apple.Safari", minutesAgo: 8 * 1440) {
            if let w = wallpaper("iMac Orange.heic") {
                $0.imageName = w.name
                $0.pixelWidth = w.width
                $0.pixelHeight = w.height
            }
        }
        add(.link, from: "com.tinyspeck.slackmacgap", minutesAgo: 9 * 1440) {
            $0.text = "https://www.swift.org/documentation/concurrency"
            $0.linkTitle = "Swift Concurrency — Swift.org"
            if let w = wallpaper("Mac Purple.heic") { $0.linkImageName = w.name }
        }

        store.replaceAll(clips, pinboards: boards)
        return store
    }
}
