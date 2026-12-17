#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
rm -f "$root"/app/Logos/*.png
mkdir -p "$root/app/Logos"
set --
for art in "$root"/app/Icon/logos/*.svg; do
  name=$(basename "$art" .svg)
  rsvg-convert -w 1024 -h 1024 --keep-aspect-ratio "$art" -o "$stage/$name.png"
  set -- "$@" "$stage/$name.png" "$root/app/Logos/$name.png"
done
swift "$root/scripts/logos.swift" "$@"
