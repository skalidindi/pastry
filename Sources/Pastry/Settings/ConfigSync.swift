import Combine
import Foundation

/// Keeps `config.toml` and Settings in step. Editing the file applies it right away; changing Settings rewrites the
/// file. If the file has a mistake, Pastry keeps the last good values and shows the problem in Settings.
@MainActor
final class ConfigSync: ObservableObject {
    nonisolated static var defaultURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Pastry/config.toml")
    }

    let url: URL
    /// What's wrong with the file, if anything, as "Line 4: …".
    @Published private(set) var problem: String?

    private let prefs: Preferences
    /// The settings both sides last agreed on.
    private var lastSynced: PastryConfig?
    /// The file text Pastry last wrote or read, so its own writes don't count as edits.
    private var lastText: String?
    private var folderWatcher: DispatchSourceFileSystemObject?
    private var fileWatcher: DispatchSourceFileSystemObject?
    private var pendingRead: DispatchWorkItem?
    private var cancellable: AnyCancellable?

    init(prefs: Preferences, url: URL = defaultURL) {
        self.prefs = prefs
        self.url = url
    }

    /// Reads the file if there is one (it wins over saved settings), otherwise writes it, then watches both sides.
    func start() {
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: url.path) { fileChanged() } else { write(prefs.config) }
        cancellable = prefs.objectWillChange
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.settingsChanged() }
        folderWatcher = watch(url.deletingLastPathComponent(), events: .write)
        watchFile()
    }

    func stop() {
        folderWatcher?.cancel()
        fileWatcher?.cancel()
        folderWatcher = nil
        fileWatcher = nil
        cancellable = nil
    }

    /// Settings changed in the app: rewrite the file unless it already says this.
    func settingsChanged() {
        let config = prefs.config
        guard config != lastSynced else { return }
        write(config)
    }

    /// The file may have changed: apply it if its text is new.
    func fileChanged() {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            // Deleted or unreadable: put back what Settings says.
            if !FileManager.default.fileExists(atPath: url.path) { write(prefs.config) }
            return
        }
        guard text != lastText else { return }
        lastText = text
        do {
            let (config, warnings) = try PastryConfig.read(text, base: prefs.config)
            lastSynced = config
            prefs.apply(config)
            problem = warnings.isEmpty ? nil : warnings.joined(separator: "\n")
        } catch {
            problem = String(describing: error)
            Log.config.error("Couldn't read config.toml: \(String(describing: error), privacy: .public)")
        }
    }

    private func write(_ config: PastryConfig) {
        let text = config.toml()
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            lastText = text
            lastSynced = config
            problem = nil
        } catch {
            problem = "Couldn't save config.toml: \(error.localizedDescription)"
            Log.config.error("Couldn't save config.toml: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Two watches: the file, for editors that save in place, and its folder, for editors that save by replacing
    /// the file (which ends a file watch). Each folder change re-attaches the file watch.
    private func watchFile() {
        fileWatcher?.cancel()
        fileWatcher = watch(url, events: [.write, .extend, .delete, .rename])
    }

    private func watch(_ target: URL, events: DispatchSource.FileSystemEvent) -> DispatchSourceFileSystemObject? {
        let fd = open(target.path, O_EVTONLY)
        guard fd >= 0 else { return nil }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: events, queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.scheduleRead() }
        }
        source.setCancelHandler { close(fd) }
        source.resume()
        return source
    }

    private func scheduleRead() {
        pendingRead?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                self?.watchFile()
                self?.fileChanged()
            }
        }
        pendingRead = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
    }
}
