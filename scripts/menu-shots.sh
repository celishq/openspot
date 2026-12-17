#!/bin/sh
set -e
cd "$(dirname "$0")/.."
out=.temp/shots
rm -rf "$out"
mkdir -p "$out"
[ -d .temp/openspot/spots ] || make dev-state >/dev/null
app=$(sh scripts/probe-build.sh ".temp/perf/build" "$out/build.log")
"$app/Contents/MacOS/Openspot" --config "$PWD/.temp/openspot" --probe "$PWD/$out/probe.txt" --probe-action "${ACTION:-menu}" --probe-text "$TEXT" \
  --shots "$PWD/$out" --seen --probe-spot "${SPOT:-apps}" >"$out/run.log" 2>&1
ls "$out"/*.png
