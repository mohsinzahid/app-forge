// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "hush-mac",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "RNNoiseC",
            path: "App/RNNoise/vendor",
            sources: ["src"],
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("src"),
                .headerSearchPath("include"),
            ]
        ),
        .target(
            name: "HUSHCore",
            dependencies: ["RNNoiseC"],
            path: "App/Core"
        ),
        // CLT-only environment (no Xcode → no XCTest/Testing modules):
        // tests run via `swift run hush-tests` using a micro harness.
        .executableTarget(
            name: "hush-tests",
            dependencies: ["HUSHCore"],
            path: "Tests/HUSHTests"
        ),
        .executableTarget(
            name: "hush-process",
            dependencies: ["HUSHCore"],
            path: "App/CLI"
        ),
        .executableTarget(
            name: "HUSH",
            dependencies: ["HUSHCore"],
            path: "App/UI"
        ),
    ]
)
