#!/bin/sh
set -eu
spot=$(cd "$(dirname "$0")/.." && pwd)
out=$1
work=$(mktemp -d "${TMPDIR:-/tmp}/notes-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/data" "$out"
draw() {
  printf 'input.openspot.event=openspot.sheet.open\n' |
    NOTES_TODAY=2026-12-28 OPENSPOT_SH="${OPENSPOT_SH:-$spot/../../app/Shell/openspot.sh}" OPENSPOT_DATA="$work/data" sh "$spot/one-big-text-file.sh" show > "$work/shown"
  words=$(awk '{ gsub(/\\/, "&&"); printf "%s%s", (NR > 1 ? "\\n" : ""), $0 }' "$work/data/notes.md")
  WORDS=$words awk '$0 == "type=file" { next } index($0, "value=/") == 1 { print "value=" ENVIRON["WORDS"]; next } { print }' "$work/shown" > "$out/$1.frame"
}
cat > "$work/data/notes.md" <<'NOTES'
## 2026-12-28

Call **Anna** about the trip

- [ ] Book a table for six
- [ ] Buy candles
- [x] Send the invoice

## 2026-12-27

The new route by the river takes 40 minutes.
> Slow is smooth, smooth is fast.

- [x] Fix the bike
NOTES
draw 1-a-day-of-notes
rm "$work/data/notes.md"
draw 2-nothing-yet
