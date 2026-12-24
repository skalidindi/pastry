import SwiftUI

private struct CursorBounds: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        if let next = nextValue() { value = next }
    }
}

/// The bar that slides up from the bottom of the screen.
struct StripView: View {
    @ObservedObject var model: StripModel
    @Environment(\.snapshotMode) private var snapshotMode

    var body: some View {
        let suggestions = model.suggestions
        VStack(spacing: 0) {
            TopBar(model: model)
                .padding(.top, suggestions.isEmpty ? 16 : 9)
                .padding(.horizontal, 28)
            if !suggestions.isEmpty {
                SuggestionList(model: model, suggestions: suggestions).padding(.top, 5)
            }
            cards
                // Switching shelves cross-fades to the new shelf's cards.
                .id(model.tab)
                .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .bottom)))
                .frame(maxHeight: .infinity)
                .accessibilityIdentifier("strip")
            Group {
                if let id = model.selection.last, let clip = model.results.first(where: { $0.id == id }) {
                    CardActions(model: model, clip: clip)
                } else {
                    Color.clear
                }
            }.frame(height: 38).padding(.bottom, suggestions.isEmpty ? 14 : 8)
        }
        .background(Palette.stripTint)
        .animation(Motion.ease(0.22), value: model.tab)
        .overlay {
            if case .showQR(let id) = model.editor {
                QROverlay(model: model, clipID: id)
            } else if let editor = model.editor, !editor.isInline {
                EditorOverlay(model: model, state: editor, initialText: model.initialText(for: editor))
                    .id(editor)
            }
        }
        .overlay { ShareStatus(sharing: model.sharing) }
    }

    @ViewBuilder
    private var cards: some View {
        let results = model.results
        if results.isEmpty {
            EmptyState(model: model)
        } else if snapshotMode {
            HStack(spacing: Metrics.cardSpacing * StripLayout.cardScale(compact: model.compact)) {
                if model.showsSuggestionTip { SuggestionTip(model: model) }
                ForEach(Array(results.prefix(6).enumerated()), id: \.element.id) { i, clip in card(clip, index: i) }
            }
            .padding(.horizontal, 28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 0) {
                        if model.showsSuggestionTip {
                            SuggestionTip(model: model)
                                .padding(
                                    .horizontal, Metrics.cardSpacing * StripLayout.cardScale(compact: model.compact) / 2
                                )
                        }
                        ForEach(Array(results.enumerated()), id: \.element.id) { i, clip in
                            card(clip, index: i)
                                .padding(
                                    .horizontal, Metrics.cardSpacing * StripLayout.cardScale(compact: model.compact) / 2
                                )
                                .anchorPreference(key: CursorBounds.self, value: .bounds) {
                                    clip.id == model.selection.last ? $0 : nil
                                }
                                .id(clip.id)
                        }
                    }
                    // New copies slide in and deleted ones shrink away. Search doesn't change the count, so typing
                    // doesn't animate.
                    .animation(Motion.spring, value: model.store.clips.count)
                    .padding(.vertical, 10)
                }
                .overlayPreferenceValue(CursorBounds.self) { bounds in
                    GeometryReader { geometry in
                        if let id = model.selection.last,
                            bounds.map({ geometry[$0].minX < -1 || geometry[$0].maxX > geometry.size.width + 1 })
                                ?? true
                        {
                            Button {
                                withAnimation(Motion.ease(0.18)) { proxy.scrollTo(id, anchor: .center) }
                            } label: {
                                Label("Show Selection", systemImage: "scope")
                                    .font(Typography.labelStrong)
                                    .padding(.horizontal, Space.m).padding(.vertical, Space.s)
                                    .background(Colors.card, in: Capsule()).elevation(.glass)
                            }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        }
                    }
                }
                .padding(.horizontal, Space.xl)
                .onChange(of: model.focusRequest) { _, _ in
                    if let id = model.selection.last { proxy.scrollTo(id) }
                }
                .onChange(of: model.selection.last) { _, id in
                    guard let id else { return }
                    withAnimation(Motion.ease(0.18)) { proxy.scrollTo(id) }
                }
            }
        }
    }

    // Kept out of `card(_:index:)`: that view is one long modifier chain, and a long chain can make older
    // compilers (such as the one on CI) give up on type-checking it.
    private func pasteOnDoubleClick(_ clip: Clip) {
        model.select(clip.id)
        let plain = PasteService.isPlain(
            alternate: false, plainByDefault: Preferences.shared.plainByDefault(for: model.targetBundleID))
        model.perform(.paste(plain: plain))
    }

    private func selectOnClick(_ clip: Clip) {
        let flags = NSEvent.modifierFlags
        model.select(clip.id, extend: flags.contains(.shift), toggle: flags.contains(.command))
    }

    private func card(_ clip: Clip, index: Int) -> some View {
        let scale = StripLayout.cardScale(compact: model.compact)
        return ClipCard(
            clip: clip,
            store: model.store,
            now: model.now,
            isSelected: model.selection.contains(clip.id),
            isHovered: model.hovered == clip.id,
            showsLayers: model.selection.count > 1 && model.selection.contains(clip.id),
            number: model.showNumbers && index < 9 ? index + 1 : nil
        )
        .brightness(model.hovered == clip.id ? 0.035 : 0)
        .onHover { inside in
            if inside {
                model.hovered = clip.id
            } else if model.hovered == clip.id {
                model.hovered = nil
            }
        }
        .scaleEffect(scale)
        .frame(width: Metrics.cardWidth * scale, height: Metrics.cardHeight * scale)
        .transition(.scale(scale: 0.9).combined(with: .opacity))
        .contentShape(.interaction, RoundedRectangle(cornerRadius: Metrics.corner * scale, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(clip.typeLabel) from \(AppAppearance.name(for: clip.sourceBundleID, fallback: clip.sourceAppName))"
        )
        .accessibilityValue(clip.text ?? clip.linkTitle ?? clip.filePaths?.first ?? "")
        .accessibilityAddTraits(model.selection.contains(clip.id) ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("clip-card")
        .onTapGesture(count: 2) { pasteOnDoubleClick(clip) }
        .simultaneousGesture(TapGesture().onEnded { selectOnClick(clip) })
        .contextMenu { CardMenu(model: model, clip: clip) }
        .contentShape(.dragPreview, RoundedRectangle(cornerRadius: Metrics.corner * scale, style: .continuous))
        .onDrag {
            // SwiftUI calls this on the main thread when the drag starts.
            assumeMainThread { DragProvider.provider(for: clip, store: model.store) }
        } preview: {
            DragPreview(clip: clip, store: model.store, now: model.now)
        }
    }
}

/// A first-visit invitation beside the clips. It never takes a clipboard selection or a number shortcut.
private struct SuggestionTip: View {
    @ObservedObject var model: StripModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.s) {
                Image(systemName: "sparkles")
                    .font(Typography.iconLarge)
                    .foregroundStyle(Palette.caramel(scheme))
                Text("Get smarter suggestions").font(Typography.title)
            }
            Text(
                "Apple Intelligence can use text near your cursor to suggest clips on this Mac. Requires Accessibility access."
            )
            .font(model.compact ? Typography.subtitle : Typography.body)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Space.xs)
            HStack(spacing: Space.s) {
                Button("Not now") { model.respondToSuggestionTip(enable: false) }
                    .buttonStyle(PillButtonStyle(prominent: false))
                Button("Enable") { model.respondToSuggestionTip(enable: true) }
                    .buttonStyle(PillButtonStyle(prominent: true))
            }
        }
        .padding(model.compact ? Space.m : Space.xl)
        .frame(
            width: model.compact ? 332 : 288,
            height: Metrics.cardHeight * StripLayout.cardScale(compact: model.compact), alignment: .leading
        )
        .cardSurface(radius: Radius.panel)
    }
}
