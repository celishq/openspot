#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1
work=$(mktemp -d "${TMPDIR:-/tmp}/timer-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"
sed 's/export default/var handlers =/' "$root/store/timer.spot/timer.js" > "$work/timer.js"
draw() {
  printf '%s\n' "$1" > "$work/call.js"
  TZ=UTC /System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc "$root/scripts/samples/timer.js" "$root/app/Core/Runtime/Run/InlineScript.js" "$work/timer.js" "$work/call.js"
}
draw "env.timer.list = async () => 'item=a\ntitle=ring\nat=2099-11-18T15:40:00Z\ninput.key=tea\ninput.name=Tea\ninput.seconds=600\n\nitem=b\ntitle=ring\nat=someday\ninput.key=laundry\ninput.name=Laundry\ninput.seconds=3600\ninput.left=1265\n'; page(env).then((blocks) => print(openspot.answer(blocks).slice(0, -1).replace(/until=.*/g, 'value=3:42')))" > "$out/1-tea-is-on.frame"
draw "page(env).then((blocks) => print(openspot.answer(blocks).slice(0, -1)))" > "$out/2-ready-to-start.frame"
