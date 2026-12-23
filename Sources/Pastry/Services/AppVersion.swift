import Foundation

/// The running app's version, read from its Info.plist.
///
/// Example: `Version 0.1.0 (142)`, where `0.1.0` is the release and `142` is the build number (the commit count).
struct AppVersion: Equatable {
    let release: String
    let build: String?

    static var current: Self {
        let info = Bundle.main.infoDictionary ?? [:]
        let release = info["CFBundleShortVersionString"] as? String ?? "dev"
        let build = info["CFBundleVersion"] as? String
        return Self(release: release, build: build == release ? nil : build)
    }

    var display: String {
        if let build { "Version \(release) (\(build))" } else { "Version \(release)" }
    }
}
