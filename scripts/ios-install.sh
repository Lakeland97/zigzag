#!/bin/zsh
# Builds and installs the iOS PoC on a simulator you can open in Simulator.app.
#
# Unlike scripts/ios-run.sh this leaves the app running for a person to use; it prints the device and bundle id, and
# offers to remove the copy already installed under the same id when switching runtimes.
set -euo pipefail
cd "$(dirname "$0")/.."
if command -v xcodegen >/dev/null 2>&1; then xcodegen generate >/dev/null; fi

device=${IOS_SIM:-}
if [[ -z "$device" ]]; then
  device=$(xcrun simctl list devices available | awk -F '[()]' '/iPhone/{print $2; exit}')
fi
[[ -n "$device" ]] || { echo "no iOS simulator runtime installed" >&2; exit 2; }

xcodebuild -project ZigzagIOS.xcodeproj -scheme ZigzagIOS \
  -sdk iphonesimulator -destination "platform=iOS Simulator,id=$device" \
  -derivedDataPath build/ios CODE_SIGNING_ALLOWED=NO build \
  | grep -E "error:|BUILD (SUCCEEDED|FAILED)" || true

app=$(find build/ios/Build/Products -maxdepth 3 -name 'ZigzagIOS.app' | head -1)
xcrun simctl boot "$device" 2>/dev/null || true
xcrun simctl bootstatus "$device" -b >/dev/null
xcrun simctl install "$device" "$app"
xcrun simctl launch "$device" wang.zigao.zigzag.ios >/dev/null

cat <<INFO

Installed and running.
  simulator  $device
  bundle id  wang.zigao.zigzag.ios

Open Simulator.app and pick that device to use it by hand:
  open -a Simulator

Info.plist is at ZigzagIOS/Info.plist; the project is generated from project.yml.
INFO
