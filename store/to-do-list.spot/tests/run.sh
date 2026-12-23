#!/bin/sh
# Builds the tests of To-Do List with its model and its windows, and runs them. Its windows show on the screen for a moment.
set -e
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
spot=$(cd "$(dirname "$0")/.." && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
platform=$(xcrun --sdk macosx --show-sdk-platform-path)
mkdir -p "$out/ToDoList.xctest/Contents/MacOS"
xcrun swiftc -module-name ToDoListTests -target "$(uname -m)-apple-macos26.0" -F "$platform/Developer/Library/Frameworks" -I "$platform/Developer/usr/lib" \
  -L "$platform/Developer/usr/lib" -emit-library -o "$out/ToDoList.xctest/Contents/MacOS/ToDoList" \
  "$spot"/sources/*.swift "$spot"/sheet/*.swift "$spot"/desk/*.swift "$spot"/looks/*.swift "$spot"/confetti/*.swift "$spot"/tests/*Tests.swift
TO_DO_LIST_TESTS="$out" xcrun xctest "$out/ToDoList.xctest"
