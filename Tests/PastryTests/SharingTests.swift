import AppKit
import Testing

@testable import Pastry

@MainActor
@Suite("Sharing")
struct SharingTests {
    private func text(_ value: String) -> Clip {
        var clip = Clip(kind: .text)
        clip.text = value
        return clip
    }

    @Test func selectionOrderAndFormatting() throws {
        let files = try ShareExport()
        let store = ClipStore(directory: files.directory, persists: false)
        let first = text("First")
        var second = text("Second")
        second.rtf = Data(#"{\rtf1\ansi\b Second}"#.utf8)
        store.replaceAll([first, second], pinboards: [])
        let model = StripModel(store: store)
        model.selection = [second.id, first.id]
        let items = try ShareContent.items(model.selectedClips, images: store.imagesDirectory)
        let native = ShareContent.nativeItems(items)
        #expect(native.count == 1)
        let combined = try #require(native.first as? NSAttributedString)
        #expect(combined.string == "Second\nFirst")
        #expect(combined.attribute(.font, at: 0, effectiveRange: nil) != nil)
        #expect(model.selection == [second.id, first.id])
    }

    @Test func allFilesAndLinksStayInOrder() throws {
        let files = try ShareExport()
        let a = try files.write(Data([1]), extension: "png")
        let b = try files.write(Data([2]), extension: "pdf")
        var clip = Clip(kind: .file)
        clip.filePaths = [b.path, a.path]
        var image = Clip(kind: .image)
        image.imageName = a.lastPathComponent
        var link = Clip(kind: .link)
        link.text = "https://example.org"
        let items = try ShareContent.items([clip, link, image, text("Last")], images: files.directory)
        let native = ShareContent.nativeItems(items)
        let target = try #require(link.linkURL)
        #expect(native.compactMap { $0 as? URL } == [b, a, target, a])
        #expect(native.last as? String == "Last")
        try FileManager.default.removeItem(at: b)
        #expect(throws: ShareFailure.self) {
            try ShareContent.items([text("First"), clip], images: files.directory)
        }
    }

    @Test func localLinksAreText() throws {
        var link = Clip(kind: .link)
        link.text = "file:///etc/hosts"
        let items = try ShareContent.items([link], images: FileManager.default.temporaryDirectory)
        #expect(ShareContent.nativeItems(items).first as? String == link.text)
    }

    @Test func textAndCodeFiles() throws {
        let code = "func demo() {\n    print(42)\n}\n"
        let joined = try ShareContent.joinedText([text(code), text("Tail")])
        #expect(joined == code + "\nTail")
        #expect(ShareExport.fileExtension(for: code) == "swift")
        #expect(ShareExport.fileExtension(for: "# Heading") == "md")
        #expect(ShareExport.fileExtension(for: "Notes") == "txt")
        let files = try ShareExport()
        let url = try files.write(Data(code.utf8), extension: "swift")
        #expect(try String(contentsOf: url, encoding: .utf8) == code)
    }

    @Test func archiveIncludesEveryItemAndCleansUp() throws {
        let directory: URL
        do {
            let files = try ShareExport()
            directory = files.directory
            let url = try files.write(Data([1, 2]), extension: "bin")
            let zip = try files.archive([.file(url), .text("Hello", rtf: nil), .file(url)])
            let unpacked = directory.appendingPathComponent("unpacked")
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            task.arguments = ["-x", "-k", zip.path, unpacked.path]
            try task.run()
            task.waitUntilExit()
            #expect(task.terminationStatus == 0)
            for name in ["0001-Pastry.bin", "0003-Pastry.bin"] {
                #expect(try Data(contentsOf: unpacked.appendingPathComponent(name)) == Data([1, 2]))
            }
            #expect(try String(contentsOf: unpacked.appendingPathComponent("0002.txt"), encoding: .utf8) == "Hello")
        }
        #expect(!FileManager.default.fileExists(atPath: directory.path))
    }

    @Test func imageUsesBothAppearancesAndRejectsOversize() throws {
        let light = try ShareArtwork.render("Hello", code: false, scheme: .light)
        let dark = try ShareArtwork.render("Hello", code: false, scheme: .dark)
        #expect(light.size == dark.size)
        #expect(light.tiffRepresentation != dark.tiffRepresentation)
        #expect(throws: ShareFailure.self) {
            try ShareArtwork.render(String(repeating: "x", count: 12001), code: true, scheme: .dark)
        }
    }
}
