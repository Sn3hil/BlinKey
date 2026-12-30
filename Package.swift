// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Blinky",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "BlinkyCore"),
        .executableTarget(name: "Blinky", dependencies: ["BlinkyCore"]),
        .testTarget(name: "BlinkyCoreTests", dependencies: ["BlinkyCore"]),
    ]
)
