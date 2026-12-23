import AppKit
import Sparkle

/// Updates through Sparkle: it checks the appcast (a file on GitHub), shows its own window when a newer version
/// exists, downloads it, verifies the signature, and replaces the app. Pastry runs no update server.
///
/// Sparkle starts only in a packaged `Pastry.app`, which carries the feed URL and public key in its Info.plist.
/// `swift run`, tests, and snapshots have neither, so there the updater stays off.
@MainActor
final class Updater: NSObject, ObservableObject {
    enum Status: Equatable {
        case idle
        case checking
        case upToDate
        case available(version: String)
        case failed(String)
    }

    @Published private(set) var status: Status = .idle

    let version: AppVersion
    private var controller: SPUStandardUpdaterController?

    /// False when running outside the packaged app.
    var isAvailable: Bool { controller != nil }

    init(version: AppVersion = .current, status: Status = .idle) {
        self.version = version
        self.status = status
        super.init()
        guard Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil else { return }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
    }

    func check() {
        guard let controller, status != .checking else { return }
        status = .checking
        controller.checkForUpdates(nil)
    }
}

extension Updater: SPUUpdaterDelegate {
    nonisolated func updater(_: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        let version = item.displayVersionString
        Log.updates.info("Update found: \(version, privacy: .public)")
        Task { @MainActor in status = .available(version: version) }
    }

    nonisolated func updaterDidNotFindUpdate(_: SPUUpdater, error _: any Error) {
        Log.updates.info("No update found")
        Task { @MainActor in status = .upToDate }
    }

    nonisolated func updater(_: SPUUpdater, didAbortWithError error: any Error) {
        let message = error.localizedDescription
        Log.updates.error("Update check failed: \(message, privacy: .public)")
        Task { @MainActor in
            // Sparkle reports "no update" as an abort too; the delegate method above already handled it.
            if status == .checking { status = .failed(message) }
        }
    }
}
