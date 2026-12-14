#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
for recipe in "$root"/scripts/samples/*.sh; do
  name=$(basename "$recipe" .sh)
  spot=$(ls -d "$root/store/$name.spot" "$root/admin/$name.spot" 2>/dev/null | head -n 1)
  if [ $# -gt 0 ]; then out="$1/$name"; else out="$spot/samples"; fi
  sh "$recipe" "$out"
done
