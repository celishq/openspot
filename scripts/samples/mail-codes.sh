#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1
work=$(mktemp -d "${TMPDIR:-/tmp}/mail-codes-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"
sed 's/export default/var handlers =/' "$root/store/mail-codes.spot/mail-codes.js" > "$work/mail-codes.js"
echo 'var openspot = {}' > "$work/openspot.js"
sample() {
  printf 'print(openspot.answer(frame(%s, 1800000000000)).slice(0, -1))\n' "$2" > "$work/call.js"
  /System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc "$work/openspot.js" "$root/app/Core/Runtime/Run/InlineScript.js" "$work/mail-codes.js" "$work/call.js" > "$out/$1.frame"
}
sample 1-a-code-to-copy '[{ id: "a", code: "482913", from: "cloudflare.com", at: 1799999990000 }, { id: "b", code: "831 204", from: "slack.com", at: 1799999760000 }], true'
sample 2-confirm-gmail '[{ id: "a", link: "https://mail-settings.google.com/mail/vf-1", from: "someone@gmail.com", at: 1799999990000 }], true'
sample 3-no-channel-yet '[], false'
