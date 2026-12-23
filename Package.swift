// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Pastry",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Pastry", targets: ["Pastry"]),
        // Installed as Pastry.app/Contents/Helpers/pastry. Named differently here because "Pastry" and "pastry"
        // are the same file on macOS's case-insensitive disks.
        .executable(name: "pastry-cli", targets: ["PastryCLI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", from: "2.2.0"),
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.0"),
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.17.0"),
    ],
    targets: [
        .target(name: "SecretDetection"),
        .executableTarget(
            name: "Pastry",
            dependencies: ["KeyboardShortcuts", "Sparkle", "SecretDetection"],
            path: "Sources/Pastry"),
        .executableTarget(name: "PastryCLI", dependencies: ["SecretDetection"], path: "Sources/PastryCLI"),
        // Renders the app icon. Run with `mise run icon`.
        .executableTarget(name: "IconRenderer", path: "Tools/IconRenderer"),
        .testTarget(
            name: "PastryTests",
            dependencies: [
                "Pastry",
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            ],
            path: "Tests/PastryTests"
        ),
        .testTarget(name: "PastryCLITests", dependencies: ["PastryCLI"], path: "Tests/PastryCLITests"),
    ],
    swiftLanguageModes: [.v6]
)
