#!/bin/sh
set -e
export OPENSPOT_SWIFT="${OPENSPOT_SWIFT:-$(cd "$(dirname "$0")/.." && pwd)/helpers/openspot.swift}"
for spot in "$@"; do
  toml="$spot/spot.toml"
  [ -f "$toml" ] || continue
  build=$(sed -n '/^\[/q;s/^build = "\(.*\)"$/\1/p' "$toml" | sed 's/\\"/"/g')
  [ -n "$build" ] || continue
  main=$(sed -n '/^\[/q;s/^main = "\(.*\)"$/\1/p' "$toml")
  if [ -e "$spot/$main" ] && ! { case $build in *OPENSPOT_SWIFT*) [ "$OPENSPOT_SWIFT" -nt "$spot/$main" ] ;; *) false ;; esac; } && [ -z "$(find "$spot" -type f -newer "$spot/$main" ! -path "*/.*" ! -path "$spot/tests/*" | head -n 1)" ]; then
    continue
  fi
  echo "Building $spot"
  (cd "$spot" && /bin/sh -c "$build")
done
