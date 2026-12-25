// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Rim",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "RimCore"),
        .executableTarget(name: "Rim", dependencies: ["RimCore"]),
        .executableTarget(name: "FeelTest", dependencies: ["RimCore"]),
        .testTarget(name: "RimCoreTests", dependencies: ["RimCore"]),
    ]
)
