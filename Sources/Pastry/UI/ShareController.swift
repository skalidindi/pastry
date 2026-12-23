import SwiftUI

/// AppKit provides the destinations and owns the recipient UI. Keep its delegate and any files alive through dismissal.
@MainActor
final class ShareController: NSObject, ObservableObject, @preconcurrency NSSharingServicePickerDelegate,
    NSSharingServiceDelegate
{
    weak var anchor: NSView?
    weak var qrAnchor: NSView?
    weak var panel: NSWindow?
    var onShared: () -> Void = {}
    @Published private(set) var problem: String?
    @Published private(set) var preparing = false
    private var picker: NSSharingServicePicker?
    private var service: NSSharingService?
    private var export: ShareExport?
    private var preparation: Task<Void, Never>?

    var active: Bool { preparing || picker != nil || service != nil || problem != nil }

    func start(_ format: ShareFormat, clips: [Clip], store: ClipStore) {
        guard !active else { return }
        do {
            let items = try ShareContent.items(clips, images: store.imagesDirectory)
            switch format {
            case .original:
                present(ShareContent.nativeItems(items))
            case .airDrop:
                let values = ShareContent.nativeItems(items)
                guard let airDrop = NSSharingService(named: .sendViaAirDrop), airDrop.canPerform(withItems: values)
                else { throw ShareFailure.incompatible }
                service = airDrop
                airDrop.delegate = self
                airDrop.perform(withItems: values)
            case .qr:
                let text = try ShareContent.joinedText(clips)
                guard let image = QRCode.image(for: text, side: 512) else { throw ShareFailure.tooLarge }
                present([image])
            case .image:
                let text = try ShareContent.joinedText(clips)
                let scheme: ColorScheme =
                    panel?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .dark : .light
                let image = try ShareArtwork.render(text, code: clips.allSatisfy(\.isCode), scheme: scheme)
                present([image])
            case .file:
                let text = try ShareContent.joinedText(clips)
                let files = try ShareExport()
                export = files
                present([try files.write(Data(text.utf8), extension: ShareExport.fileExtension(for: text))])
            case .archive:
                try prepareArchive(items)
            }
        } catch { fail(error) }
    }

    private func prepareArchive(_ items: [ShareContent]) throws {
        let files = try ShareExport()
        preparing = true
        let work = Task.detached(priority: .userInitiated) { try files.archive(items) }
        preparation = Task { [weak self] in
            let result = await withTaskCancellationHandler {
                await work.result
            } onCancel: {
                work.cancel()
            }
            guard let self, !Task.isCancelled else { return }
            preparation = nil
            preparing = false
            do {
                export = files
                present([try result.get()])
            } catch { fail(error) }
        }
    }

    private func present(_ values: [Any]) {
        guard let panel, panel.isVisible, let view = qrAnchor ?? anchor ?? panel.contentView else {
            dismiss()
            return
        }
        let picker = NSSharingServicePicker(items: values)
        self.picker = picker
        picker.delegate = self
        let edge: NSRectEdge = panel.frame.midY < (panel.screen?.frame.midY ?? 0) ? .maxY : .minY
        picker.show(relativeTo: view.bounds, of: view, preferredEdge: edge)
    }

    func dismiss() {
        preparation?.cancel()
        preparation = nil
        preparing = false
        problem = nil
        picker?.delegate = nil
        picker?.close()
        picker = nil
        if service == nil { export = nil }
    }

    private func fail(_ error: Error) {
        service = nil
        dismiss()
        if panel?.isVisible == true { panel?.makeKey() }
        if (error as NSError).code == NSUserCancelledError { return }
        Log.app.error("Sharing failed")
        switch error {
        case ShareFailure.incompatible:
            problem = String(
                localized: "This sharing option can’t send the entire selection. Try another format or destination.")
        case ShareFailure.tooLarge:
            problem = String(localized: "Too much text for an image. Share it as a file instead.")
        default:
            problem = String(localized: "Couldn’t share all items. Check that the files are available and try again.")
        }
    }

    func sharingServicePicker(
        _ picker: NSSharingServicePicker, sharingServicesForItems _: [Any],
        proposedSharingServices services: [NSSharingService]
    ) -> [NSSharingService] {
        if services.isEmpty {
            Task { @MainActor [weak self, weak picker] in
                guard let self, let picker, picker === self.picker else { return }
                self.fail(ShareFailure.incompatible)
            }
        }
        return services
    }

    func sharingServicePicker(_: NSSharingServicePicker, delegateFor _: NSSharingService) -> (
        any NSSharingServiceDelegate
    )? {
        self
    }

    func sharingServicePicker(_ picker: NSSharingServicePicker, didChoose service: NSSharingService?) {
        guard picker === self.picker else { return }
        self.picker = nil
        self.service = service
        if service == nil {
            export = nil
            if panel?.isVisible == true { panel?.makeKey() }
        }
    }

    func sharingService(_: NSSharingService, didShareItems _: [Any]) {
        service = nil
        export = nil
        onShared()
    }

    func sharingService(_: NSSharingService, didFailToShareItems _: [Any], error: any Error) {
        fail(error)
    }
}

struct ShareArtwork: View {
    let text: String
    let code: Bool
    let scheme: ColorScheme

    var body: some View {
        Group {
            if code {
                Text(CodeHighlighter.highlight(text, colors: .forScheme(scheme)))
            } else {
                Text(verbatim: text)
            }
        }
        .font(.system(size: code ? 19 : 24, weight: .medium, design: code ? .monospaced : .rounded))
        .lineSpacing(6)
        .foregroundStyle(.primary)
        .frame(width: 576, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(36)
        .background(Colors.card, in: RoundedRectangle(cornerRadius: 26))
        .elevation(.card)
        .padding(32)
        .background(
            LinearGradient(
                colors: [Colors.selection, Colors.accent.opacity(0.35)], startPoint: .topLeading,
                endPoint: .bottomTrailing)
        )
        .background(Colors.page)
        .environment(\.colorScheme, scheme)
    }

    static func render(_ text: String, code: Bool, scheme: ColorScheme) throws -> NSImage {
        guard text.utf8.count <= 12000, text.filter({ $0.isNewline }).count < 100 else { throw ShareFailure.tooLarge }
        let renderer = ImageRenderer(content: Self(text: text, code: code, scheme: scheme))
        renderer.scale = 2
        guard let image = renderer.nsImage else { throw ShareFailure.tooLarge }
        return image
    }
}

/// A transparent AppKit anchor behind the SwiftUI button, including when invoked by keyboard.
struct ShareAnchor: NSViewRepresentable {
    let sharing: ShareController
    var qr = false

    func makeNSView(context _: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context _: Context) {
        if qr { sharing.qrAnchor = view } else { sharing.anchor = view }
    }
}

struct ShareStatus: View {
    @ObservedObject var sharing: ShareController

    var body: some View {
        if sharing.preparing || sharing.problem != nil {
            Dialog(width: 360, onDismiss: sharing.dismiss) {
                if let problem = sharing.problem {
                    Text(verbatim: problem).multilineTextAlignment(.center)
                    Button("Done", action: sharing.dismiss)
                } else {
                    ProgressView()
                    Button("Cancel", action: sharing.dismiss)
                }
            }
        }
    }
}
