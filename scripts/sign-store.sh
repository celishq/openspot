#!/bin/sh
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
cli=$1
into=${2:-}
logs=$root/.temp/sign-store
[ -x "$cli" ] || { echo "FAIL no openspot command at $cli."; exit 1; }
rm -rf "$logs"
mkdir -p "$logs"
source=$root
if [ -n "$into" ]; then
  rm -rf "$into"
  source=$into/source
  mkdir -p "$source"
  cp -R "$root/store" "$source/"
fi
failed=0
for spot in "$source"/store/*.spot; do
  name=$(basename "$spot" .spot)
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
