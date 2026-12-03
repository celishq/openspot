#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
for recipe in "$root"/scripts/samples/*.sh; do
  name=$(basename "$recipe" .sh)
  if [ $# -gt 0 ]; then out="$1/$name"; else out="$root/store/$name.spot/samples"; fi
  sh "$recipe" "$out"
done
