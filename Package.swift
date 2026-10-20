// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "OpenTriviaKit",
    platforms: [
        .iOS(.v17),
        .tvOS(.v17),
        // macOS so `swift test` runs on CI and the client works in Mac apps and tools.
        .macOS(.v14),
    ],
    products: [
        .library(name: "OpenTriviaKit", targets: ["OpenTriviaKit"]),
    ],
    targets: [
        .target(name: "OpenTriviaKit"),
        .testTarget(
            name: "OpenTriviaKitTests",
            dependencies: ["OpenTriviaKit"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
