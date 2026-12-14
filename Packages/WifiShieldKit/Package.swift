// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "WifiShieldKit",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "WSCore", targets: ["WSCore"]),
    ],
    targets: [
        // Pure, platform-independent core: models, detectors, trust, policy.
        .target(name: "WSCore"),
        .testTarget(name: "WSCoreTests", dependencies: ["WSCore"]),
    ]
)
