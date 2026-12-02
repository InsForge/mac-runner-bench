// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SimCore",
    targets: [
        .target(name: "SimCore"),
        .testTarget(name: "SimCoreTests", dependencies: ["SimCore"]),
    ]
)
