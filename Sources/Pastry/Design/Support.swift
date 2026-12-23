import SwiftUI

/// View-local state that does not need the `@State` macro.
///
/// The macOS 27 SDK implements `@State` as a macro whose plugin ships only with full Xcode,
/// so this keeps the app buildable with Command Line Tools alone.
final class Box<Value>: ObservableObject {
    @Published var value: Value

    init(_ value: Value) {
        self.value = value
    }
}

private struct SnapshotModeKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True when rendering offscreen with `ImageRenderer`, which cannot draw AppKit-backed controls
    /// or run async tasks.
    var snapshotMode: Bool {
        get { self[SnapshotModeKey.self] }
        set { self[SnapshotModeKey.self] = newValue }
    }
}
