// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "WaveUI",
    platforms: [
        .macOS("26.0"),
    ],
    products: [
        .executable(name: "WaveUI", targets: ["WaveUI"]),
        .library(name: "WaveKit", targets: ["WaveKit"]),
    ],
    targets: [
        // The CLI bridge, models and caching. Kept free of SwiftUI so it can be
        // unit-tested without a window server.
        .target(
            name: "WaveKit",
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ],
        ),
        .executableTarget(
            name: "WaveUI",
            dependencies: ["WaveKit"],
            // The Summerwave logo, used in the UI and to build the .icns that
            // ships in the app bundle.
            resources: [
                .process("Resources"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ],
        ),
        .testTarget(
            name: "WaveKitTests",
            dependencies: ["WaveKit"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ],
        ),
        .testTarget(
            name: "WaveUITests",
            dependencies: ["WaveUI", "WaveKit"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ],
        ),
    ],
)
