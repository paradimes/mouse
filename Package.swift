// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "mouse-remap",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "mouse-remap", targets: ["mouse-remap"])
    ],
    targets: [
        .executableTarget(name: "mouse-remap")
    ]
)
