// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "WifiShieldKit",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "WSCore", targets: ["WSCore"]),
        .library(name: "WSProbes", targets: ["WSProbes"]),
        .library(name: "WSMacOS", targets: ["WSMacOS"]),
        .library(name: "WSAppCore", targets: ["WSAppCore"]),
        .executable(name: "wifishield", targets: ["WifiShieldCLI"]),
    ],
    targets: [
        // Pure, platform-independent core: models, detectors, trust, policy.
        .target(name: "WSCore"),
        // Cross-platform active probes (captive check, DNS canary). Thin I/O + pure classifiers.
        .target(name: "WSProbes", dependencies: ["WSCore"]),
        // macOS sensors: CoreWLAN + SystemConfiguration. Read-only.
        .target(name: "WSMacOS", dependencies: ["WSCore"]),
        // App logic without UI: copy, menu model, monitor orchestration, persistence.
        .target(name: "WSAppCore", dependencies: ["WSCore"]),
        // Developer CLI: one detection pass on this Mac, printed as text.
        .executableTarget(name: "WifiShieldCLI", dependencies: ["WSCore", "WSProbes", "WSMacOS"]),
        .testTarget(name: "WSCoreTests", dependencies: ["WSCore"]),
        .testTarget(name: "WSProbesTests", dependencies: ["WSProbes"]),
        .testTarget(name: "WSMacOSTests", dependencies: ["WSMacOS"]),
        .testTarget(name: "WSAppCoreTests", dependencies: ["WSAppCore"]),
    ]
)
