#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "$1" in Basic|Full) scheme="$1" ;; *) exit 2 ;; esac
xcodebuild -version
xcodebuild -project CreatorMode.xcodeproj -list
derived="${CREATOR_DERIVED:-$(mktemp -d)}"
args=(-project CreatorMode.xcodeproj -scheme "$scheme" -derivedDataPath "$derived")
xcodebuild "${args[@]}" -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
app="$derived/Build/Products/Release-iphoneos/$scheme.app"
test -s "$app/Guard.js"
if [[ "$scheme" == Full ]]; then
  for ext in Monitor ShieldUI ShieldAction UsageReport; do
    test -s "$app/PlugIns/$ext.appex/$ext"
    plutil -lint "$app/PlugIns/$ext.appex/Info.plist"
  done
else
  test ! -d "$app/PlugIns"
  if otool -L "$app/Basic" | grep -E 'FamilyControls|ManagedSettings|DeviceActivity'; then exit 1; fi
fi
device="$(xcrun simctl list devices available -j | python3 -c '
import sys,json
devices=json.load(sys.stdin)["devices"]
print(next(d["udid"] for os,ds in reversed(list(devices.items())) if ".iOS-" in os for d in ds if d["name"].startswith("iPhone") and d["isAvailable"]))')"
xcodebuild "${args[@]}" -configuration Debug -destination "platform=iOS Simulator,id=$device" -parallel-testing-enabled NO test
