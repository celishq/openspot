#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1
work=$(mktemp -d "${TMPDIR:-/tmp}/reminders-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"
sed 's/export default/var handlers =/' "$root/store/reminders.spot/reminders.js" > "$work/reminders.js"
printf '%s\n' "subjectSheet({ kind: 'url', url: 'https://example.com/slow-reading', title: 'The case for slow reading' }, new Date(2026, 10, 18, 14, 20), { morning: [8, 0], evening: [19, 0], later: 3, weekend: 6 }, env).then((blocks) => print(openspot.answer(blocks).slice(0, -1)))" > "$work/call.js"
/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc "$root/scripts/samples/reminders.js" "$root/app/Core/Runtime/Run/InlineScript.js" "$work/reminders.js" "$work/call.js" > "$out/1-remind-me-of-a-link.frame"
printf '%s\n' "print(openspot.answer(emptyPage()).slice(0, -1))" > "$work/empty.js"
/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc "$root/scripts/samples/reminders.js" "$root/app/Core/Runtime/Run/InlineScript.js" "$work/reminders.js" "$work/empty.js" > "$out/2-nothing-waiting.frame"
