#!/bin/zsh
# Builds the iOS proof of concept. Regenerates the project so added files need no manual project edit.
set -euo pipefail
cd "$(dirname "$0")/.."
if command -v xcodegen >/dev/null 2>&1; then
  xcodegen generate >/dev/null
fi
destination=${1:-generic/platform=iOS Simulator}
xcodebuild -project ZigzagIOS.xcodeproj -scheme ZigzagIOS \
  -sdk iphonesimulator -destination "$destination" \
  -derivedDataPath build/ios CODE_SIGNING_ALLOWED=NO build \
  | grep -E "error:|warning:|BUILD (SUCCEEDED|FAILED)" || true
