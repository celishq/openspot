#!/bin/sh
set -e
cd "$(dirname "$0")/.."
app=${OPENSPOT_APP:-.temp/dd/Build/Products/Debug/Openspot Nightly.app/Contents/MacOS/OpenspotNightly}
out=$PWD/.temp/logo-sheet
rm -rf "$out"
mkdir -p "$out"
logos() {
  sed -n 's/^| `logo:\([^`]*\)` | \([^|]*\) |.*/\1|\2/p' docs/reference/logos.md
}
sheet() {
  printf 'frame=\ntitle=Logos\nclass=gap-inner\n\nbox=set\nclass=grid grid-cols-5 gap-2 p-inner rounded-inner %s\n' "$1"
  logos | sed -n "$3,$(($3 + 29))p" | while IFS='|' read -r name title; do
    printf '\nbox=%s\nparent=set\nclass=flex-col items-center\n' "$name"
    printf '\npicture=%s-tile\nparent=%s\nclass=size-10\nvalue=logo:%s\n' "$name" "$name" "$name"
    printf '\ntext=%s-name\nparent=%s\nclass=font-detail truncate\ncolor=%s\nvalue=%s\n' "$name" "$name" "$2" "${title#Google }"
  done
}
first=1
while [ "$first" -le "$(logos | wc -l)" ]; do
  sheet bg-current '#1d1d1f' "$first" | "$app" render sheet "$out/light-$first.png"
  sheet bg-tile '#f5f5f7' "$first" | "$app" render sheet "$out/dark-$first.png"
  first=$((first + 30))
done
echo "$out"
