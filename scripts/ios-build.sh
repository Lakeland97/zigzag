#!/bin/zsh
# Builds the iOS proof of concept. Regenerates the project so added files need no manual project edit.
set -euo pipefail
cd "$(dirname "$0")/.."
# The port's own tooling (the watchdog under .watchdog/) is local and excluded; never let it into the branch.
if git ls-files --error-unmatch .watchdog >/dev/null 2>&1; then
  echo "error: .watchdog/ is tracked; it is local tooling, not part of the port" >&2
  exit 1
fi
if command -v xcodegen >/dev/null 2>&1; then
  xcodegen generate >/dev/null
fi
destination=${1:-generic/platform=iOS Simulator}
xcodebuild -project ZigzagIOS.xcodeproj -scheme ZigzagIOS \
  -sdk iphonesimulator -destination "$destination" \
  -derivedDataPath build/ios CODE_SIGNING_ALLOWED=NO build \
  | grep -E "error:|warning:|BUILD (SUCCEEDED|FAILED)" || true
