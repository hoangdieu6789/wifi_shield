# wifi_shield
WifiShield is to protect devices connected to Wi-Fi networks from data theft and network-based attacks by **detecting suspicious networks and alerting the user**, while maintaining **zero impact on internet speed** and **strictly avoiding any interference with existing corporate or third-party VPNs**.

## Status

Core detection library and a developer CLI (macOS). No menu bar app yet.
Design and roadmap: [docs/architecture.md](docs/architecture.md).

## Development

Requires Swift 6 (Xcode or Command Line Tools), macOS 14+.

```bash
scripts/test.sh                       # run all tests (Swift Testing)

cd Packages/WifiShieldKit
swift run wifishield                  # one read-only detection pass on this Mac
```

The CLI cannot read SSID/BSSID because command-line tools do not get Location permission;
the app bundle will request it.

Work test-first: write a failing test, watch it fail, then write the minimal code.
