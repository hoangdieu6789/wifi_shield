# wifi_shield
WifiShield is to protect devices connected to Wi-Fi networks from data theft and network-based attacks by **detecting suspicious networks and alerting the user**, while maintaining **zero impact on internet speed** and **strictly avoiding any interference with existing corporate or third-party VPNs**.

## Status

macOS menu bar app, first test build: see [Releases](https://github.com/hoangdieu6789/wifi_shield/releases)
and [release notes](docs/releases/v0.1.0-alpha.1.md). Also a core detection library and a
developer CLI.
Design: [docs/architecture.md](docs/architecture.md), UI: [docs/ui-design.md](docs/ui-design.md).

## Development

Requires Xcode 16+ (Swift 6), macOS 14+, and [XcodeGen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`).

```bash
scripts/test.sh                       # run all package tests (Swift Testing)
scripts/run-mac-app.sh                # generate the Xcode project, build and launch the app
scripts/package-release.sh 0.1.0-alpha.1   # Release build → dist/WifiShield-<version>.dmg (+ .sha256)

cd Packages/WifiShieldKit
swift run wifishield                  # one read-only detection pass on this Mac
```

The Xcode project is generated from `Apps/macOS/project.yml` and is not committed;
run `xcodegen generate` in `Apps/macOS` to open it in Xcode.

Layout:

- `Packages/WifiShieldKit` — all logic, test-first: `WSCore` (detectors, policy, trust),
  `WSProbes`, `WSMacOS` (sensors), `WSAppCore` (monitor, menu model, copy, persistence).
- `Apps/macOS` — thin SwiftUI/AppKit layer: menu bar menu, Dashboard, Settings, onboarding,
  notifications, Location permission, OS event listening.

The CLI cannot read SSID/BSSID because command-line tools do not get Location permission;
the app requests it during onboarding.

Work test-first: write a failing test, watch it fail, then write the minimal code.
