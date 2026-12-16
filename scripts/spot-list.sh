#!/bin/sh
set -e
cd "$(dirname "$0")/.."
. scripts/spot-toml.sh
for spot in store/*.spot examples/*.spot admin/*.spot; do
  id=$(basename "$spot" .spot)
  detail=$(spot_key detail "$spot/spot.toml")
  printf '%-16s %-10s %s\n' "$id" "${spot%%/*}" "$detail"
done
