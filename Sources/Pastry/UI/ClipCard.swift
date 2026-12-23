import SwiftUI
import UniformTypeIdentifiers

/// Preview with source and age.
struct ClipCard: View {
    let clip: Clip
    let store: ClipStore
    let now: Date
    var isSelected = false
    var isHovered = false
    var showsLayers = false
    var number: Int?

    @Environment(\.colorScheme) private var scheme

    private var accent: Color { Palette.caramel(scheme) }

    var body: some View {
        VStack(spacing: 0) {
            CardHeader(
                title: clip.typeLabel,
                subtitle: RelativeTime.string(clip.date, now: now),
                keyword: clip.keyword,
                expires: clip.expiresAt != nil && !clip.isKept,
                color: AppAppearance.color(for: clip.sourceBundleID),
                icon: AppAppearance.icon(for: clip.sourceBundleID),
                pinColors: store.pinboards.filter { clip.pins.contains($0.id) }.map {
                    Palette.pinboardColor($0.colorIndex)
                }
            )
            CardBody(clip: clip, store: store)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: Metrics.cardWidth, height: Metrics.cardHeight)
        .background(Palette.cardSurface(scheme))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous)
                .strokeBorder(borderColor, lineWidth: isSelected ? 3 : (isHovered ? 1.5 : 0.7))
        }
        .background {
            if showsLayers {
                ForEach([2, 1], id: \.self) { layer in
                    RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous)
                        .fill(layer == 1 ? Palette.stackLayer : accent)
                        .padding(.horizontal, CGFloat(layer * 5))
                        .offset(y: CGFloat(layer * 3))
                }
            }
        }
        .elevation(isSelected ? .cardSelected : .card)
        // A soft glow in the accent color on hover, quieter than the selection ring.
        .shadow(color: isHovered && !isSelected ? Colors.hoverGlow : .clear, radius: 6)
        .offset(y: isSelected ? -5 : 0)
        .overlay(alignment: .topLeading) {
            if let number { NumberBadge(number: number).offset(x: -8, y: -8) }
        }
        .scaleEffect(isSelected ? 1.012 : 1)
        .animation(Motion.spring, value: isSelected)
        .animation(Motion.ease(0.12), value: isHovered)
    }

    private var borderColor: Color {
        if isSelected { return accent }
        return isHovered ? Colors.hoverBorder : Color.primary.opacity(0.10)
    }
}

/// Source, type and age.
struct CardHeader: View {
    let title: String
    let subtitle: String
    var keyword: String?
    var expires = false
    let color: Color
    let icon: NSImage
    var pinColors: [Color] = []

    var body: some View {
        HStack(spacing: Space.s) {
            Text(title).font(Typography.headline).fontDesign(.rounded).lineLimit(1)
            Spacer(minLength: 0)
            Text(subtitle).font(Typography.caption).foregroundStyle(Color.primary.opacity(0.72)).lineLimit(1)
            if expires { Image(systemName: "timer").help("Removed from history soon") }
            if let keyword {
                Text(keyword)
                    .font(Typography.captionStrong.monospaced())
                    .lineLimit(1)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(.primary.opacity(0.09)))
                    .foregroundStyle(.primary)
            }
            // Shelves this clip is on.
            HStack(spacing: -3) {
                ForEach(Array(pinColors.enumerated()), id: \.offset) { _, color in
                    Circle()
                        .fill(color)
                        .frame(width: 10, height: 10)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                }
            }
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .accessibilityHidden(true)
                .frame(width: 31, height: 31)
        }
        .padding(.horizontal, Space.m)
        .frame(height: Metrics.headerHeight)
        .background(
            LinearGradient(
                colors: [color.opacity(0.24), color.opacity(0.055)], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
    }
}

struct CardBody: View {
    let clip: Clip
    let store: ClipStore

    private var footer: String {
        CardFooter.provenance(
            app: AppAppearance.name(for: clip.sourceBundleID, fallback: clip.sourceAppName),
            host: clip.sourcePage?.host())
    }

    var body: some View {
        switch clip.kind {
        case .text:
            if clip.isCode {
                CodeBody(text: clip.text ?? "", footer: footer)
            } else {
                TextBody(text: clip.text ?? "", footer: footer)
            }
        case .link: LinkBody(clip: clip, store: store)
        case .image: ImageBody(clip: clip, store: store)
        case .file: FileBody(clip: clip)
        case .color: ColorBody(text: clip.text ?? "")
        }
    }
}

// MARK: Bodies

private struct FadeMask: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: .black, location: 0), .init(color: .black, location: 0.7),
                .init(color: .clear, location: 1),
            ],
            startPoint: .top, endPoint: .bottom
        )
    }
}

struct CardFooter: View {
    let text: String

    /// Where a clip came from: "From Pages", or "From Safari · example.com" when copied from a web page.
    static func provenance(app: String, host: String?) -> String {
        let from = "From \(app)"
        guard let host, !host.isEmpty else { return from }
        return "\(from) · \(host.hasPrefix("www.") ? String(host.dropFirst(4)) : host)"
    }

    var body: some View {
        Text(text)
            .font(Typography.caption)
            .foregroundStyle(Color.primary.opacity(0.72))
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 14)
            .padding(.top, Space.xs)
            .padding(.bottom, 11)
    }
}

struct TextBody: View {
    let text: String
    var footer = ""

    var body: some View {
        let parts = Self.split(text)
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 7) {
                if let title = parts.title {
                    Text(title)
                        .font(Typography.headline)
                        .lineLimit(2)
                }
                Text(parts.body)
                    .font(Typography.body)
                    .lineSpacing(2.5)
                    .foregroundStyle(Color.primary.opacity(0.85))
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: 0, maxHeight: .infinity, alignment: .topLeading).frame(
                maxWidth: .infinity, alignment: .leading
            )
            .padding(.horizontal, Space.l)
            .padding(.top, 14)
            .clipped()
            .mask(FadeMask())

            CardFooter(text: footer)
        }
    }

    /// Uses a short first line as a bold title, like a note's heading.
    static func split(_ text: String) -> (title: String?, body: String) {
        let snippet = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(900))
        let lines = snippet.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: true)
        if lines.count == 2, lines[0].count <= 60, !lines[0].hasSuffix(".") {
            return (String(lines[0]), lines[1].trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return (nil, snippet)
    }
}

struct CodeBody: View {
    let text: String
    var footer = ""
    @Environment(\.colorScheme) private var scheme

    @MainActor private static var cache: [String: AttributedString] = [:]

    var body: some View {
        VStack(spacing: 0) {
            Text(highlighted)
                .font(Typography.mono)
                .lineSpacing(3.5)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 0, maxHeight: .infinity, alignment: .topLeading).frame(
                    maxWidth: .infinity, alignment: .leading
                )
                .padding(.horizontal, Space.l)
                .padding(.top, 14)
                .clipped()
                .mask(FadeMask())
            CardFooter(text: footer)
        }
    }

    private var highlighted: AttributedString {
        let snippet = String(text.prefix(1200))
        let key = "\(scheme == .dark ? "d" : "l")\(snippet.hashValue)"
        if let hit = Self.cache[key] { return hit }
        let result = CodeHighlighter.highlight(snippet, colors: .forScheme(scheme))
        if Self.cache.count > 300 { Self.cache.removeAll() }
        Self.cache[key] = result
        return result
    }
}

struct ImageBody: View {
    let clip: Clip
    let store: ClipStore

    var body: some View {
        ZStack(alignment: .bottom) {
            ThumbnailView(url: store.imageURL(clip.imageName))
            if let w = clip.pixelWidth, let h = clip.pixelHeight {
                Text("\(w) × \(h)")
                    .font(Typography.captionStrong)
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, Space.xs)
                    .background(Capsule().fill(.black.opacity(0.4)))
                    .overlay(Capsule().strokeBorder(.white.opacity(0.2)))
                    .padding(.bottom, 11)
            }
        }
    }
}

struct LinkBody: View {
    let clip: Clip
    let store: ClipStore

    var body: some View {
        let accent = AppAppearance.color(for: clip.sourceBundleID)
        VStack(spacing: 0) {
            Group {
                if let name = clip.linkImageName, clip.linkImageIsIcon != true {
                    ThumbnailView(url: store.imageURL(name))
                } else {
                    ZStack {
                        accent.opacity(0.12)
                        if let name = clip.linkImageName {
                            ThumbnailView(url: store.imageURL(name), maxPixel: 256, contentMode: .fit)
                                .frame(width: 56, height: 56)
                                .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                        } else {
                            Image(systemName: "safari")
                                .font(Typography.iconHero)
                                .foregroundStyle(accent)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            VStack(alignment: .leading, spacing: 3) {
                Text(clip.linkTitle ?? clip.linkURL?.host ?? "Link")
                    .font(Typography.headline)
                    .lineLimit(1)
                Text(displayURL)
                    .font(Typography.subtitle)
                    .foregroundStyle(Color.primary.opacity(0.72))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.m)
        }
        .onAppear { LinkPreviewLoader.shared.loadIfNeeded(clip, store: store) }
    }

    private var displayURL: String {
        var s = clip.text ?? ""
        for prefix in ["https://", "http://", "www."] where s.hasPrefix(prefix) {
            s.removeFirst(prefix.count)
        }
        return s.removingPercentEncoding ?? s
    }
}

struct FileBody: View {
    let clip: Clip

    var body: some View {
        let urls = clip.fileURLs
        if urls.count == 1, let url = urls.first, Self.isImage(url) {
            // A picture fills the card, like an image clip, with its name and size in a pill.
            ZStack(alignment: .bottom) {
                ThumbnailView(url: url)
                caption(urls)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, Space.xs)
                    .background(Capsule().fill(.black.opacity(0.4)))
                    .overlay(Capsule().strokeBorder(.white.opacity(0.2)))
                    .padding(.horizontal, Space.m)
                    .padding(.bottom, 11)
            }
        } else {
            VStack(spacing: 0) {
                ZStack {
                    ForEach(Array(urls.prefix(3).enumerated().reversed()), id: \.offset) { i, url in
                        FileThumbnail(url: url)
                            .rotationEffect(.degrees(Double(i) * 6))
                            .offset(x: CGFloat(i) * 10)
                    }
                }
                .padding(.horizontal, 30)
                .padding(.top, 14)
                .padding(.bottom, Space.s)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                caption(urls)
                    .foregroundStyle(Color.primary.opacity(0.72))
                    .padding(.horizontal, 14)
                    .padding(.top, Space.xs)
                    .padding(.bottom, 11)
            }
        }
    }

    private static func isImage(_ url: URL) -> Bool {
        UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true
    }

    /// One quiet line: the name gives way first, so the type and size always show.
    private func caption(_ urls: [URL]) -> some View {
        HStack(spacing: 5) {
            Text(name(urls)).lineLimit(1).truncationMode(.middle)
            Text("· \(details(urls))").lineLimit(1).fixedSize()
        }
        .font(Typography.caption)
    }

    /// The file's name, without the folder it lives in.
    private func name(_ urls: [URL]) -> String {
        guard let first = urls.first else { return "" }
        return urls.count > 1 ? "\(first.lastPathComponent) and \(urls.count - 1) more" : first.lastPathComponent
    }

    /// A short line like "PNG · 1.2 MB", or "3 files · 4.1 MB".
    private func details(_ urls: [URL]) -> String {
        let sizes = urls.compactMap { try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize }
        let size =
            sizes.isEmpty ? nil : ByteCountFormatter.string(fromByteCount: Int64(sizes.reduce(0, +)), countStyle: .file)
        let kind: String
        if urls.count > 1 {
            kind = "\(urls.count) files"
        } else if let ext = urls.first?.pathExtension, !ext.isEmpty {
            kind = ext.uppercased()
        } else {
            kind = urls.first?.hasDirectoryPath == true ? "Folder" : "File"
        }
        return [kind, size].compactMap { $0 }.joined(separator: " · ")
    }
}

struct ColorBody: View {
    let text: String

    var body: some View {
        let rgba = ColorParser.parse(text) ?? RGBA(r: 0.5, g: 0.5, b: 0.5, a: 1)
        let secondary = text.hasPrefix("#") ? rgba.rgbString : rgba.hex
        ZStack {
            Color(.sRGB, red: rgba.r, green: rgba.g, blue: rgba.b, opacity: rgba.a)
            VStack(spacing: Space.xs) {
                Text(text.uppercased().hasPrefix("#") ? text.uppercased() : text)
                    .font(Typography.figure).fontDesign(.rounded)
                Text(secondary)
                    .font(Typography.label).fontDesign(.rounded)
                    .opacity(0.75)
            }
            .foregroundStyle(rgba.isLight ? Color.black.opacity(0.75) : .white)
        }
    }
}

// MARK: Pieces

struct ThumbnailView: View {
    let url: URL?
    var maxPixel = Metrics.thumbnailPixels
    var contentMode: ContentMode = .fill

    @Environment(\.snapshotMode) private var snapshotMode
    @StateObject private var loaded = Box<NSImage?>(nil)

    var body: some View {
        let image =
            loaded.value
            ?? url.flatMap {
                snapshotMode ? ImageCache.thumbnail($0, maxPixel: maxPixel) : ImageCache.cached($0, maxPixel: maxPixel)
            }
        Color.primary.opacity(0.04)
            .overlay {
                if let image {
                    GeometryReader { geo in picture(image, in: geo.size) }
                }
            }
            .clipped()
            .task(id: url) {
                guard !snapshotMode, let url, ImageCache.cached(url, maxPixel: maxPixel) == nil else { return }
                let px = maxPixel
                loaded.value = await Task.detached(priority: .userInitiated) { ImageCache.thumbnail(url, maxPixel: px) }
                    .value
            }
    }
}

extension ThumbnailView {
    /// Fills the card when that crops only a little. A wide screenshot would be cut to a sliver, so it is
    /// shown whole over a blurred copy of itself instead.
    @ViewBuilder
    fileprivate func picture(_ image: NSImage, in box: CGSize) -> some View {
        let size = image.size
        let crop =
            size.width > 0 && size.height > 0 && box.width > 0 && box.height > 0
            ? max(box.width / size.width, box.height / size.height)
                / min(box.width / size.width, box.height / size.height)
            : 1
        if contentMode == .fill, crop > 1.6 {
            ZStack {
                Image(nsImage: image).resizable().scaledToFill()
                    .frame(width: box.width, height: box.height).clipped()
                    .blur(radius: 24).opacity(0.7)
                Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
                    .frame(width: box.width, height: box.height)
            }
        } else {
            Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: contentMode)
                .frame(width: box.width, height: box.height)
        }
    }
}

struct FileThumbnail: View {
    let url: URL
    @Environment(\.snapshotMode) private var snapshotMode
    @StateObject private var preview = Box<NSImage?>(nil)

    var body: some View {
        Image(nsImage: preview.value ?? ImageCache.fileIcon(url))
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .elevation(.badge)
            .task(id: url) {
                guard !snapshotMode else { return }
                preview.value = await ImageCache.fileThumbnail(url, size: CGSize(width: 180, height: 150))
            }
    }
}

struct NumberBadge: View {
    let number: Int

    var body: some View {
        Text("⌘\(number)")
            .font(Typography.labelStrong).fontDesign(.rounded)
            .foregroundStyle(.white)
            .padding(.horizontal, Space.s)
            .padding(.vertical, Space.xs)
            .background(Capsule().fill(Color.black.opacity(0.78)))
            .shadow(radius: 3)
    }
}
