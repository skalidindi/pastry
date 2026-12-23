// Tuist manifest. `mise run generate` turns this into Pastry.xcodeproj (not committed).
// SwiftPM (Package.swift) stays the source of truth for unit tests and command-line builds;
// this project adds what SwiftPM can't: a real app bundle and XCUITest end-to-end tests.
import ProjectDescription

let deployment: DeploymentTargets = .macOS("14.0")

let project = Project(
    name: "Pastry",
    // The same packages as Package.swift.
    packages: [
        .remote(url: "https://github.com/sindresorhus/KeyboardShortcuts", requirement: .upToNextMajor(from: "2.2.0")),
        .remote(url: "https://github.com/sparkle-project/Sparkle", requirement: .upToNextMajor(from: "2.6.0")),
    ],
    settings: .settings(base: [
        "SWIFT_VERSION": "6.0",
        "MARKETING_VERSION": "0.1.0",
        "CURRENT_PROJECT_VERSION": "1",
        "CODE_SIGN_IDENTITY": "-",
        "CODE_SIGN_STYLE": "Manual",
    ]),
    targets: [
        .target(
            name: "Pastry",
            destinations: .macOS,
            product: .app,
            bundleId: "dev.pastry.Pastry",
            deploymentTargets: deployment,
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": "Pastry",
                "LSUIElement": true,
                "NSHumanReadableCopyright": "MIT License",
            ]),
            sources: ["Sources/Pastry/**", "Sources/SecretDetection/**"],
            // Xcode compiles the Icon Composer document into Assets.car plus an .icns fallback, and the string
            // catalog into one .lproj per language.
            resources: ["Resources/AppIcon.icon", "Resources/Localizable.xcstrings"],
            dependencies: [.package(product: "KeyboardShortcuts"), .package(product: "Sparkle")],
            // Only the app gets hardened runtime. On the UI test runner it turns on library validation,
            // which refuses to load the ad-hoc signed test bundle.
            settings: .settings(base: [
                "ENABLE_HARDENED_RUNTIME": "YES",
                "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
            ])
        ),
        .target(
            name: "PastryUITests",
            destinations: .macOS,
            product: .uiTests,
            bundleId: "dev.pastry.PastryUITests",
            deploymentTargets: deployment,
            sources: ["UITests/**"],
            dependencies: [.target(name: "Pastry")]
        ),
    ],
    schemes: [
        .scheme(
            name: "Pastry",
            buildAction: .buildAction(targets: ["Pastry"]),
            testAction: .targets(["PastryUITests"]),
            runAction: .runAction(
                arguments: .arguments(launchArguments: [.launchArgument(name: "--demo", isEnabled: false)])
            )
        )
    ]
)
