#!/bin/sh
set -u
store=$(cd "${1:-$(dirname "$0")/../store}" && pwd)
root=$(dirname "$store")
cli=${OPENSPOT_CLI:-$root/.temp/dd/Build/Products/Debug/Openspot Nightly.app/Contents/Helpers/openspot}
logs=$root/.temp/publish-store
[ -x "$cli" ] || { echo "FAIL no openspot command at $cli. Run make publish-store, which builds it."; exit 1; }
rm -rf "$logs"
mkdir -p "$logs"
failed=0
for spot in "$store"/*.spot; do
  name=$(basename "$spot" .spot)
  if "$cli" spot publish "$spot" --store >"$logs/$name.log" 2>&1; then
    echo "ok   $name: $(tail -n 1 "$logs/$name.log")"
  else
    echo "FAIL $name: $(tail -n 1 "$logs/$name.log")"
    failed=1
  fi
done
exit $failed
