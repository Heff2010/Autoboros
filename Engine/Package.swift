// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Engine",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [
        .library(name: "Engine", targets: ["Engine"]),
    ],
    targets: [
        // Android's LatinIME correction engine (Apache 2.0), unchanged, plus
        // a small C interface. See Sources/LatinIME/README.md.
        .target(
            name: "LatinIME",
            exclude: ["NOTICE", "README.md", "src/dictionary/structure/backward/v402/Readme.txt"],
            cxxSettings: [
                .headerSearchPath("src"),
                .headerSearchPath("shim"),
            ]
        ),
        .target(
            name: "Engine",
            dependencies: ["LatinIME"],
            resources: [.copy("Resources/main_en.dict")]
        ),
        .testTarget(name: "EngineTests", dependencies: ["Engine"]),
    ],
    cxxLanguageStandard: .cxx17
)
