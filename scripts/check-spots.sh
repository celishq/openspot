#!/bin/sh
. "$(dirname "$0")/checks.sh"
need $spot_folders
clocks=$(mktemp)
state=$(mktemp)
events=$(mktemp)
parts=$(mktemp)
trap 'rm -f "$clocks" "$state" "$events" "$parts"' EXIT
find core store -name spot.toml -exec awk '/^[[:space:]]*\[/ { on = $0 ~ /^[[:space:]]*\[on\][[:space:]]*$/ } on && /^[[:space:]]*every[[:space:]]*=/ { print FILENAME; exit }' {} \; >"$clocks"
grep -rnE 'TMPDIR|/tmp([^A-Za-z0-9_]|$)|temporaryDirectory|NSTemporaryDirectory' $spot_folders | grep -v 'mktemp' | cut -d: -f1 >"$state"
grep -rlI 'osascript' $spot_folders | xargs grep -lIE 'tell application|Application\(' | while IFS= read -r file; do
  grep -qs 'full-access' "${file%%.spot/*}.spot/spot.toml" || echo "$file"
done >"$events"
origin=examples/shot.spot/sources
for part in link openspot; do
  [ -f "$origin/$part.swift" ] || { echo "$(basename "$0"): $(pwd)/$origin/$part.swift is missing." >&2; exit 1; }
  find $spot_folders -path "*/sources/$part.swift" ! -exec cmp -s "$origin/$part.swift" {} \; -print
done >"$parts"
grep -rlF --include='*.swift' 'func openspot(_ words: [String], input: Data = Data())' $spot_folders | grep -v '/sources/openspot\.swift$' >>"$parts"
groups=$(find $spot_folders -type d -name '*.spot' -prune | while IFS= read -r spot; do
  grep -rqI --include='*.swift' '"openspot' "$spot" && ! grep -rqI --include='*.swift' 'posix_spawn' "$spot" && grep -rlI --include='*.swift' 'Process()' "$spot"
done)
[ -z "$groups" ] || printf '%s\n%s\n' "A spot runs openspot through Process, which starts a process group of its own, so Openspot loses its run; start it with posix_spawn, as docs/further/swift.md shows:" "$groups" >&2
compare spot-clocks "$clocks" "A shipped spot polls with a clock; see core/AGENTS.md:"
polls=$?
compare spot-state "$state" "A spot keeps state outside OPENSPOT_DATA; see core/AGENTS.md:"
keeps=$?
compare spot-apple-events "$events" "A spot tells another app to act with osascript, which macOS refuses from the spot sandbox; use an openspot command, or full-access in its uses:"
sends=$?
compare spot-parts "$parts" "A spot holds its own version of a file that spots copy from examples/shot.spot/sources; see core/AGENTS.md:"
copies=$?
[ $copies -eq 0 ] && [ $polls -eq 0 ] && [ $keeps -eq 0 ] && [ $sends -eq 0 ] && [ -z "$groups" ] || exit 1
echo "Spots check passed."
