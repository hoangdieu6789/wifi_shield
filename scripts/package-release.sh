#!/usr/bin/env bash
# Builds a Release of the macOS app and packages it as a DMG for a GitHub release.
#
#   scripts/package-release.sh 0.1.0-alpha.1
#
# Output: dist/WifiShield-<version>.dmg and dist/WifiShield-<version>.dmg.sha256
#
# Signing: ad-hoc with hardened runtime (no Apple Developer account yet). Downloaded copies
# are blocked by Gatekeeper until the user chooses "Open Anyway"; see the release notes.
# With a Developer ID, replace the ad-hoc codesign step and add notarization + stapling.
set -euo pipefail

version="${1:?usage: scripts/package-release.sh <version, e.g. 0.1.0-alpha.1>}"
short="${version%%-*}"
root="$(cd "$(dirname "$0")/.." && pwd)"
app_dir="$root/Apps/macOS"
dist="$root/dist"

command -v xcodegen >/dev/null || { echo "xcodegen missing: brew install xcodegen" >&2; exit 1; }

echo "==> Tests"
"$root/scripts/test.sh" >/dev/null || { echo "Tests failed; not packaging." >&2; exit 1; }

echo "==> Build Release"
cd "$app_dir"
xcodegen generate --quiet
xcodebuild -project WifiShield.xcodeproj -scheme WifiShield -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath build build -quiet
app="$app_dir/build/Build/Products/Release/WifiShield.app"

archs=$(lipo -archs "$app/Contents/MacOS/WifiShield")
if [[ "$archs" != *arm64* || "$archs" != *x86_64* ]]; then
  echo "Expected a universal binary (arm64 + x86_64), got: $archs" >&2
  exit 1
fi

plist_version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
if [[ "$plist_version" != "$short" ]]; then
  echo "Version mismatch: Info.plist has $plist_version, release is $version ($short)." >&2
  echo "Update CFBundleShortVersionString in Apps/macOS/project.yml." >&2
  exit 1
fi

echo "==> Sign (ad-hoc, hardened runtime)"
codesign --force --options runtime --timestamp=none \
  --entitlements "$app_dir/WifiShield/WifiShield.entitlements" --sign - "$app"
codesign --verify --strict --verbose=2 "$app"

echo "==> DMG"
mkdir -p "$dist"
staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
cp -R "$app" "$staging/"
ln -s /Applications "$staging/Applications"
dmg="$dist/WifiShield-$version.dmg"
rm -f "$dmg"
hdiutil create -volname "WifiShield $version" -srcfolder "$staging" -fs HFS+ -format UDZO -ov "$dmg" -quiet
(cd "$dist" && shasum -a 256 "$(basename "$dmg")" > "$(basename "$dmg").sha256")

echo "==> Done"
ls -lh "$dmg"
cat "$dmg.sha256"
