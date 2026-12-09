#!/bin/sh
set -e
OPENSPOT_SWIFT=${OPENSPOT_SWIFT:-$(cd "$(dirname "$0")/.." && pwd)/helpers/openspot.swift}
export OPENSPOT_SWIFT
for spot in "$@"; do
  toml="$spot/spot.toml"
  [ -f "$toml" ] || continue
  build=$(sed -n '/^\[/q;s/^build = "\(.*\)"$/\1/p' "$toml" | sed 's/\\"/"/g')
  [ -n "$build" ] || continue
  main=$(sed -n '/^\[/q;s/^main = "\(.*\)"$/\1/p' "$toml")
  helper=
  case $build in *OPENSPOT_SWIFT*) helper=$OPENSPOT_SWIFT ;; esac
  if [ -e "$spot/$main" ] && ! [ -n "$helper" -a "$helper" -nt "$spot/$main" ] && [ -z "$(find "$spot" -type f -newer "$spot/$main" ! -path "*/.*" ! -path "$spot/tests/*" | head -n 1)" ]; then
    continue
  fi
  echo "Building $spot"
  (cd "$spot" && /bin/sh -c "$build")
done
