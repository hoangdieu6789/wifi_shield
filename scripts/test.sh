#!/usr/bin/env bash
# Runs the WifiShieldKit test suite.
# Workaround: with Command Line Tools only (no Xcode), an incremental build after a failed
# build can lose the swift-testing macro plugin ("plugin for module 'TestingMacros' not found").
# In that case we clean once and rerun.
set -uo pipefail
cd "$(dirname "$0")/../Packages/WifiShieldKit"

out=$(swift test "$@" 2>&1)
status=$?
if grep -q "plugin for module 'TestingMacros' not found" <<<"$out"; then
  rm -rf .build
  out=$(swift test "$@" 2>&1)
  status=$?
fi
# Hide the known harmless CLT linker warnings about missing search paths.
grep -v -E "ld: warning: search path '/Library/Developer/CommandLineTools" <<<"$out"
exit $status
