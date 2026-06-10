// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "hush-mac",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "HUSHCore",
            dependencies: [],
            path: "App/Core"
        ),
        // CLT-only environment (no Xcode → no XCTest/Testing modules):
        // tests run via `swift run hush-tests` using a micro harness.
        .executableTarget(
            name: "hush-tests",
            dependencies: ["HUSHCore"],
            path: "Tests/HUSHTests"
        ),
    ]
)
