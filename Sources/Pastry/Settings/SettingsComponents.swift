import AppKit
import SwiftUI

/// A titled group of rows on one card. Rows are separated by hairlines.
struct SettingsSection<Content: View, Trailing: View>: View {
    var title: LocalizedStringKey?
    var footer: LocalizedStringKey?
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            if title != nil || Trailing.self != EmptyView.self {
                HStack {
                    if let title {
                        Text(title).font(Typography.bodyMedium).foregroundStyle(.secondary)
                    }
                    Spacer()
                    trailing
                }
                .padding(.horizontal, Space.xl)
            }
            VStack(spacing: 0) {
                if #available(macOS 15, *) {
                    Group(subviews: content) { rows in
                        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                            if index > 0 { Rectangle().fill(Colors.border).frame(height: 1) }
                            row
                        }
                    }
                } else {
                    content  // macOS 14: same rows, without hairlines between them.
                }
            }
            .cardSurface()
            if let footer {
                Text(footer)
                    .font(Typography.subtitle)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Space.xl)
            }
        }
    }
}

extension SettingsSection where Trailing == EmptyView {
    init(_ title: LocalizedStringKey? = nil, footer: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, footer: footer, trailing: { EmptyView() }, content: content)
    }
}

/// One setting: an icon, a title with an optional explanation, and its control on the right.
struct SettingsRow<Control: View>: View {
    let icon: String
    let title: Text
    var subtitle: LocalizedStringKey?
    var iconImage: NSImage?
    /// Shown as code, on one line, for commands and paths. Never translated.
    var code: String?
    @ViewBuilder var control: Control

    init(
        _ title: LocalizedStringKey, icon: String, subtitle: LocalizedStringKey? = nil, code: String? = nil,
        iconImage: NSImage? = nil, @ViewBuilder control: () -> Control
    ) {
        self.init(
            title: Text(title), icon: icon, subtitle: subtitle, code: code, iconImage: iconImage, control: control)
    }

    /// A title that is data, such as an app name or a pasteboard type. Never translated.
    init(
        verbatim title: String, icon: String, subtitle: LocalizedStringKey? = nil, code: String? = nil,
        iconImage: NSImage? = nil, @ViewBuilder control: () -> Control
    ) {
        self.init(
            title: Text(verbatim: title), icon: icon, subtitle: subtitle, code: code, iconImage: iconImage,
            control: control)
    }

    private init(
        title: Text, icon: String, subtitle: LocalizedStringKey?, code: String?, iconImage: NSImage?,
        @ViewBuilder control: () -> Control
    ) {
        self.title = title
        self.icon = icon
        self.subtitle = subtitle
        self.iconImage = iconImage
        self.code = code
        self.control = control()
    }

    var body: some View {
        HStack(alignment: subtitle == nil && code == nil ? .center : .top, spacing: Space.m) {
            Group {
                if let iconImage {
                    Image(nsImage: iconImage).resizable().interpolation(.high)
                } else {
                    Image(systemName: icon).font(Typography.iconRow).foregroundStyle(.secondary)
                }
            }
            .frame(width: 20, height: 20)
            .padding(.top, subtitle == nil && code == nil ? 0 : 0.5)
            VStack(alignment: .leading, spacing: 3) {
                title.font(Typography.body)
                if let code {
                    Text(verbatim: code)
                        .font(Typography.mono)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                } else if let subtitle {
                    Text(subtitle)
                        .font(Typography.subtitle)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 16)
            control
                .frame(minHeight: 20)
                .frame(maxHeight: .infinity, alignment: .center)
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, 11)
        .frame(minHeight: 46)
    }
}

extension SettingsRow where Control == EmptyView {
    init(_ title: LocalizedStringKey, icon: String, subtitle: LocalizedStringKey? = nil) {
        self.init(title, icon: icon, subtitle: subtitle) { EmptyView() }
    }
}

/// A small switch in the accent color.
struct SettingsToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Toggle("", isOn: $isOn)
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
            .tint(Colors.accent)
    }
}

/// The current choice in bold with a chevron; click for a menu of the others.
struct ChoiceMenu<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [Value]
    let label: (Value) -> String

    var body: some View {
        Menu {
            ForEach(options, id: \.self) { option in
                Button {
                    selection = option
                } label: {
                    if option == selection {
                        Label(label(option), systemImage: "checkmark")
                    } else {
                        Text(label(option))
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(label(selection)).font(Typography.body)
                Image(systemName: "chevron.down").font(Typography.iconSmall).foregroundStyle(
                    .secondary)
            }
            .foregroundStyle(.primary)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

/// A command or snippet with a copy button that briefly shows a checkmark.
struct CopyButton: View {
    let text: String
    @StateObject private var copied = Flash()

    var body: some View {
        Button {
            Pasteboard.copy(text)
            copied.trigger()
        } label: {
            Image(systemName: copied.isOn ? "checkmark" : "square.on.square")
                .font(Typography.icon)
                .foregroundStyle(copied.isOn ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Copy")
        .accessibilityLabel(copied.isOn ? "Copied" : "Copy")
    }
}

struct StatusDot: View {
    let isOn: Bool
    let text: String
    var inactiveColor = Color.secondary.opacity(0.5)

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(isOn ? Color.green : inactiveColor).frame(width: 7, height: 7)
            Text(text).font(Typography.label).foregroundStyle(.secondary)
        }
    }
}
