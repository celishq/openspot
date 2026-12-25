#!/bin/sh
set -eu
spot=$(cd "$(dirname "$0")/.." && pwd)
out=$1
work=$(mktemp -d "${TMPDIR:-/tmp}/timer-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"
sed 's/export default/var handlers =/' "$spot/timer.js" > "$work/timer.js"
draw() {
  printf '%s\n' "$1" > "$work/call.js"
  TZ=UTC /System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc "$spot/tests/samples.js" "$OPENSPOT_JS" "$work/timer.js" "$work/call.js"
}
draw "env.timer.list = async () => 'item=tea\ntitle=ring\nat=2099-11-18T15:40:00Z\ninput.name=Tea\ninput.seconds=600\n\nitem=laundry\ntitle=ring\nat=someday\ninput.name=Laundry\ninput.seconds=3600\ninput.left=1265\n'; page(env).then((blocks) => print(openspot.answer(blocks).slice(0, -1).replace(/until=.*/g, 'value=3:42')))" > "$out/1-tea-is-on.frame"
draw "page(env).then((blocks) => print(openspot.answer(blocks).slice(0, -1)))" > "$out/2-ready-to-start.frame"
