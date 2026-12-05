// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ClaudeNotch",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure data logic (no UI), so it can be unit-tested.
        .target(name: "NotchCore"),
        // The app: AppKit panel + SwiftUI views.
        .executableTarget(name: "ClaudeNotch", dependencies: ["NotchCore"]),
        .testTarget(name: "NotchCoreTests", dependencies: ["NotchCore"]),
    ]
)
