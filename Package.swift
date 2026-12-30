// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CodexDuo",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "CodexDuo"),
        .testTarget(name: "CodexDuoTests", dependencies: ["CodexDuo"])
    ]
)
