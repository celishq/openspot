#!/bin/sh
set -e
cd "$(dirname "$0")/.."
built=$1
log=$2
(cd app && xcodegen generate >/dev/null)
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project app/Openspot.xcodeproj -scheme Openspot \
  -configuration Release OPENSPOT_APP_CONDITIONS=OPENSPOT_TOOLS -derivedDataPath "$built" build -quiet >"$log" 2>&1 || { grep error: "$log" >&2; exit 1; }
app=$built/Build/Products/Release/Openspot.app
codesign --force --deep -s - "$app" 2>/dev/null
echo "$app"
