// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "SwiftCoreAudio",
    platforms: [
        .macOS(.v27),
    ],
    products: [
        .library(
            name: "SwiftCoreAudio",
            targets: ["SwiftCoreAudio"],
        ),
    ],
    targets: [
        .target(
            name: "SwiftCoreAudio",
        ),
        .testTarget(
            name: "SwiftCoreAudioTests",
            dependencies: ["SwiftCoreAudio"],
        ),

        .executableTarget(
            name: "InputMonitor",
            dependencies: ["SwiftCoreAudio"],
        ),
    ]
)
