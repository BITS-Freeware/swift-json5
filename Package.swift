// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "swift-json5",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
        .tvOS(.v16),
        .watchOS(.v9),
    ],
    products: [
        .library(name: "JSON5", targets: ["JSON5"]),
    ],
    targets: [
        .target(name: "JSON5", path: "Sources/JSON5"),
        .executableTarget(
            name: "json5-bench",
            dependencies: ["JSON5"],
            path: "Sources/json5-bench"
        ),
        .testTarget(
            name: "JSON5Tests",
            dependencies: ["JSON5"],
            path: "Tests/JSON5Tests",
            resources: [.copy("Conformance"), .copy("Fixtures")]
        ),
    ]
)
