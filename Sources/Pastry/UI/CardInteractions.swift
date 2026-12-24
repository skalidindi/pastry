import SwiftUI

// MARK: Context menu

struct CardMenu: View {
    @ObservedObject var model: StripModel
    let clip: Clip

    var body: some View {
        // Mirrors the keyboard: Return pastes the default way, Shift-Return the other way.
        let plainByDefault = Preferences.shared.plainByDefault(for: model.targetBundleID)
        Button {
            act(.paste(plain: PasteService.isPlain(alternate: false, plainByDefault: plainByDefault)))
        } label: {
            Label("Paste to \(model.targetAppName)", systemImage: "doc.on.clipboard")
        }
        .keyboardShortcut(.return, modifiers: [])
        Button {
            act(.paste(plain: PasteService.isPlain(alternate: true, plainByDefault: plainByDefault)))
        } label: {
            if plainByDefault {
                Label("Paste with Formatting", systemImage: "textformat")
            } else {
                Label("Paste as Plain Text", systemImage: "text.alignleft")
            }
        }
        .keyboardShortcut(.return, modifiers: .shift)
        let transforms = TextTransform.available(for: transformInput)
        if !transforms.isEmpty {
            Menu {
                ForEach(Array(transforms.enumerated()), id: \.offset) { index, group in
                    if index > 0 { Divider() }
                    ForEach(group) { transform in
                        Button(transform.title) { act(.pasteTransformed(transform)) }
                    }
                }
            } label: {
                Label("Paste Transformed", systemImage: "wand.and.stars")
            }
        }
        if model.selection.count > 1 {
            Menu {
                ForEach(MergeSeparator.allCases) { separator in
                    Button(separator.title) { act(.pasteMerged(separator)) }
                }
            } label: {
                Label("Paste Merged (\(model.selection.count))", systemImage: "rectangle.stack")
            }
            Button {
                act(.pasteStack)
            } label: {
                Label("Paste as Stack (\(model.selection.count))", systemImage: "square.stack")
            }
        }
        Button {
            act(.copy)
        } label: {
            Label("Copy", systemImage: "doc.on.doc")
        }
        .keyboardShortcut("c", modifiers: .command)

        Divider()

        if [.text, .link, .color].contains(clip.kind) {
            Button {
                act(.edit)
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            .keyboardShortcut("e", modifiers: .command)
        }
        Button {
            act(.rename)
        } label: {
            Label("Rename", systemImage: "character.cursor.ibeam")
        }
        .keyboardShortcut("r", modifiers: .command)
        Button {
            act(.setKeyword)
        } label: {
            Label(clip.keyword == nil ? "Add Keyword…" : "Change Keyword…", systemImage: "number")
        }
        .keyboardShortcut("k", modifiers: .command)
        Button(role: .destructive) {
            act(.delete)
        } label: {
            Label("Delete", systemImage: "trash")
        }
        .keyboardShortcut(.delete, modifiers: [])

        Divider()

        Menu {
            ForEach(model.store.pinboards) { board in
                Toggle(isOn: Binding(get: { clip.pins.contains(board.id) }, set: { _ in act(.pin(board.id)) })) {
                    Label {
                        Text(board.name)
                    } icon: {
                        Image(nsImage: Palette.dot(Palette.pinboardColor(board.colorIndex)))
                    }
                }
            }
            if !model.store.pinboards.isEmpty { Divider() }
            Button("New Shelf…") { act(.newPinboard) }
        } label: {
            Label("Add to Shelf", systemImage: "square.stack.3d.up")
        }

        if model.selection.count == 1 || !model.selection.contains(clip.id), let text = clip.qrText,
            QRCode.canEncode(text)
        {
            Button {
                act(.showQR)
            } label: {
                Label("Show QR Code", systemImage: "qrcode")
            }
        }

        if clip.kind == .image, let text = clip.recognizedText, !text.isEmpty {
            Button {
                act(.copyImageText)
            } label: {
                Label("Copy Text from Image", systemImage: "text.viewfinder")
            }
        }

        if clip.kind == .text, Preferences.shared.smartActions {
            let actions = SmartAction.detect(in: clip.text ?? "")
            if !actions.isEmpty {
                Divider()
                ForEach(actions, id: \.self) { action in
                    Button {
                        act(.smart(action))
                    } label: {
                        Label(action.title, systemImage: action.symbol)
                    }
                }
            }
        }
        if clip.kind == .color {
            Menu {
                ForEach(ColorCode.allCases) { code in
                    Button(code.title) { act(.copyColor(code)) }
                }
            } label: {
                Label("Copy Color As", systemImage: "paintpalette")
            }
        }

        Divider()

        Button {
            act(.quickLook)
        } label: {
            Label("Quick Look", systemImage: "eye")
        }
        .keyboardShortcut(.space, modifiers: [])
        if clip.kind == .link || clip.kind == .file {
            Button {
                act(.open)
            } label: {
                Label("Open", systemImage: "arrow.up.forward.app")
            }
            .keyboardShortcut("o", modifiers: .command)
        }
        if let page = clip.sourcePage {
            Button {
                act(.openSource)
            } label: {
                Label("Open \(page.host() ?? "Source Page")", systemImage: "safari")
            }
        }
        if clip.kind == .file {
            Button {
                act(.reveal)
            } label: {
                Label("Show in Finder", systemImage: "folder")
            }
        }
        Divider()
        let targets = model.selection.contains(clip.id) ? model.selectedClips : [clip]
        Button {
            model.sharing.start(.original, clips: targets, store: model.store)
        } label: {
            Label("Share", systemImage: "square.and.arrow.up")
        }
        .keyboardShortcut("s", modifiers: .command)
        Menu {
            ShareOptions(model: model, clips: targets)
        } label: {
            Label("Share As", systemImage: "square.and.arrow.up.on.square")
        }
    }

    /// The text a transform would change: the selection if this card is in it, else just this card.
    private var transformInput: String {
        let clips = model.selection.contains(clip.id) ? model.selectedClips : [clip]
        guard clips.allSatisfy({ [.text, .link, .color].contains($0.kind) }) else { return "" }
        return clips.map(PasteService.plainText(for:)).joined(separator: "\n")
    }

    private func act(_ action: StripAction) {
        model.ensureSelected(clip.id)
        model.perform(action)
    }
}

private struct ShareOptions: View {
    let model: StripModel
    let clips: [Clip]

    var body: some View {
        Button {
            share(.airDrop)
        } label: {
            Label("AirDrop", systemImage: "antenna.radiowaves.left.and.right")
        }
        .keyboardShortcut("s", modifiers: [.command, .shift])
        if let text = try? ShareContent.joinedText(clips) {
            Button {
                share(.image)
            } label: {
                Label("Image", systemImage: "photo")
            }
            Button {
                share(.file)
            } label: {
                Label("File", systemImage: "doc")
            }
            if QRCode.canEncode(text) {
                Button {
                    share(.qr)
                } label: {
                    Label("QR Code", systemImage: "qrcode")
                }
            }
        }
        Button {
            share(.archive)
        } label: {
            Label("ZIP", systemImage: "doc.zipper")
        }
    }

    private func share(_ format: ShareFormat) {
        model.sharing.start(format, clips: clips, store: model.store)
    }
}

struct CardActions: View {
    @Environment(\.snapshotMode) private var snapshotMode
    @ObservedObject var model: StripModel
    let clip: Clip

    var body: some View {
        HStack(spacing: Space.s) {
            chip(
                String(localized: "Paste to \(model.targetAppName)"), symbol: "return",
                help: "Paste to \(model.targetAppName) (Return)"
            ) {
                act(
                    .paste(
                        plain: PasteService.isPlain(
                            alternate: false,
                            plainByDefault: Preferences.shared.plainByDefault(for: model.targetBundleID))))
            }
            chip(String(localized: "Copy"), symbol: "doc.on.doc", help: "Copy (⌘C)") { act(.copy) }
            if model.selection.count > 1 {
                let stackTitle = String(localized: "Paste as Stack (\(model.selection.count))")
                chip(stackTitle, symbol: "square.stack", help: stackTitle) { act(.pasteStack) }
            } else if let extra {
                let title =
                    if case .smart(.addToCalendar) = extra.action {
                        String(localized: "Add to Calendar")
                    } else { extra.help }
                chip(title, symbol: extra.symbol, help: extra.help) { act(extra.action) }
            }
            chip(String(localized: "Share"), symbol: "square.and.arrow.up", help: String(localized: "Share (⌘S)")) {
                model.sharing.start(.original, clips: model.selectedClips, store: model.store)
            }
            .accessibilityIdentifier("share-selection")
            .background {
                if !snapshotMode { ShareAnchor(sharing: model.sharing) }
            }
            .contextMenu { ShareOptions(model: model, clips: model.selectedClips) }
        }
        .padding(3)
        .glassCapsule(interactive: true)
    }

    /// The action that suits this kind of clip best.
    private var extra: (symbol: String, help: String, action: StripAction)? {
        switch clip.kind {
        case .link: ("safari", String(localized: "Open in Browser"), .open)
        case .image, .file: ("eye", String(localized: "Quick Look (Space)"), .quickLook)
        case .color: ("pencil", String(localized: "Edit"), .edit)
        case .text:
            if Preferences.shared.smartActions, !clip.isCode, let smart = SmartAction.detect(in: clip.text ?? "").first
            {
                (smart.symbol, smart.title, .smart(smart))
            } else {
                ("pencil", String(localized: "Edit"), .edit)
            }
        }
    }

    private func chip(
        _ title: String, symbol: String, help: String, action: @escaping () -> Void
    )
        -> some View
    {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                Text(title).lineLimit(1)
            }
            .font(Typography.bodyStrong)
            .padding(.horizontal, Space.m)
            .frame(minWidth: 30, minHeight: 30)
            .contentShape(Capsule())
        }
        .buttonStyle(ChipButtonStyle())
        .help(help)
        .accessibilityLabel(help)
    }

    private func act(_ action: StripAction) {
        model.ensureSelected(clip.id)
        model.perform(action)
    }
}

/// What follows the pointer while a card is dragged: the card alone with an accent ring,
/// rounded corners, and no strip background or neighbors behind it.
struct DragPreview: View {
    let clip: Clip
    let store: ClipStore
    let now: Date

    var body: some View {
        ClipCard(clip: clip, store: store, now: now)
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous)
                    .strokeBorder(Color.accentColor, lineWidth: 4)
            }
            .scaleEffect(0.8)
            .frame(width: Metrics.cardWidth * 0.8, height: Metrics.cardHeight * 0.8)
            .contentShape(.dragPreview, RoundedRectangle(cornerRadius: Metrics.corner * 0.8, style: .continuous))
    }
}

@MainActor
enum DragProvider {
    static func provider(for clip: Clip, store: ClipStore) -> NSItemProvider {
        switch clip.kind {
        case .image:
            if let url = store.imageURL(clip.imageName), let provider = NSItemProvider(contentsOf: url) {
                return provider
            }
        case .file:
            if let url = clip.fileURLs.first, let provider = NSItemProvider(contentsOf: url) { return provider }
        case .link:
            if let url = clip.linkURL { return NSItemProvider(object: url as NSURL) }
        case .text, .color:
            break
        }
        return NSItemProvider(object: (clip.text ?? "") as NSString)
    }
}
