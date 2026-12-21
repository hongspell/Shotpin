// swift-tools-version: 5.9
// SwiftPM manifest for building with Command Line Tools only (no Xcode).
// The canonical project definition is project.yml (XcodeGen); keep both in sync.
import PackageDescription

let package = Package(
    name: "Shotpin",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", exact: "1.15.0"),
    ],
    targets: [
        .executableTarget(
            name: "Shotpin",
            dependencies: ["KeyboardShortcuts"],
            path: "Shotpin",
            exclude: ["Resources"],
            swiftSettings: [.enableExperimentalFeature("StrictConcurrency")]
        ),
        .testTarget(
            name: "ShotpinTests",
            dependencies: ["Shotpin"],
            path: "ShotpinTests",
            swiftSettings: [.enableExperimentalFeature("StrictConcurrency")]
        ),
    ]
)
