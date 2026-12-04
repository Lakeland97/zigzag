#!/bin/zsh
# Builds the iOS PoC, installs it on a booted simulator, launches it, and takes a screenshot.
#
# This is the acceptance gate for the port: "builds" is not "runs". Exit non-zero with the reason if it cannot
# launch. Set IOS_SIM to a simulator UDID to pick one; otherwise an iPhone on the newest runtime is used.
set -euo pipefail
cd "$(dirname "$0")/.."

if command -v xcodegen >/dev/null 2>&1; then xcodegen generate >/dev/null; fi

device=${IOS_SIM:-}
if [[ -z "$device" ]]; then
  device=$(xcrun simctl list devices available | awk -F '[()]' '/iPhone/{print $2; exit}')
fi
if [[ -z "$device" ]]; then
  echo "no iOS simulator runtime is installed; run: xcodebuild -downloadPlatform iOS" >&2
  exit 2
fi

echo "== building"
xcodebuild -project ZigzagIOS.xcodeproj -scheme ZigzagIOS \
  -sdk iphonesimulator -destination "platform=iOS Simulator,id=$device" \
  -derivedDataPath build/ios CODE_SIGNING_ALLOWED=NO build \
  | grep -E "error:|BUILD (SUCCEEDED|FAILED)" || true

app=$(find build/ios/Build/Products -name 'ZigzagIOS.app' -maxdepth 3 | head -1)
[[ -n "$app" ]] || { echo "no built app found" >&2; exit 1; }

echo "== booting $device"
xcrun simctl boot "$device" 2>/dev/null || true
xcrun simctl bootstatus "$device" -b >/dev/null

echo "== installing"
xcrun simctl install "$device" "$app"

echo "== launching"
xcrun simctl terminate "$device" wang.zigao.zigzag.ios 2>/dev/null || true
# No --console-pty: it attaches to the app's console and never returns while the app is alive, which hangs this
# script exactly when it should report success. The console goes to a file instead.
xcrun simctl launch "$device" wang.zigao.zigzag.ios > build/ios-launch.log 2>&1 || true
sleep 6
cat build/ios-launch.log

echo "== screenshot"
mkdir -p build
shot=build/ios-run.png
xcrun simctl io "$device" screenshot "$shot" >/dev/null
echo "screenshot: $shot"

if xcrun simctl spawn "$device" launchctl list 2>/dev/null | grep -q wang.zigao.zigzag.ios; then
  echo "RUNNING"
else
  echo "NOT RUNNING (crashed or exited); see the simulator log:" >&2
  xcrun simctl spawn "$device" log show --last 2m --predicate 'process == "ZigzagIOS"' 2>/dev/null | tail -40 >&2
  exit 1
fi
