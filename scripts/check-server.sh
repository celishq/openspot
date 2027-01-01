#!/bin/sh
. "$(dirname "$0")/checks.sh"
need server app/Tests/Vectors app/Frames docs/images examples/cities.spot
differs=
same() {
  cmp -s "$1" "$2" || differs="$differs
cp '$1' $2"
}
same examples/cities.spot/spot.toml server/test/fixture/cities.spot/spot.toml
same examples/cities.spot/cities.js server/test/fixture/cities.spot/cities.js
same app/Tests/Vectors/cities.jsonl server/test/fixture/cities.jsonl
same app/Tests/Vectors/tables.json server/test/frame/fixture/tables.json
same app/Tests/Vectors/menus.json server/test/page/fixture/menus.json
same app/Tests/Vectors/parts.json server/test/frame/fixture/parts.json
same app/Tests/Vectors/selections.json server/test/browser/fixture/selections.json
same app/Tests/Vectors/cron.json server/test/automatic/fixture/cron.json
same app/Tests/Vectors/gifts.jsonl server/test/nostr/fixture/gifts.jsonl
same app/Tests/Vectors/nip44.vectors.json server/test/nostr/fixture/nip44.vectors.json
for frame in app/Frames/*.frame docs/images/*.frame; do
  same "$frame" "server/test/frame/samples/$(basename "$frame" | tr ' ' '-' | tr -d ,)"
done
if [ -n "$differs" ]; then
  echo "server/ holds an old copy of a file of the app. Copy it again, then run npm run verify in server/:$differs" >&2
  exit 1
fi
echo "Server check passed."
