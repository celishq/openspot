#!/bin/sh
result=$(ls -td .temp/dd/Logs/Test/*.xcresult 2>/dev/null | head -1)
[ -n "$result" ] || exit 0
DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer} xcrun xcresulttool get test-results summary --path "$result" |
  jq -r '.testFailures[] | "\n\(.testIdentifierString)\n\(.failureText)"' >&2
