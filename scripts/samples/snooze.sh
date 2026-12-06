#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1
work=$(mktemp -d "${TMPDIR:-/tmp}/snooze-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"
sed 's/export default/var handlers =/' "$root/store/snooze.spot/snooze.js" > "$work/snooze.js"
printf '%s\n' "print(written(sheet(new Date(2026, 10, 18, 14, 20), { morning: [8, 0], evening: [19, 0], later: 3, weekend: 6 }, { 'value.url': 'https://example.com/slow-reading', 'openspot.title': 'The case for slow reading' })).slice(0, -1))" > "$work/call.js"
/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc "$root/scripts/samples/snooze.js" "$work/snooze.js" "$work/call.js" > "$out/1-snooze-a-link.frame"
