#!/usr/bin/env bash
# Runs the WifiShieldKit test suite.
# Workaround: with Command Line Tools only (no Xcode), swift-testing's macro plugin is found only
# intermittently ("plugin for module 'TestingMacros' not found"). Passing its directory explicitly
# makes the build deterministic.
set -uo pipefail
cd "$(dirname "$0")/../Packages/WifiShieldKit"

extra=()
plugins=/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
if [[ -d "$plugins" ]]; then
  extra=(-Xswiftc -plugin-path -Xswiftc "$plugins")
fi

out=$(swift test ${extra[@]+"${extra[@]}"} "$@" 2>&1)
status=$?
# Hide the known harmless CLT linker warnings about missing search paths.
grep -v -E "ld: warning: search path '/Library/Developer/CommandLineTools" <<<"$out"
exit $status
