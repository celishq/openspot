#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
export OPENSPOT_JS="$root/app/Core/Runtime/Run/InlineScript.js"
save() {
  if [ "$out" ]; then sh "$1" "$out/$(basename "$2" .spot)"; else sh "$1" "$2/samples"; fi
}
out=${1:-}
for recipe in "$root"/store/*.spot/tests/samples.sh "$root"/admin/*.spot/tests/samples.sh; do
  [ ! -e "$recipe" ] || save "$recipe" "$(dirname "$(dirname "$recipe")")"
done
for recipe in "$root"/scripts/samples/*.sh; do
  save "$recipe" "$(ls -d "$root/store/$(basename "$recipe" .sh).spot" "$root/admin/$(basename "$recipe" .sh).spot" 2>/dev/null | head -n 1)"
done
