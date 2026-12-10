#!/bin/sh
set -o pipefail
folder=$(mktemp -d) || exit 1
trap 'rm -rf "$folder"' EXIT

# sips reads and writes only real files, so the picture passes through the folder from mktemp. An empty picture, from Esc, stays empty.
shrink() {
  cat > "$folder/shot.png"
  [ -s "$folder/shot.png" ] || return 0
  width=$(sips -g pixelWidth "$folder/shot.png" | awk '/pixelWidth/ { print $2 }')
  sips -s format jpeg -s formatOptions 60 --resampleWidth $(((width + 1) / 2)) "$folder/shot.png" --out "$folder/small.jpg" >/dev/null 2>&1
  [ -s "$folder/small.jpg" ] || { echo 'Openspot cannot make the picture smaller.' >&2; return 1; }
  cat "$folder/small.jpg"
}

openspot screen shot area - | shrink | openspot clipboard copy || exit 1
[ -s "$folder/small.jpg" ] && openspot notify 'Copied a smaller picture.'
exit 0
