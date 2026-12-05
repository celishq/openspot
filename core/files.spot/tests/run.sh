#!/bin/sh
# Builds the tests of Files with its model, and runs them. `make verify` runs each `tests/run.sh` of a spot.
# Each test writes only under the folder in FILES_TESTS, which goes when the run ends.
set -e
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
spot=$(cd "$(dirname "$0")/.." && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
platform=$(xcrun --sdk macosx --show-sdk-platform-path)
mkdir -p "$out/Files.xctest/Contents/MacOS" "$out/work"
xcrun swiftc -module-name FilesTests -F "$platform/Developer/Library/Frameworks" -I "$platform/Developer/usr/lib" \
  -L "$platform/Developer/usr/lib" -emit-library -o "$out/Files.xctest/Contents/MacOS/Files" \
  "$spot"/sources/*.swift "$spot"/tests/*.swift
FILES_TESTS="$out/work" xcrun xctest "$out/Files.xctest"
