import AppKit
import LinkPresentation

/// Fetches a link's title and preview image once, then stores them on the clip.
@MainActor
final class LinkPreviewLoader {
    static let shared = LinkPreviewLoader()
    private var attempted: Set<UUID> = []

    func loadIfNeeded(_ clip: Clip, store: ClipStore) {
        guard clip.kind == .link, clip.linkTitle == nil, !attempted.contains(clip.id),
            let url = clip.linkURL, !CapturePolicy.containsSecret(url.absoluteString)
        else { return }
        attempted.insert(clip.id)
        let id = clip.id
        let provider = LPMetadataProvider()
        provider.timeout = 12
        provider.startFetchingMetadata(for: url) { metadata, _ in
            let title = metadata?.title ?? url.host ?? url.absoluteString
            let imageProvider = metadata?.imageProvider ?? metadata?.iconProvider
            let isIcon = metadata?.imageProvider == nil
            Task { @MainActor in store.update(id) { $0.linkTitle = title } }
            imageProvider?.loadObject(ofClass: NSImage.self) { object, _ in
                guard let image = object as? NSImage, let tiff = image.tiffRepresentation,
                    let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
                else { return }
                Task { @MainActor in
                    let name = store.storeImage(png)
                    store.update(id) {
                        $0.linkImageName = name
                        $0.linkImageIsIcon = isIcon
                    }
                }
            }
        }
    }
}
