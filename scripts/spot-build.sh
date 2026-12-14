#!/bin/sh
set -e
. "$(dirname "$0")/spot-toml.sh"
for spot in "$@"; do
  toml="$spot/spot.toml"
  [ -f "$toml" ] || continue
  build=$(spot_key build "$toml")
  [ -n "$build" ] || continue
  main=$(spot_key main "$toml")
  if [ -e "$spot/$main" ] && [ -z "$(find "$spot" -type f -newer "$spot/$main" ! -path "*/.*" ! -path "$spot/tests/*" | head -n 1)" ]; then
    continue
  fi
  echo "Building $spot"
  (cd "$spot" && /bin/sh -c "$build")
done
