#!/bin/sh
set -e
for spot in "$@"; do
  toml="$spot/spot.toml"
  [ -f "$toml" ] || continue
  build=$(sed -n '/^\[/q;s/^build = "\(.*\)"$/\1/p' "$toml")
  [ -n "$build" ] || continue
  main=$(sed -n '/^\[/q;s/^main = "\(.*\)"$/\1/p' "$toml")
  if [ -e "$spot/$main" ] && [ -z "$(find "$spot" -type f -newer "$spot/$main" ! -path "*/.*" ! -path "$spot/tests/*" | head -n 1)" ]; then
    continue
  fi
  echo "Building $spot"
  (cd "$spot" && /bin/sh -c "$build")
done
