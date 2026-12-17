#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
art=$root/app/Icon/logos
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/full" "$root/app/Logos"
rm -f "$root"/app/Logos/*.png
cp "$art"/*.png "$stage/"
cp "$art"/full/*.png "$stage/full/"
for file in "$art"/*.svg "$art"/full/*.svg; do
  name=${file#"$art"/}
  rsvg-convert -w 1024 -h 1024 --keep-aspect-ratio "$file" -o "$stage/${name%.svg}.png"
done
swift "$root/scripts/logos.swift" "$root/app/Logos" "$stage"/*.png "$stage"/full/*.png
page=$root/docs/reference/logos.md
table=$(sed -n 's/^        Logo("\([^"]*\)", "\([^"]*\)",.* sites: \[\(.*\)\]),*$/| `logo:\1` | \2 | \3 |/p' "$root/app/Core/Spot/Icon/Logo+All.swift" | tr '"' '`')
sed -i '' '/^| `logo:/d' "$page"
printf '%s\n' "$table" >>"$page"
