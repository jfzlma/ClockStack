// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ClockStack",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "ClockStackCore"),
        .executableTarget(name: "ClockStack", dependencies: ["ClockStackCore"]),
        .testTarget(name: "ClockStackCoreTests", dependencies: ["ClockStackCore"]),
    ]
)
