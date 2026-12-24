#!/bin/sh
set -u
. "$(dirname "$0")/store-ids.sh"
root=$(cd "$(dirname "$0")/.." && pwd)
cli=$1
into=${2:-}
shift $(($# < 2 ? $# : 2))
logs=$root/.temp/sign-store
[ -x "$cli" ] || { echo "FAIL no openspot command at $cli."; exit 1; }
ids=$(store_ids "$root/store" "$@") || { echo "FAIL $ids Nothing is signed."; exit 1; }
rm -rf "$logs"
mkdir -p "$logs"
source=$root
if [ -n "$into" ]; then
  rm -rf "$into"
  source=$into/source
  mkdir -p "$source"
  cp -R "$root/store" "$source/"
fi
due=
for name in $ids; do
  "$cli" spot verify "${into:-$root}/store/$name.spot" >"$logs/$name.log" 2>&1 || due="$due $name"
done
due=${due# }
[ -z "$due" ] || make -C "$root" store-test S="$due" >"$logs/tests.log" 2>&1 || {
  grep -E "error:|^Test case .* failed" "$logs/tests.log" | sort -u
  echo "FAIL The tests of $due failed, and $logs/tests.log says why. Nothing is signed."
  exit 1
}
failed=0
for name in $ids; do
  spot=$source/store/$name.spot
  dest=${into:-$root}/store
  mkdir -p "$dest"
  log=$logs/$name.log
  if "$cli" spot verify "$dest/$name.spot" >"$log" 2>&1; then
    echo "same $name: $(tail -n 1 "$log")"
    continue
  fi
  if sh "$root/scripts/spot-build.sh" "$spot" >"$log" 2>&1 && "$cli" spot publish "$spot" "$dest" >>"$log" 2>&1 && "$cli" spot verify "$dest/$name.spot" >>"$log" 2>&1; then
    echo "ok   $name: $(tail -n 1 "$log")"
  else
    echo "FAIL $name: $(tail -n 1 "$log")"
    failed=1
  fi
done
exit $failed
