// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "BenchKit",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "BenchKit", targets: ["BenchKit"])],
    targets: [
        .target(name: "BenchKit"),
        .testTarget(name: "BenchKitTests", dependencies: ["BenchKit"]),
    ]
)
