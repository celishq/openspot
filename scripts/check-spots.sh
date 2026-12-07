#!/bin/sh
. "$(dirname "$0")/checks.sh"
need $spot_folders
clocks=$(mktemp)
state=$(mktemp)
events=$(mktemp)
trap 'rm -f "$clocks" "$state" "$events"' EXIT
find core store -name spot.toml -exec awk '/^[[:space:]]*\[/ { on = $0 ~ /^[[:space:]]*\[on\][[:space:]]*$/ } on && /^[[:space:]]*every[[:space:]]*=/ { print FILENAME; exit }' {} \; >"$clocks"
grep -rnE 'TMPDIR|/tmp([^A-Za-z0-9_]|$)|temporaryDirectory|NSTemporaryDirectory' $spot_folders | grep -v 'mktemp' | cut -d: -f1 >"$state"
grep -rlI 'osascript' $spot_folders | xargs grep -lIE 'tell application|Application\(' | while IFS= read -r file; do
  grep -qs 'full-access' "${file%%.spot/*}.spot/spot.toml" || echo "$file"
done >"$events"
compare spot-clocks "$clocks" "A shipped spot polls with a clock; see core/AGENTS.md:"
polls=$?
compare spot-state "$state" "A spot keeps state outside OPENSPOT_DATA; see core/AGENTS.md:"
keeps=$?
compare spot-apple-events "$events" "A spot tells another app to act with osascript, which macOS refuses from the spot sandbox; use an openspot command, or full-access in its uses:"
sends=$?
[ $polls -eq 0 ] && [ $keeps -eq 0 ] && [ $sends -eq 0 ] || exit 1
echo "Spots check passed."
