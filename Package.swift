// swift-tools-version: 6.1
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "SwiftCoreAudio",
    platforms: [
        .macOS(.v15),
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
