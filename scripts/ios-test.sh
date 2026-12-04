#!/bin/zsh
# Runs the iOS unit tests on the first available iPhone simulator.
set -euo pipefail
cd "$(dirname "$0")/.."
if command -v xcodegen >/dev/null 2>&1; then xcodegen generate >/dev/null; fi
device=$(xcrun simctl list devices available | awk -F '[()]' '/iPhone/{print $2; exit}')
if [[ -z "$device" ]]; then
  echo "no iPhone simulator runtime installed; install one in Xcode > Settings > Platforms" >&2
  exit 2
fi
xcodebuild -project ZigzagIOS.xcodeproj -scheme ZigzagIOS \
  -destination "platform=iOS Simulator,id=$device" \
  -derivedDataPath build/ios CODE_SIGNING_ALLOWED=NO test \
  | grep -E "Test Suite|passed|failed|error:" || true
