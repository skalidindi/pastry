/// Runs `body` on the main actor and returns its result, which may be a non-`Sendable` AppKit object such as an
/// `NSEvent` or `NSItemProvider`. `MainActor.assumeIsolated` alone requires a `Sendable` result.
/// Call it only from code AppKit runs on the main thread; it traps otherwise.
func assumeMainThread<T>(_ body: @MainActor () -> T) -> T {
    nonisolated(unsafe) var result: T?
    MainActor.assumeIsolated { result = body() }
    // swiftlint:disable:next force_unwrapping
    return result!
}
