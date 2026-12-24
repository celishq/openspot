#!/bin/sh
set -u
. "$(dirname "$0")/store-ids.sh"
store=$(cd "${1:-$(dirname "$0")/../store}" && pwd)
root=$(dirname "$store")
cli=${OPENSPOT_CLI:-$root/.temp/dd/Build/Products/Debug/Openspot Nightly.app/Contents/Helpers/openspot}
logs=$root/.temp/publish-store
signed=${2:-}
shift $(($# < 2 ? $# : 2))
[ -x "$cli" ] || { echo "FAIL no openspot command at $cli. Run make store-publish, which builds it."; exit 1; }
ids=$(store_ids "$store" "$@") || { echo "FAIL $ids Nothing is published."; exit 1; }
rm -rf "$logs"
mkdir -p "$logs"
failed=0
if [ "$signed" = signed ]; then
  for name in $ids; do
    spot=$store/$name.spot
    "$cli" spot verify "$spot" >"$logs/$name.log" 2>&1 && continue
    echo "FAIL $name: $(tail -n 1 "$logs/$name.log")"
    failed=1
  done
  [ $failed = 0 ] || { echo "Nothing is published. Run make store-sign TO=production, commit the result, then publish again."; exit 1; }
fi
for name in $ids; do
  spot=$store/$name.spot
  if "$cli" spot publish "$spot" --store >"$logs/$name.log" 2>&1; then
    echo "ok   $name: $(tail -n 1 "$logs/$name.log")"
  else
    echo "FAIL $name: $(tail -n 1 "$logs/$name.log")"
    failed=1
  fi
done
exit $failed
