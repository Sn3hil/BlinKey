// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "BlinKey",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "BlinKeyCore"),
        .executableTarget(name: "BlinKey", dependencies: ["BlinKeyCore"]),
        .testTarget(name: "BlinKeyCoreTests", dependencies: ["BlinKeyCore"]),
    ]
)
