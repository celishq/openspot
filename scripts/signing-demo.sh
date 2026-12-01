#!/bin/sh
set -e
cd "$(dirname "$0")/.."
out="$PWD/.temp/signing-demo"
rm -rf "$out"
mkdir -p "$out"
(cd app && xcodegen generate >/dev/null)
TEST_RUNNER_OPENSPOT_SIGNING_DEMO="$out" DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project app/Openspot.xcodeproj \
  -scheme Openspot -destination 'platform=macOS' -only-testing:OpenspotTests/SigningDemoTests/testWriteTheDemoFilesForMakeSigningDemo test \
  >.temp/signing-demo.log 2>&1 || { grep -E 'error:|failed' .temp/signing-demo.log; exit 1; }
ls "$out"
echo "Double-click each file in $out to open it in the Debug app."
