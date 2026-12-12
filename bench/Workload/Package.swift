// swift-tools-version:5.9
// The benchmark's workload: a small iOS library with real dependencies, built and tested on an iPhone simulator.
import PackageDescription

let package = Package(
    name: "Workload",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "Workload", targets: ["Workload"])],
    dependencies: [
        .package(url: "https://github.com/Alamofire/Alamofire.git", from: "5.9.0"),
        .package(url: "https://github.com/apple/swift-collections.git", from: "1.1.0"),
        .package(url: "https://github.com/apple/swift-algorithms.git", from: "1.2.0"),
        .package(url: "https://github.com/apple/swift-numerics.git", from: "1.0.0"),
        .package(url: "https://github.com/apple/swift-async-algorithms.git", from: "1.0.0"),
    ],
    targets: [
        .target(name: "Workload", dependencies: [
            .product(name: "Alamofire", package: "Alamofire"),
            .product(name: "Collections", package: "swift-collections"),
            .product(name: "Algorithms", package: "swift-algorithms"),
            .product(name: "Numerics", package: "swift-numerics"),
            .product(name: "AsyncAlgorithms", package: "swift-async-algorithms"),
        ]),
        .testTarget(name: "WorkloadTests", dependencies: ["Workload"]),
    ]
)
