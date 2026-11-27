// swift-tools-version: 6.3

import PackageDescription

let package = Package(
    name: "MacTextReplacer",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "MacTextReplacerCore", targets: ["MacTextReplacerCore"]),
        .executable(name: "MacTextReplacer", targets: ["MacTextReplacer"])
    ],
    targets: [
        .target(name: "MacTextReplacerCore", swiftSettings: [.swiftLanguageMode(.v6)]),
        .executableTarget(
            name: "MacTextReplacer",
            dependencies: ["MacTextReplacerCore"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "MacTextReplacerCoreTests",
            dependencies: ["MacTextReplacerCore"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        )
    ]
)
