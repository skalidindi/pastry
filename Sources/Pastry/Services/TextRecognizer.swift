import AppKit
import Combine
import Vision

/// Finds text in images with Apple's on-device text recognition. Nothing leaves the Mac.
enum TextRecognizer {
    /// The text in the image at `url`, one recognized line per line. Empty if there is none.
    static func recognize(imageAt url: URL) async -> String {
        await Task.detached(priority: .utility) {
            guard let image = NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
            else { return "" }
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            do {
                try VNImageRequestHandler(cgImage: image).perform([request])
            } catch {
                return ""
            }
            return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        }.value
    }
}

/// Recognizes text in every image clip that doesn't have it yet, one at a time, including images saved before this
/// feature existed. Results are stored on the clip so search can find them.
@MainActor
final class ImageTextIndexer {
    private let store: ClipStore
    private var subscription: AnyCancellable?
    private var isWorking = false

    init(store: ClipStore) {
        self.store = store
    }

    func start() {
        subscription = store.$clips.sink { [weak self] _ in
            // Wait for the change to land before looking for work.
            Task { @MainActor in self?.next() }
        }
    }

    private func next() {
        guard !isWorking,
            let clip = store.clips.first(where: { $0.kind == .image && $0.recognizedText == nil }),
            let url = store.imageURL(clip.imageName)
        else { return }
        isWorking = true
        Task {
            let text = await TextRecognizer.recognize(imageAt: url)
            let sensitive = CapturePolicy.containsSecret(text)
            store.update(clip.id) {
                $0.recognizedText = sensitive ? "" : text
                $0.sensitiveImage = sensitive ? true : nil
            }
            isWorking = false
            next()
        }
    }
}
