import SwiftUI

// MARK: Empty state and editor

struct EmptyState: View {
    @ObservedObject var model: StripModel

    var body: some View {
        let (icon, title, subtitle): (String, LocalizedStringKey, LocalizedStringKey) =
            if model.findingRelated {
                ("magnifyingglass", "Finding related clips…", "")
            } else if model.hasSearch {
                ("magnifyingglass", "No matches", "Try other words, or remove a filter.")
            } else if model.tab == .suggested {
                ("sparkles", "No suggestions", "Open Clipboard to see your history.")
            } else if case .pinboard = model.tab {
                (
                    "square.stack.3d.up", "This shelf is empty",
                    "Right-click a card and choose Add to Shelf. Items here are never removed."
                )
            } else {
                ("doc.on.clipboard", "Your clipboard is empty", "Copy something and it shows up here.")
            }
        VStack(spacing: Space.s) {
            Image(systemName: icon)
                .font(Typography.iconHero)
                .foregroundStyle(.tertiary)
                .padding(.bottom, Space.xs)
            Text(title).font(Typography.title)
            Text(subtitle).font(Typography.body).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct EditorOverlay: View {
    @ObservedObject var model: StripModel
    let state: EditorState
    @StateObject private var draft: Box<String>
    @FocusState private var focused: Bool

    init(model: StripModel, state: EditorState, initialText: String) {
        self.model = model
        self.state = state
        _draft = StateObject(wrappedValue: Box(initialText))
    }

    private var text: String { draft.value }

    var body: some View {
        Dialog(alignment: .leading, width: isMultiline ? 560 : 360, onDismiss: close) {
            Text(title).font(Typography.title)
            if isMultiline {
                TextEditor(text: $draft.value)
                    .font(isCode ? Typography.mono : Typography.body)
                    .scrollContentBackground(.hidden)
                    .padding(Space.s)
                    .frame(height: 190)
                    .fieldSurface()
                    .focused($focused)
            } else {
                TextField(placeholder, text: $draft.value)
                    .textFieldStyle(.plain)
                    .font(Typography.body)
                    .padding(10)
                    .fieldSurface()
                    .focused($focused)
                    .onSubmit { model.commitEditor(state, text: text) }
            }
            HStack {
                Spacer()
                Button("Cancel") { model.editor = nil }
                    .keyboardShortcut(.cancelAction)
                    .buttonStyle(PillButtonStyle(prominent: false))
                Button(isMultiline ? "Save  ⌘↩" : "Save") { model.commitEditor(state, text: text) }
                    .keyboardShortcut(isMultiline ? KeyboardShortcut(.return, modifiers: .command) : .defaultAction)
                    .buttonStyle(PillButtonStyle(prominent: true))
            }
        }
        // Right after appearing the field isn't in the window yet, so focus it on the next turn. Without this the
        // search field keeps the cursor.
        .task {
            try? await Task.sleep(nanoseconds: 50_000_000)
            focused = true
        }
    }

    private func close() { model.editor = nil }

    private var isMultiline: Bool {
        switch state {
        case .editClip, .newText: true
        default: false
        }
    }

    private var isCode: Bool {
        if case .editClip(let id) = state { return model.store.clip(id)?.isCode ?? false }
        return false
    }

    private var title: String {
        switch state {
        case .renameClip: String(localized: "Rename")
        case .setKeyword: String(localized: "Keyword")
        case .editClip: String(localized: "Edit")
        case .newText: String(localized: "New Text Item")
        case .newPinboard: String(localized: "New Shelf")
        case .renamePinboard: String(localized: "Rename Shelf")
        case .showQR: String(localized: "QR Code")
        }
    }

    private var placeholder: String {
        switch state {
        case .renameClip: "Title"
        case .setKeyword: "Type this in search to find it first, like sig"
        default: "Name"
        }
    }
}

/// A clip as a QR code, large enough to point a phone at.
struct QROverlay: View {
    @ObservedObject var model: StripModel
    let clipID: UUID

    private var text: String { model.store.clip(clipID)?.qrText ?? "" }
    private func close() { model.editor = nil }

    var body: some View {
        Dialog(onDismiss: close) {
            let side: CGFloat = model.compact ? 176 : 240
            if let image = QRCode.image(for: text, side: side) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.none)
                    .frame(width: side, height: side)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
                    .accessibilityLabel("QR code")
                    .accessibilityValue(text)
            }
            Text(text)
                .font(Typography.subtitle)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .truncationMode(.middle)
                .frame(width: 240)
            HStack {
                Button {
                    if let clip = model.store.clip(clipID) {
                        model.sharing.start(.qr, clips: [clip], store: model.store)
                    }
                } label: {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(PillButtonStyle(prominent: false))
                .background(ShareAnchor(sharing: model.sharing, qr: true))
                Button("Done") { model.editor = nil }
                    .keyboardShortcut(.cancelAction)
                    .buttonStyle(PillButtonStyle(prominent: true))
            }
        }
    }
}

extension EditorState {
    /// Edited in place, not in a dialog: the new-shelf name is typed where the + button was.
    var isInline: Bool {
        if case .newPinboard = self { return true }
        return false
    }
}
