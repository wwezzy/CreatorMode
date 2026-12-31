#!/bin/bash
# Run only on a trusted Mac with Xcode, a paid team and a registered device.
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in Basic|Full) scheme="$1" ;; *) echo "Use Basic or Full"; exit 2 ;; esac
: "${TEAM_ID:?Set TEAM_ID to the Apple developer team ID}"
if grep -q '^CREATOR_PREFIX = com.example.creatormode' Config.xcconfig; then
  echo 'Choose a unique CREATOR_PREFIX in Config.xcconfig first'
  exit 2
fi
folder="$PWD/build/$scheme-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$folder"
archive="$folder/$scheme.xcarchive"
xcodebuild -project CreatorMode.xcodeproj -scheme "$scheme" -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$archive" -allowProvisioningUpdates \
  DEVELOPMENT_TEAM="$TEAM_ID" archive
python3 - "$TEAM_ID" "$folder/Export.plist" <<'PY'
import plistlib, sys
with open(sys.argv[2],"wb") as file:
    plistlib.dump(dict(method="release-testing", signingStyle="automatic", teamID=sys.argv[1],
                       destination="export",thinning="<none>"),file)
PY
xcodebuild -exportArchive -archivePath "$archive" -exportPath "$folder/export" \
  -exportOptionsPlist "$folder/Export.plist" -allowProvisioningUpdates
ipa=("$folder"/export/*.ipa)
test -s "${ipa[0]}"
ditto -x -k "${ipa[0]}" "$folder/verify"
app="$folder/verify/Payload/$scheme.app"
codesign --verify --deep --strict --verbose=2 "$app"
for bundle in "$app" "$app"/PlugIns/*.appex; do
  [[ -d "$bundle" ]] || continue
  codesign --verify --strict "$bundle"
  security cms -D -i "$bundle/embedded.mobileprovision" > "$folder/profile.plist"
  python3 - "$folder/profile.plist" "$bundle" "$scheme" <<'PY'
import plistlib, sys, os, datetime
with open(sys.argv[1],"rb") as f: p=plistlib.load(f)
with open(sys.argv[2]+"/Info.plist","rb") as f: info=plistlib.load(f)
e=p["Entitlements"]
assert p["ExpirationDate"] > datetime.datetime.utcnow(), "Expired provisioning profile"
assert p.get("ProvisionedDevices"), "Missing registered devices"
if os.environ.get("DEVICE_UDID"):
    assert os.environ["DEVICE_UDID"] in p["ProvisionedDevices"], "This iPhone is not in the profile"
if sys.argv[3]=="Full":
    assert e.get("com.apple.developer.family-controls"), "Missing Family Controls"
    if info["CFBundleName"] in ("Full","Monitor"):
        assert info["CreatorGroup"] in e["com.apple.security.application-groups"], "Missing App Group"
print(info["CFBundleIdentifier"], "profile expires", p["ExpirationDate"])
PY
done
echo "${ipa[0]}"
