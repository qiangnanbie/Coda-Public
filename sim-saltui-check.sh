#!/usr/bin/env bash
set -euo pipefail
export DEVELOPER_DIR=/Applications/Xcode_26.3.app/Contents/Developer
mkdir -p shots
xcodebuild -workspace ios/CodaIOS.xcworkspace -scheme CodaIOS \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$RUNNER_TEMP/sim-dd" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  MARKETING_VERSION="0.1.7" CURRENT_PROJECT_VERSION="118" \
  build 2>&1 | tail -30
APP="$RUNNER_TEMP/sim-dd/Build/Products/Debug-iphonesimulator/CodaIOS.app"
test -d "$APP"
UDID=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
d=json.load(sys.stdin)
best=None
for runtime,devs in d["devices"].items():
    for dev in devs:
        if not dev.get("isAvailable"): continue
        if "iPhone" not in dev["name"]: continue
        if best is None or runtime > best[0]:
            best=(runtime, dev["udid"], dev["name"])
print(best[1] if best else "")
')
echo "UDID=$UDID"
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl ui "$UDID" appearance light || true
xcrun simctl install "$UDID" "$APP"
xcrun simctl spawn "$UDID" defaults write wow.caicai.coda onboarding.completed -bool YES || true
xcrun simctl spawn "$UDID" defaults write wow.caicai.coda disclaimer.acceptedVersion -int 5 || true
xcrun simctl launch "$UDID" wow.caicai.coda
sleep 8
xcrun simctl io "$UDID" screenshot shots/fix-08s.png
sleep 10
xcrun simctl io "$UDID" screenshot shots/fix-18s.png
xcrun simctl spawn "$UDID" launchctl list | grep -i coda > shots/process.txt || true
xcrun simctl spawn "$UDID" log show --last 40s --style compact --predicate 'process == "CodaIOS"' > shots/app-log.txt 2>&1 || true
mkdir -p shots/diag
cp -R "$HOME/Library/Logs/DiagnosticReports/." shots/diag/ 2>/dev/null || true
xcrun simctl shutdown "$UDID" || true
ls -la shots
