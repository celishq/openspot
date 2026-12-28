#!/bin/sh
. "$(dirname "$0")/checks.sh"
need server app/Tests/Vectors examples/cities.spot
differs=
same() {
  cmp -s "$1" "$2" || differs="$differs
cp $1 $2"
}
same examples/cities.spot/spot.toml server/test/host/fixture/cities.spot/spot.toml
same examples/cities.spot/cities.js server/test/host/fixture/cities.spot/cities.js
same app/Tests/Vectors/cities.jsonl server/test/host/fixture/cities.jsonl
same app/Tests/Vectors/gifts.jsonl server/test/nostr/fixture/gifts.jsonl
same app/Tests/Vectors/nip44.vectors.json server/test/nostr/fixture/nip44.vectors.json
if [ -n "$differs" ]; then
  echo "server/ holds an old copy of a file of the app. Copy it again, then run npm run verify in server/:$differs" >&2
  exit 1
fi
echo "Server check passed."
