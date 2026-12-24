import SwiftUI

// MARK: Top bar

struct TopBar: View {
    @Environment(\.snapshotMode) private var snapshotMode

    @ViewBuilder private var shelfTabs: some View {
        if snapshotMode {
            PinboardTabs(model: model)
        } else {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    PinboardTabs(model: model)
                }
                .contentMargins(.horizontal, 4, for: .scrollContent)
                .frame(height: 38)
                .onChange(of: model.editor) { _, editor in
                    if editor?.isInline == true { withAnimation(Motion.ease(0.18)) { proxy.scrollTo("newShelf") } }
                }
                .onChange(of: model.tab) { _, tab in
                    withAnimation(Motion.ease(0.18)) { proxy.scrollTo(tab) }
                }
            }
        }
    }

    @ObservedObject var model: StripModel

    var body: some View {
        HStack(spacing: 18) {
            Spacer(minLength: 0)
            SearchBar(model: model)
                .frame(width: 440)
            shelfTabs.frame(maxWidth: 558, alignment: .leading)
            if model.isCapturePaused {
                Label("Capture paused", systemImage: "pause.circle.fill")
                    .font(Typography.labelStrong)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(Capsule().fill(Color.orange))
                    .help("Pastry isn't recording copies. Press ⌘T to resume.")
            }
            Spacer(minLength: 0)
        }
    }
}

struct SearchBar: View {
    @ObservedObject var model: StripModel
    @FocusState private var focused: Bool
    @Environment(\.snapshotMode) private var snapshotMode
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(Typography.iconRow)
                .foregroundStyle(.secondary)
            ForEach(model.tokens) { token in
                TokenChip(token: token) { model.tokens.removeAll { $0 == token } }
            }
            field
            if model.findingRelated {
                ProgressView().controlSize(.mini).accessibilityLabel("Finding related clips…")
            }
            if model.hasSearch {
                Button {
                    model.clearSearch()
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
                .help("Clear search")
            }
            FilterMenu(model: model)
        }
        .padding(.horizontal, Space.m)
        .frame(height: 34)
        .glassCapsule()
        // The accent ring shows while a search is active.
        .overlay { if model.hasSearch { Capsule().strokeBorder(Palette.caramel(scheme), lineWidth: 2) } }
        .onChange(of: model.focusRequest) { focused = true }
        .onAppear { focused = true }
    }

    @ViewBuilder
    private var field: some View {
        if snapshotMode {
            Text(model.query.isEmpty && model.tokens.isEmpty ? "Search" : model.query)
                .font(Typography.lead)
                .foregroundStyle(model.query.isEmpty ? .secondary : .primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            TextField(model.tokens.isEmpty ? "Search" : "", text: $model.query)
                .accessibilityIdentifier("search-field")
                .textFieldStyle(.plain)
                .font(Typography.lead)
                .focused($focused)
        }
    }

}

struct TokenIcon: View {
    let token: SearchToken
    var size: CGFloat = 14

    var body: some View {
        switch token {
        case .kind(let kind):
            Image(systemName: kind.symbol).font(.system(size: size * 0.85, weight: .medium))
        case .app(let bundleID):
            Image(nsImage: AppAppearance.icon(for: bundleID)).resizable().interpolation(.high).frame(
                width: size, height: size)
        case .date:
            Image(systemName: "calendar").font(.system(size: size * 0.85, weight: .medium))
        }
    }
}

struct TokenChip: View {
    let token: SearchToken
    let onRemove: () -> Void

    var body: some View {
        Button(action: onRemove) {
            HStack(spacing: Space.xs) {
                TokenIcon(token: token, size: 15)
                Text(token.label).font(Typography.bodyMedium)
            }
            .padding(.leading, 7)
            .padding(.trailing, 9)
            .frame(height: 26)
            .background(Capsule().fill(Colors.chip))
            .hoverFill(Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("Remove filter")
    }
}

struct SuggestionList: View {
    @ObservedObject var model: StripModel
    let suggestions: [SearchToken]
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(suggestions.enumerated()), id: \.element) { index, token in
                Button {
                    model.apply(token)
                } label: {
                    HStack(spacing: 5) {
                        TokenIcon(token: token, size: 13)
                        Text(token.label).font(Typography.label).lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 24)
                    .background(Palette.cardSurface(scheme), in: Capsule())
                    .hoverFill(Capsule())
                    .overlay {
                        if index == model.suggestionIndex {
                            Capsule().strokeBorder(Palette.caramel(scheme), lineWidth: 2)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Space.xl)
    }
}

struct FilterMenu: View {
    @ObservedObject var model: StripModel
    @Environment(\.snapshotMode) private var snapshotMode

    var body: some View {
        if snapshotMode {
            Image(systemName: "line.3.horizontal.decrease").foregroundStyle(.secondary)
        } else {
            Menu {
                Section("Type") {
                    ForEach(ClipKind.allCases) { kind in
                        Button {
                            model.apply(.kind(kind))
                        } label: {
                            Label(kind.label, systemImage: kind.symbol)
                        }
                    }
                }
                Section("Date") {
                    ForEach(DateFilter.allCases, id: \.self) { filter in
                        Button {
                            model.apply(.date(filter))
                        } label: {
                            Label(filter.label, systemImage: "calendar")
                        }
                    }
                }
                Section("App") {
                    ForEach(model.knownApps.prefix(12), id: \.self) { bundleID in
                        Button(AppAppearance.name(for: bundleID)) { model.apply(.app(bundleID)) }
                    }
                }
            } label: {
                Image(systemName: "line.3.horizontal.decrease")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .accessibilityLabel("Filter")
            .fixedSize()
            .help("Filters")
        }
    }
}

struct PinboardTabs: View {
    @ObservedObject var model: StripModel
    @Namespace private var pill

    var body: some View {
        HStack(spacing: Space.xs) {
            TabChip(title: String(localized: "Clipboard"), selected: model.tab == .history, pill: pill) {
                Image(systemName: "clock").font(Typography.iconSmall)
            } action: {
                model.tab = .history
            }
            .id(StripTab.history)
            TabChip(title: String(localized: "Suggested"), selected: model.tab == .suggested, pill: pill) {
                Image(systemName: "sparkles").font(Typography.iconSmall)
            } action: {
                model.tab = .suggested
            }
            .id(StripTab.suggested)
            .accessibilityIdentifier("suggested-tab")
            ForEach(model.store.pinboards) { board in
                TabChip(title: board.name, selected: model.tab == .pinboard(board.id), pill: pill) {
                    Circle().fill(Palette.pinboardColor(board.colorIndex)).frame(width: 9, height: 9)
                } action: {
                    model.tab = .pinboard(board.id)
                }
                .id(StripTab.pinboard(board.id))
                .contextMenu {
                    let clips = model.store.clips.filter { $0.pins.contains(board.id) }
                    Button {
                        model.sharing.start(.archive, clips: clips, store: model.store)
                    } label: {
                        Label("Share Entire Shelf as ZIP…", systemImage: "square.and.arrow.up")
                    }.disabled(clips.isEmpty)
                    Divider()
                    Button("Rename…") { model.editor = .renamePinboard(board.id) }
                    Button("Delete Shelf", role: .destructive) {
                        if model.tab == .pinboard(board.id) { model.tab = .history }
                        model.store.deletePinboard(board.id)
                    }
                }
            }

            if let state = model.editor, state.isInline {
                NewShelfField(model: model, state: state).id("newShelf").transition(
                    .opacity.combined(with: .scale(scale: 0.9, anchor: .leading)))
            } else {
                Button {
                    model.editor = .newPinboard(pinning: [])
                } label: {
                    Image(systemName: "plus")
                        .font(Typography.icon)
                        .frame(width: 34, height: 34)
                        .glassCapsule(interactive: true)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
                .help("New Shelf (⇧⌘N): a place for clips that never expire")
                .accessibilityLabel("New Shelf")
            }
        }
        .animation(Motion.ease(0.15), value: model.editor)
    }
}

/// The + button turned into a text field. Return creates the shelf, Escape or an empty click-away cancels.
private struct NewShelfField: View {
    @ObservedObject var model: StripModel
    let state: EditorState
    @StateObject private var name = Box("")
    @FocusState private var focused: Bool

    var body: some View {
        TextField("Shelf name", text: $name.value)
            .textFieldStyle(.plain)
            .font(Typography.bodyMedium)
            .focused($focused)
            .onSubmit { model.commitEditor(state, text: name.value) }
            .onExitCommand { model.editor = nil }
            .padding(.horizontal, Space.m)
            .frame(width: 150, height: 34)
            .glassCapsule()
            .accessibilityLabel("New Shelf")
            // The field isn't in the window yet right after appearing, so focus it on the next turn.
            .task {
                try? await Task.sleep(nanoseconds: 50_000_000)
                focused = true
            }
            .onChange(of: focused) { _, isFocused in
                if !isFocused && name.value.isEmpty { model.editor = nil }
            }
    }
}

struct TabChip<Icon: View>: View {
    let title: String
    let selected: Bool
    /// Shared by all chips, so the selection pill slides from one chip to the next.
    let pill: Namespace.ID
    @ViewBuilder let icon: () -> Icon
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                icon()
                Text(title).font(Typography.bodyMedium).lineLimit(1)
            }
            .padding(.horizontal, 11)
            .frame(height: 34)
            // Plain text and a dot over the glass; only the selected chip gets a faint pill.
            .background {
                if selected {
                    Capsule().fill(Colors.chip).matchedGeometryEffect(id: "pill", in: pill)
                }
            }
            .hoverFill(Capsule(), enabled: !selected)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
