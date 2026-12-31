#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
derived="${RUNNER_TEMP:-$work}/CreatorBuild"
mkdir -p "$work/Payload" build
xcodebuild -project CreatorMode.xcodeproj -scheme Basic -configuration Release \
  -derivedDataPath "$derived" -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
app="$derived/Build/Products/Release-iphoneos/Basic.app"
test -s "$app/Guard.js"
test -s "$app/Assets.car"
test ! -d "$app/PlugIns"
xcrun lipo -verify_arch arm64 "$app/Basic"
plutil -lint "$app/Info.plist"
ditto "$app" "$work/Payload/Basic.app"
out="$PWD/build/CreatorMode-Basic-unsigned.ipa"
(cd "$work" && COPYFILE_DISABLE=1 /usr/bin/zip -qry "$work/app.ipa" Payload)
unzip -tq "$work/app.ipa"
cp "$work/app.ipa" "$out"
shasum -a 256 "$out"
