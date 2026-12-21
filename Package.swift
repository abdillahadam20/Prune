// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Prune",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "PruneApp", targets: ["PruneApp"]),
        .executable(name: "prune", targets: ["prune"]),
    ],
    targets: [
        .target(name: "PruneCore"),
        .executableTarget(name: "prune", dependencies: ["PruneCore"]),
        .executableTarget(name: "PruneApp", dependencies: ["PruneCore"]),
        .testTarget(name: "PruneCoreTests", dependencies: ["PruneCore"]),
    ]
)
