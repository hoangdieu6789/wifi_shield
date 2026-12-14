// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "WifiShieldKit",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "WSCore", targets: ["WSCore"]),
        .library(name: "WSProbes", targets: ["WSProbes"]),
    ],
    targets: [
        // Pure, platform-independent core: models, detectors, trust, policy.
        .target(name: "WSCore"),
        // Cross-platform active probes (captive check, DNS canary). Thin I/O + pure classifiers.
        .target(name: "WSProbes", dependencies: ["WSCore"]),
        .testTarget(name: "WSCoreTests", dependencies: ["WSCore"]),
        .testTarget(name: "WSProbesTests", dependencies: ["WSProbes"]),
    ]
)
