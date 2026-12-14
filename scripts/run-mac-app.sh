#!/usr/bin/env bash
# Generates the Xcode project (XcodeGen), builds the macOS app (Debug) and launches it.
# Usage: scripts/run-mac-app.sh [--no-open]
set -euo pipefail
cd "$(dirname "$0")/../Apps/macOS"

command -v xcodegen >/dev/null || { echo "xcodegen missing: brew install xcodegen" >&2; exit 1; }
xcodegen generate --quiet

pkill -x WifiShield 2>/dev/null || true
xcodebuild -project WifiShield.xcodeproj -scheme WifiShield -configuration Debug \
  -derivedDataPath build build -quiet

app="build/Build/Products/Debug/WifiShield.app"
echo "Built: $(pwd)/$app"
if [[ "${1:-}" != "--no-open" ]]; then
  open "$app"
fi
