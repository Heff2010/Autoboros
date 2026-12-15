// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Engine",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [
        .library(name: "Engine", targets: ["Engine"]),
    ],
    targets: [
        .target(name: "Engine"),
        .testTarget(name: "EngineTests", dependencies: ["Engine"]),
    ]
)
