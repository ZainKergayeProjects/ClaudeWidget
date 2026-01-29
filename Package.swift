// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ClaudeWidget",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "SharedKit",
            targets: ["SharedKit"]
        ),
    ],
    targets: [
        .target(
            name: "SharedKit",
            path: "SharedKit"
        ),
    ]
)
